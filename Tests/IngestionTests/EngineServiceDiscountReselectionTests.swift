import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 阶段 4 Task 5（ModelEngine 2.6.0）：δ_level 第 12 周重选经 `EngineService`——选定日落一条 `discountReselection` 事件、
/// 重放与续跑不重复落；检查点续跑跨过选定日与全量重放逐位相同（选择状态在快照里，续跑天然正确）。真实引擎、小校准预算。
/// 串行：SwiftData 内存容器并发创建会段错误（阶段 1 Task 8 的结论）。
@Suite("引擎服务：δ_level 重选", .serialized)
struct EngineServiceDiscountReselectionTests {

    private let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_925
    private let engine = EngineRunnerDriver(calibrationSimulations: 200)
    /// 夹具第 0 天就打分：选定日是下标 84，即周期 "85"。
    private let selectionCycle = "85"

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private func service(store: VitalsStore, clock: SteppingClock) -> EngineService {
        EngineService(store: store, profile: profile, seed: seed, now: { clock.tick() }, engine: engine)
    }

    /// 第 `first` 天（含）起连续 `count` 天。RHR / HRV 逐日起伏（基线有尺度、ℓ 不退化）。
    private func days(_ count: Int, from first: Int = 0) -> EngineFixtures.DaySet {
        var set = EngineFixtures.DaySet(cycles: [], sleeps: [], recoveries: [:])
        for day in first..<(first + count) {
            let wobble = Double((day * 7) % 5) - 2
            set.cycles.append(EngineFixtures.cycle(day: day))
            set.sleeps.append(EngineFixtures.sleep(day: day))
            set.recoveries[CycleID("\(day + 1)")] = EngineFixtures.recovery(day: day, rhr: 52 + 0.4 * wobble, hrv: 61 + 2 * wobble)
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

    private func savedSnapshotData(in store: VitalsStore) async throws -> Data {
        try #require(try await store.loadEngineSnapshot()).data
    }

    private func reselectionEvents(in store: VitalsStore) async throws -> [(cycleID: String, reselection: DiscountReselection)] {
        try await store.events(kind: EngineService.discountReselectionEventKind).map {
            ($0.cycleID, try JSONDecoder().decode(DiscountReselection.self, from: $0.detail))
        }
    }

    private func replayEvents(in store: VitalsStore) async throws -> [EngineReplayEvent] {
        try await store.events(kind: EngineService.replayEventKind)
            .map { try JSONDecoder().decode(EngineReplayEvent.self, from: $0.detail) }
    }

    @Test("逐日推进跨过第 84 天：落一条 discountReselection 事件（选定日的周期名下，detail = 当天输出里的结果）；之后的强制全量重放不重复落")
    func dailyAdvanceLogsOneReselectionEvent() async throws {
        let store = try makeStore()
        let clock = SteppingClock(Date(timeIntervalSince1970: 1_800_000_000))
        let service = service(store: store, clock: clock)
        try await ingest(days(80), into: store)
        _ = try await service.run(upTo: CycleID("80"), forceReplay: false)
        #expect(try await reselectionEvents(in: store).isEmpty)
        var selectionOutput: DailyEngineOutput?
        for day in 80..<95 {
            try await ingest(days(1, from: day), into: store)
            let output = try await service.run(upTo: CycleID("\(day + 1)"), forceReplay: false)
            if output?.discountReselection != nil { selectionOutput = output }
        }
        let expected = try #require(selectionOutput?.discountReselection)
        #expect(expected.dayIndex == 84)
        let events = try await reselectionEvents(in: store)
        #expect(events.count == 1)
        #expect(events.first?.cycleID == selectionCycle)
        #expect(events.first?.reselection == expected)
        let snapshot = try JSONDecoder().decode(EngineSnapshot.self, from: try await savedSnapshotData(in: store))
        #expect(snapshot.discountSelection.phase == .selected)
        #expect(snapshot.discountSelection.selectedAtDay == 84)

        // 强制全量重放（没有 earliestChange）：第 84 天重算出同一结果，不再落。
        _ = try await service.run(upTo: CycleID("95"), forceReplay: true)
        #expect(try await replayEvents(in: store).last?.reason == .forced)
        #expect(try await reselectionEvents(in: store).count == 1)
    }

    @Test("旧版本快照（已过第 12 周）升级：versionChanged 全量重放的事件集合只含新天，但重选结果库里没有，照落一条")
    func versionUpgradeLogsReselectionOnce() async throws {
        let store = try makeStore()
        let clock = SteppingClock(Date(timeIntervalSince1970: 1_800_000_000))
        try await ingest(days(100), into: store)
        _ = try await service(store: store, clock: clock).run(upTo: CycleID("100"), forceReplay: false)
        let fresh = try await reselectionEvents(in: store)
        #expect(fresh.count == 1)
        // 模拟升级前的库：同样的观测、一份标成 2.5.0 的快照，没有 2.6.0 才有的事件。
        let upgraded = try makeStore()
        try await ingest(days(100), into: upgraded)
        try await upgraded.saveEngineSnapshot(try await savedSnapshotData(in: store), engineVersion: "2.5.0", at: EngineFixtures.date(day: 99, hour: 23))
        _ = try await service(store: upgraded, clock: clock).run(upTo: CycleID("100"), forceReplay: false)
        #expect(try await replayEvents(in: upgraded).last?.reason == .versionChanged)
        let events = try await reselectionEvents(in: upgraded)
        #expect(events.count == 1)
        #expect(events.first?.cycleID == selectionCycle)
        #expect(events.first?.reselection == fresh.first?.reselection)
    }

    @Test("检查点续跑跨选定日与全量重放逐位相同：首跑到第 79 天，第 78 天的 recovery 被重算，续跑从检查点 77 走过第 84 天到第 99 天；快照 JSON 与新库一次重放逐字节相同，事件一条")
    func checkpointResumeAcrossSelectionDayEqualsFullReplay() async throws {
        let store = try makeStore()
        let clock = SteppingClock(Date(timeIntervalSince1970: 1_800_000_000))
        let service = service(store: store, clock: clock)
        try await ingest(days(80), into: store)
        _ = try await service.run(upTo: CycleID("80"), forceReplay: false)
        let checkpoints = try await store.loadStates(featureKeyPrefix: EngineCheckpointPolicy.featureKeyPrefix)
            .compactMap { EngineCheckpointPolicy.dayIndex(featureKey: $0.featureKey) }
        #expect(checkpoints.contains(77))

        // 新的 20 天落库，同时第 78 天的 recovery 被来源重算（RHR 变了）：最早变化在第 78 行。
        try await ingest(days(20, from: 80), into: store)
        let revised = EngineFixtures.recovery(day: 78, rhr: 55, hrv: 58, updatedAt: 1)
        _ = try await store.ingest(recovery: revised, fetchedAt: EngineFixtures.date(day: 400))
        _ = try await service.run(upTo: CycleID("100"), forceReplay: true, earliestChange: EngineFixtures.date(day: 78, hour: 23))
        let resumed = try #require(try await replayEvents(in: store).last)
        #expect(resumed.reason == .forced)
        #expect(resumed.resumedFromCheckpoint == 77)
        #expect(resumed.from == 78)
        let resumedData = try await savedSnapshotData(in: store)
        let resumedSnapshot = try JSONDecoder().decode(EngineSnapshot.self, from: resumedData)
        #expect(resumedSnapshot.discountSelection.selectedAtDay == 84)

        // 对照：新库、同一份内容、一次全量重放。
        let control = try makeStore()
        try await ingest(days(100), into: control)
        _ = try await control.ingest(recovery: revised, fetchedAt: EngineFixtures.date(day: 400))
        _ = try await EngineService(
            store: control, profile: profile, seed: seed, now: { clock.tick() }, engine: engine
        ).run(upTo: CycleID("100"), forceReplay: false)
        #expect(resumedData == (try await savedSnapshotData(in: control)))
        let resumedEvents = try await reselectionEvents(in: store)
        #expect(resumedEvents.count == 1)
        #expect(resumedEvents.map(\.reselection) == (try await reselectionEvents(in: control)).map(\.reselection))
    }
}
