import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 阶段 4 Task 4：`EngineService` 取设置里的 WHOOP 换设备时刻建行，换设备日期是档案级输入——已处理过的行上的标记变了即全量重放、
/// 不从检查点续跑；日期是输入、不读时钟，逐日推进与全量重放逐位相同。真实引擎、小校准预算。
/// 串行：SwiftData 内存容器并发创建会段错误（阶段 1 Task 8 的结论）。
@Suite("引擎服务：硬件更换", .serialized)
struct EngineServiceHardwareChangeTests {

    private let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_924
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    /// 校准预算只影响 CUSUM 阈值；对拍两边同一个预算即可。
    private let engine = EngineRunnerDriver(calibrationSimulations: 200)

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private func service(store: VitalsStore, changes: [Date] = []) -> EngineService {
        EngineService(
            store: store, profile: profile, seed: seed, now: { now }, engine: engine, hardwareChanges: { changes }
        )
    }

    /// 第 `days` 天（含）起连续 `count` 天。RHR / HRV 逐日起伏（基线有尺度），`stepDay` 起换了设备：RHR +6 bpm、HRV −8 ms。
    private func days(_ count: Int, from first: Int = 0, stepDay: Int = 30) -> EngineFixtures.DaySet {
        var set = EngineFixtures.DaySet(cycles: [], sleeps: [], recoveries: [:])
        for day in first..<(first + count) {
            let wobble = Double((day * 7) % 5) - 2
            let shifted = day >= stepDay
            set.cycles.append(EngineFixtures.cycle(day: day))
            set.sleeps.append(EngineFixtures.sleep(day: day))
            set.recoveries[CycleID("\(day + 1)")] = EngineFixtures.recovery(
                day: day, rhr: 52 + 0.4 * wobble + (shifted ? 6 : 0), hrv: 61 + 2 * wobble - (shifted ? 8 : 0)
            )
        }
        return set
    }

    private func ingest(_ set: EngineFixtures.DaySet, into store: VitalsStore) async throws {
        let fetchedAt = EngineFixtures.date(day: 400)
        for cycle in set.cycles { _ = try await store.ingest(cycle: cycle, fetchedAt: fetchedAt) }
        for sleep in set.sleeps { _ = try await store.ingest(sleep: sleep, fetchedAt: fetchedAt) }
        for recovery in set.recoveries.values.sorted(by: { $0.cycleID.rawValue < $1.cycleID.rawValue }) {
            _ = try await store.ingest(recovery: recovery, fetchedAt: fetchedAt)
        }
    }

    private func savedSnapshot(in store: VitalsStore) async throws -> EngineSnapshot {
        let saved = try #require(try await store.loadEngineSnapshot())
        return try JSONDecoder().decode(EngineSnapshot.self, from: saved.data)
    }

    private func replayEvents(in store: VitalsStore) async throws -> [EngineReplayEvent] {
        try await store.events(kind: EngineService.replayEventKind)
            .map { try JSONDecoder().decode(EngineReplayEvent.self, from: $0.detail) }
    }

    /// 新库、同一组时刻、一次全量重放到第 `last` 天：对拍的参照。
    private func freshReplaySnapshot(days count: Int, changes: [Date]) async throws -> EngineSnapshot {
        let store = try makeStore()
        try await ingest(days(count), into: store)
        _ = try await service(store: store, changes: changes).run(upTo: CycleID("\(count)"), forceReplay: false)
        return try await savedSnapshot(in: store)
    }

    @Test("换设备日期之后逐日推进与全量重放逐位相同：第 30 天 12:00 登记 → 标在第 30 行，逐日增量 45 次后的快照与新库一次重放相同")
    func dailyAdvanceEqualsFullReplay() async throws {
        let change = EngineFixtures.date(day: 30, hour: 12)
        let store = try makeStore()
        let service = service(store: store, changes: [change])
        try await ingest(days(25), into: store)
        _ = try await service.run(upTo: CycleID("25"), forceReplay: false)
        for day in 25..<70 {
            try await ingest(days(1, from: day), into: store)
            _ = try await service.run(upTo: CycleID("\(day + 1)"), forceReplay: false)
        }
        // 只有第一次是重放（没有快照），之后全是增量——更换行是在增量路径上第一次处理的。
        #expect(try await replayEvents(in: store).map(\.reason) == [.noSnapshot])
        let incremental = try await savedSnapshot(in: store)
        #expect(incremental.hardwareChangeDays == [30])
        #expect(incremental == (try await freshReplaySnapshot(days: 70, changes: [change])))

        // 更换当夜落了 engine.hardwareChange。
        let degraded = try await store.events(kind: EventLogEntry.degradedKind)
            .map { ($0.cycleID, try JSONDecoder().decode(DegradationDetail.self, from: $0.detail).key) }
            .filter { $0.1 == "engine.hardwareChange" }
        #expect(degraded.map(\.0) == ["31"])
    }

    @Test("换设备日期改了（补登一条过去的）：下一次运行全量重放、理由 hardwareChangesChanged，即使给了 earliestChange 也不从检查点续跑；结果与新库全量重放相同，之后的日常续跑照常可用")
    func changedDateForcesFullReplay() async throws {
        let store = try makeStore()
        try await ingest(days(70), into: store)
        _ = try await service(store: store).run(upTo: CycleID("70"), forceReplay: false)
        let plain = try await savedSnapshot(in: store)
        #expect(plain.hardwareChangeDays == nil)
        #expect(!(try await store.loadStates(featureKeyPrefix: EngineCheckpointPolicy.featureKeyPrefix)).isEmpty)

        // 设置页补登第 50 天：检查点里 ≤ 49 的那些摘要仍对得上（没有这条前置条件就会从它们续跑），但这是档案级变化。
        let change = EngineFixtures.date(day: 50, hour: 12)
        let changed = service(store: store, changes: [change])
        _ = try await changed.run(upTo: CycleID("70"), forceReplay: true, earliestChange: EngineFixtures.date(day: 69, hour: 23))
        let replay = try #require(try await replayEvents(in: store).last)
        #expect(replay.reason == .hardwareChangesChanged)
        #expect(replay.from == 0)
        #expect(replay.resumedFromCheckpoint == nil)
        let afterChange = try await savedSnapshot(in: store)
        #expect(afterChange.hardwareChangeDays == [50])
        #expect(afterChange == (try await freshReplaySnapshot(days: 70, changes: [change])))

        // 日期没再变：下一次日常运行照常从检查点续跑（整组检查点已按新的行重记）。
        _ = try await changed.run(upTo: CycleID("70"), forceReplay: true, earliestChange: EngineFixtures.date(day: 69, hour: 23))
        let resumed = try #require(try await replayEvents(in: store).last)
        #expect(resumed.reason == .forced)
        #expect(resumed.resumedFromCheckpoint != nil)
        #expect(try await savedSnapshot(in: store) == afterChange)

        // 删掉这条登记：同样全量重放回到没有更换的结果。
        _ = try await service(store: store).run(upTo: CycleID("70"), forceReplay: false)
        #expect(try #require(try await replayEvents(in: store).last).reason == .hardwareChangesChanged)
        #expect(try await savedSnapshot(in: store) == plain)
    }

    @Test("换设备日期改了：更早天的最新 engineRun 反映新口径——每个周期 recordedAt 最新的一条与新库一次重放的输出逐条相同（更换当夜带 engine.hardwareChange）；finding 数不变")
    func changedDateRewritesEarlierEngineRuns() async throws {
        let store = try makeStore()
        let clock = SteppingClock(now)
        func service(changes: [Date]) -> EngineService {
            EngineService(
                store: store, profile: profile, seed: seed, now: { clock.tick() }, engine: engine, hardwareChanges: { changes }
            )
        }
        try await ingest(days(70), into: store)
        _ = try await service(changes: []).run(upTo: CycleID("70"), forceReplay: false)
        let findingsBefore = try await store.events(kind: EngineService.findingEventKind).count

        let change = EngineFixtures.date(day: 30, hour: 12)
        _ = try await service(changes: [change]).run(upTo: CycleID("70"), forceReplay: false)
        #expect(try #require(try await replayEvents(in: store).last).reason == .hardwareChangesChanged)

        var latest: [String: (at: Date, output: DailyEngineOutput)] = [:]
        for event in try await store.events(kind: EngineService.engineRunEventKind) {
            let output = try JSONDecoder().decode(DailyEngineOutput.self, from: event.detail)
            if let kept = latest[event.cycleID], kept.at >= event.recordedAt { continue }
            latest[event.cycleID] = (event.recordedAt, output)
        }
        let reference = EngineRunner.replay(
            rows: try await referenceRows(days: 70, changes: [change]), profile: profile, seed: seed, calibrationSimulations: 200
        ).outputs
        #expect(latest.count == 70)
        for output in reference {
            #expect(latest[output.cycleID.rawValue]?.output == output, "周期 \(output.cycleID.rawValue)")
        }
        #expect(latest["31"]?.output.degradations.contains { $0.key == "engine.hardwareChange" } == true)
        // 更早天不重写 finding（不重复推送）：只有 R-17-2 的新天集合（上次最后一行 = 目标）可能多出发现。
        let targetFindings = (reference.last?.longTermFindings.count ?? 0) + (reference.last?.behaviorFindings.count ?? 0)
        #expect(try await store.events(kind: EngineService.findingEventKind).count == findingsBefore + targetFindings)
    }

    /// 库里 `engine.hardwareChange` 的 degraded 事件落在哪些周期（按落库顺序，重复的照列）。
    private func hardwareChangeEventCycles(in store: VitalsStore) async throws -> [String] {
        try await store.events(kind: EventLogEntry.degradedKind)
            .filter { try JSONDecoder().decode(DegradationDetail.self, from: $0.detail).key == Degradation.hardwareChange.key }
            .map(\.cycleID)
    }

    @Test("补登过去的换设备日期：语义性全量重放为那个旧天补落一条 engine.hardwareChange 降级事件；再做语义性重放（又补登一条）不重复，非语义的重放不补；删掉登记旧的那条留着")
    func lateHardwareChangeBackfillsDegradedEvent() async throws {
        let store = try makeStore()
        let clock = SteppingClock(now)
        func service(changes: [Date]) -> EngineService {
            EngineService(
                store: store, profile: profile, seed: seed, now: { clock.tick() }, engine: engine, hardwareChanges: { changes }
            )
        }
        try await ingest(days(70), into: store)
        _ = try await service(changes: []).run(upTo: CycleID("70"), forceReplay: false)
        #expect(try await hardwareChangeEventCycles(in: store).isEmpty)
        let degradedBefore = try await store.events(kind: EventLogEntry.degradedKind).count
        let targetKeysBefore = Set(try await store.events(kind: EventLogEntry.degradedKind).filter { $0.cycleID == "70" }.map {
            try JSONDecoder().decode(DegradationDetail.self, from: $0.detail).key
        })

        // 补登第 30 天：第 30 行（周期 "31"）早已处理过，不在 R-17-2 的新天集合里。
        let first = EngineFixtures.date(day: 30, hour: 12)
        _ = try await service(changes: [first]).run(upTo: CycleID("70"), forceReplay: false)
        #expect(try #require(try await replayEvents(in: store).last).reason == .hardwareChangesChanged)
        #expect(try await hardwareChangeEventCycles(in: store) == ["31"])
        // 其余旧天的降级不重写（降级是当时的事实）：只多了这一条，与 R-17-2 集合（目标那一天）里上次没记过的 key
        //（降级按 (周期, key) 去重，阶段 4b 收口尾项：目标那一天上次记过的不重记）。
        let target = try #require(
            EngineRunner.replay(
                rows: try await referenceRows(days: 70, changes: [first]), profile: profile, seed: seed, calibrationSimulations: 200
            ).outputs.last
        )
        let newTargetKeys = Set(target.degradations.map(\.key)).subtracting(targetKeysBefore)
        #expect(try await store.events(kind: EventLogEntry.degradedKind).count == degradedBefore + 1 + newTargetKeys.count)

        // 同一份登记再跑（非语义：强制重放）：不补。
        _ = try await service(changes: [first]).run(upTo: CycleID("70"), forceReplay: true)
        #expect(try await hardwareChangeEventCycles(in: store) == ["31"])

        // 又补登第 50 天：再一次语义性全量重放，第 30 行那条不重复，第 50 行（周期 "51"）补一条。
        let second = EngineFixtures.date(day: 50, hour: 12)
        _ = try await service(changes: [first, second]).run(upTo: CycleID("70"), forceReplay: false)
        #expect(try #require(try await replayEvents(in: store).last).reason == .hardwareChangesChanged)
        #expect(try await hardwareChangeEventCycles(in: store) == ["31", "51"])

        // 删掉第 30 天那条：语义性重放，旧的降级留着、不重复第 50 天的。
        _ = try await service(changes: [second]).run(upTo: CycleID("70"), forceReplay: false)
        #expect(try #require(try await replayEvents(in: store).last).reason == .hardwareChangesChanged)
        #expect(try await hardwareChangeEventCycles(in: store) == ["31", "51"])
    }

    /// 与 `EngineService` 同一套建行（标签、换设备标记）：新库跑一次、从假引擎外壳里拿它喂给引擎的行。
    private func referenceRows(days count: Int, changes: [Date]) async throws -> [FeatureRow] {
        let store = try makeStore()
        try await ingest(days(count), into: store)
        let recorder = FakeEngineDriver()
        _ = try await EngineService(
            store: store, profile: profile, seed: seed, now: { now }, engine: recorder, hardwareChanges: { changes }
        ).run(upTo: CycleID("\(count)"), forceReplay: false)
        return recorder.lastRows
    }

    @Test("换设备日期改了之后的第一次日常增量（新的一天、没有 forceReplay）：不是只推进新的一天，而是全量重放，结果与新库全量重放相同")
    func changedDateOnNextDailyAdvance() async throws {
        let store = try makeStore()
        try await ingest(days(60), into: store)
        _ = try await service(store: store).run(upTo: CycleID("60"), forceReplay: false)

        let change = EngineFixtures.date(day: 30, hour: 12)
        try await ingest(days(1, from: 60), into: store)
        _ = try await service(store: store, changes: [change]).run(upTo: CycleID("61"), forceReplay: false)
        let replay = try #require(try await replayEvents(in: store).last)
        #expect(replay.reason == .hardwareChangesChanged)
        #expect(replay.from == 0)
        #expect(replay.previousLastDayIndex == 59)
        let snapshot = try await savedSnapshot(in: store)
        #expect(snapshot.hardwareChangeDays == [30])
        #expect(snapshot == (try await freshReplaySnapshot(days: 61, changes: [change])))
    }

    @Test("登记的更换落在还没处理的新行上（今天或将来）：不算变化，照常增量推进，处理到那一行时触发")
    func futureChangeAdvancesIncrementally() async throws {
        let store = try makeStore()
        try await ingest(days(40), into: store)
        _ = try await service(store: store).run(upTo: CycleID("40"), forceReplay: false)
        let change = EngineFixtures.date(day: 45, hour: 12)
        let service = service(store: store, changes: [change])
        for day in 40..<60 {
            try await ingest(days(1, from: day), into: store)
            _ = try await service.run(upTo: CycleID("\(day + 1)"), forceReplay: false)
        }
        #expect(try await replayEvents(in: store).map(\.reason) == [.noSnapshot])
        let snapshot = try await savedSnapshot(in: store)
        #expect(snapshot.hardwareChangeDays == [45])
        #expect(snapshot == (try await freshReplaySnapshot(days: 60, changes: [change])))
    }
}
