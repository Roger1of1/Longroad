import Foundation
import ModelEngine
import Synchronization
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 真实引擎（小校准预算）外面套一层记录：每次运行收到的整段行、以及这次逐日算出的每一天的输出（按下标）。
/// 全部方法原样转发给 `EngineRunnerDriver`，所以续跑、检查点、备忘走的都是生产代码路径。
final class RecordingRealEngine: EngineDriving, Sendable {
    let inner: EngineRunnerDriver
    private let state = Mutex<(rows: [FeatureRow], outputs: [Int: DailyEngineOutput])>(([], [:]))

    init(calibrationSimulations: Int) {
        inner = EngineRunnerDriver(calibrationSimulations: calibrationSimulations)
    }

    var calibrationSimulations: Int { inner.calibrationSimulations }
    var lastRows: [FeatureRow] { state.withLock { $0.rows } }
    var computed: [Int: DailyEngineOutput] { state.withLock { $0.outputs } }

    func beginRun() {
        state.withLock { $0.outputs = [:] }
    }

    private func record(rows: [FeatureRow], outputs: [(Int, DailyEngineOutput)]) {
        state.withLock {
            $0.rows = rows
            for (index, output) in outputs { $0.outputs[index] = output }
        }
    }

    func replay(
        rows: [FeatureRow], profile: UserProfile, seed: UInt64, anchor: MenstrualAnchor?
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        let result = inner.replay(rows: rows, profile: profile, seed: seed, anchor: anchor)
        record(rows: rows, outputs: Array(result.outputs.enumerated()))
        return result
    }

    func advance(_ snapshot: inout EngineSnapshot, rows: [FeatureRow], at t: Int) -> DailyEngineOutput {
        let output = inner.advance(&snapshot, rows: rows, at: t)
        record(rows: rows, outputs: [(t, output)])
        return output
    }

    func replay(
        rows: [FeatureRow], profile: UserProfile, seed: UInt64, anchor: MenstrualAnchor?,
        memo: inout CalibrationMemo, capturingAt indices: Set<Int>
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput], checkpoints: [Int: EngineSnapshot]) {
        let result = inner.replay(rows: rows, profile: profile, seed: seed, anchor: anchor, memo: &memo, capturingAt: indices)
        record(rows: rows, outputs: Array(result.outputs.enumerated()))
        return result
    }

    func advance(
        _ snapshot: inout EngineSnapshot, rows: [FeatureRow], at t: Int, memo: inout CalibrationMemo
    ) -> DailyEngineOutput {
        let output = inner.advance(&snapshot, rows: rows, at: t, memo: &memo)
        record(rows: rows, outputs: [(t, output)])
        return output
    }
}

/// 可拨的时钟：每一步换一个 `recordedAt`，事件能按步分开。
final class SteppingClock: Sendable {
    private let value: Mutex<Date>

    init(_ start: Date) {
        value = Mutex(start)
    }

    var now: Date { value.withLock { $0 } }

    func advance(by seconds: TimeInterval) {
        value.withLock { $0 = $0.addingTimeInterval(seconds) }
    }

    /// 往后走一秒并返回新时刻（每次运行取一次时钟的服务用它，事件的 recordedAt 严格递增）。
    func tick() -> Date {
        value.withLock {
            $0 = $0.addingTimeInterval(1)
            return $0
        }
    }
}

/// 审查第三步 S1 第 1 条的关键测试：**从检查点续跑 ≡ 对同一库内容全量重放**。
///
/// 固定种子生成约 170 天的「像真人」的历史（`SyntheticHistory`：入睡时刻、睡长、RHR、HRV、劳损、步数随机，偶有未打分夜、
/// 整夜缺失与时区跳变），先落 145 天做首跑，再模拟 25 个清晨的真实触发序列：每天上一周期闭合（replaced）、它的 Apple 日聚合
/// 首次落库、今天的周期 / 主睡眠 / recovery 新落库；偶发 48 小时回看窗内的睡眠编辑、偶发 5–25 天前的周期修改（recovery 重算
/// 或劳损改动）、偶发同日再跑（目标自己的 recovery 重算）、第 12 步一次档案变化。每一步的 `earliestChange` 按编排器的口径算
///（`IngestChanges`：周期取开始、睡眠取入睡 − onsetTolerance、recovery 与 Apple 日聚合取所属周期开始）。
///
/// 每一步之后：服务存下的快照与 `EngineRunner.replay(同一份行)`（不带备忘、不断点的真正全量重放）的快照 JSON **逐字节**相同；
/// 这一步逐日算出的每一天的输出、返回的目标输出、这一步写下的每条 engineRun 事件都与全量重放的对应天相等（输出里的标签是集合，
/// JSON 按排序后的标签比，其余逐字节）；事件的天集合与全量重放按 R-17-2 写的相同。最后要求续跑真的发生过足够多次。
@Suite("检查点续跑 ≡ 全量重放（性质测试）", .serialized)
struct EngineResumePropertyTests {

    private static let budget = 200
    private let seed: UInt64 = 20_260_922

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    /// 输出的规范字节：`labels` 是集合，合成编码按集合遍历顺序出数组——排序后再比，其余字段逐字节。
    private static func canonical(_ output: DailyEngineOutput) throws -> Data {
        let data = try encoder.encode(output)
        guard var object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return data }
        if let labels = object["labels"] as? [String] { object["labels"] = labels.sorted() }
        return try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
    }

    private struct World {
        let store: VitalsStore
        let engine: RecordingRealEngine
        let clock: SteppingClock
        var service: EngineService
        var profile: UserProfile
        var bump: TimeInterval = 1_000
        var resumed = 0
        var replayed = 0

        mutating func nextStamp() -> TimeInterval {
            bump += 1
            return bump
        }
    }

    @Test("约 170 天随机历史、25 个清晨：每一步续跑得到的快照（逐字节）与逐日输出都等于对同一库内容的全量重放")
    func resumeMatchesFullReplayStepByStep() async throws {
        let days = SyntheticHistory.days(172, seed: seed)
        let historyCount = days.count - 25
        var generator = SeededGenerator(seed: 99)
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let engine = RecordingRealEngine(calibrationSimulations: Self.budget)
        let clock = SteppingClock(Date(timeIntervalSince1970: 1_900_000_000))
        let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        var world = World(
            store: store, engine: engine, clock: clock,
            service: EngineService(store: store, profile: profile, seed: seed, now: { clock.now }, engine: engine),
            profile: profile
        )

        // 历史：前 historyCount − 1 天闭合并带 Apple 日聚合；最后一天是「昨天的目标」，仍进行中。
        let fetchedAt = Date(timeIntervalSince1970: 1_890_000_000)
        for index in 0..<historyCount {
            let day = days[index]
            if index < historyCount - 1 {
                let end = days[index + 1].onset
                _ = try await store.ingest(cycle: day.closedCycle(end: end), fetchedAt: fetchedAt)
                _ = try await store.ingest(appleDaily: day.appleDaily(end: end, fetchedAt: fetchedAt), fetchedAt: fetchedAt)
            } else {
                _ = try await store.ingest(cycle: day.openCycle(), fetchedAt: fetchedAt)
            }
            _ = try await store.ingest(sleep: day.sleep(), fetchedAt: fetchedAt)
            _ = try await store.ingest(recovery: day.recovery(), fetchedAt: fetchedAt)
        }
        engine.beginRun()
        let first = try await world.service.run(upTo: days[historyCount - 1].cycleID, forceReplay: false)
        try await verify(world, returned: first)

        for step in 0..<25 {
            clock.advance(by: 86_400)
            let today = days[historyCount + step]
            let yesterday = days[historyCount + step - 1]
            var changes: [Date] = []
            func note(_ outcome: IngestOutcome, at date: Date) {
                if outcome != .unchanged { changes.append(date) }
            }
            let tolerance = DayBoundary.onsetTolerance

            // 清晨：昨天的目标闭合（replaced），它的 Apple 日聚合首次落库；今天的周期、主睡眠、recovery 新落库。
            note(try await store.ingest(
                cycle: yesterday.closedCycle(end: today.onset, updatedAt: world.nextStamp()), fetchedAt: clock.now
            ), at: yesterday.onset)
            note(try await store.ingest(
                appleDaily: yesterday.appleDaily(end: today.onset, fetchedAt: clock.now), fetchedAt: clock.now
            ), at: yesterday.onset)
            note(try await store.ingest(cycle: today.openCycle(), fetchedAt: clock.now), at: today.onset)
            note(try await store.ingest(sleep: today.sleep(), fetchedAt: clock.now), at: today.onset - tolerance)
            note(try await store.ingest(recovery: today.recovery(), fetchedAt: clock.now), at: today.onset)

            // 偶发：48 小时回看窗里前一两夜的睡眠被编辑（睡长变、入睡时刻挪几分钟）。
            if Double.random(in: 0..<1, using: &generator) < 0.35 {
                let back = Int.random(in: 1...2, using: &generator)
                let target = days[historyCount + step - back]
                let edited = target.sleep(
                    updatedAt: world.nextStamp(), durationHours: target.durationHours + Double.random(in: -0.7...0.7, using: &generator),
                    onsetShift: Double.random(in: -600...600, using: &generator)
                )
                note(try await store.ingest(sleep: edited, fetchedAt: clock.now), at: edited.start - tolerance)
            }
            // 偶发：更早的周期被来源修改（5–25 天前：recovery 重算，或劳损改动）。
            if Double.random(in: 0..<1, using: &generator) < 0.3 {
                let back = Int.random(in: 5...25, using: &generator)
                let target = days[historyCount + step - back]
                if Bool.random(using: &generator) {
                    note(try await store.ingest(
                        recovery: target.recovery(updatedAt: world.nextStamp(), hrvScale: Double.random(in: 0.8...1.2, using: &generator)),
                        fetchedAt: clock.now
                    ), at: target.onset)
                } else {
                    let nextOnset = days[historyCount + step - back + 1].onset
                    note(try await store.ingest(
                        cycle: target.closedCycle(end: nextOnset, updatedAt: world.nextStamp(), strainDelta: Double.random(in: -2...2, using: &generator)),
                        fetchedAt: clock.now
                    ), at: target.onset)
                }
            }
            // 第 12 步：档案变了（开始规律训练）——状态布局变，必须全量重放。
            if step == 12 {
                world.profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: true, menstrualCycleLengthDays: nil)
                world.service = EngineService(store: store, profile: world.profile, seed: seed, now: { clock.now }, engine: engine)
            }

            engine.beginRun()
            let output = try await world.service.run(upTo: today.cycleID, forceReplay: true, earliestChange: changes.min())
            try await verify(world, returned: output)
            try await tally(&world)

            // 偶发：同日再跑——目标自己的 recovery 被重算（编排器的修正路径：forceReplay + 目标开始）。
            if Double.random(in: 0..<1, using: &generator) < 0.2 {
                clock.advance(by: 3_600)
                let outcome = try await store.ingest(
                    recovery: today.recovery(updatedAt: world.nextStamp(), hrvScale: 0.9), fetchedAt: clock.now
                )
                #expect(outcome.requiresReplay)
                engine.beginRun()
                let rerun = try await world.service.run(upTo: today.cycleID, forceReplay: true, earliestChange: today.onset)
                try await verify(world, returned: rerun)
                try await tally(&world)
            }
        }
        // 续跑真的是日常路径：除了档案变化那一步（与偶尔「更早的修改早于所有检查点」）都该续跑。
        // 本种子下 28 次运行里续跑 27 次、全量 1 次（档案变化）；稀疏段让 5–25 天前的修改也续跑。
        #expect(world.resumed >= 25, "续跑 \(world.resumed) 次、全量 \(world.replayed) 次")
        #expect(world.replayed >= 1, "档案变化那一步必须全量重放")
    }

    /// 这一步的摘要：续跑还是全量。
    private func tally(_ world: inout World) async throws {
        let summaries = try await world.store.events(kind: EngineService.replayEventKind)
            .filter { $0.recordedAt == world.clock.now }
            .map { try JSONDecoder().decode(EngineReplayEvent.self, from: $0.detail) }
        let summary = try #require(summaries.first)
        #expect(summaries.count == 1)
        if summary.resumedFromCheckpoint != nil { world.resumed += 1 } else { world.replayed += 1 }
    }

    /// 服务这一步的结果 ≡ 对同一份行的全量重放。
    private func verify(_ world: World, returned: DailyEngineOutput?) async throws {
        let rows = world.engine.lastRows
        let reference = EngineRunner.replay(
            rows: rows, profile: world.profile, seed: seed, calibrationSimulations: Self.budget, anchor: nil
        )
        // 快照：逐字节（EngineSnapshot 里没有集合，sortedKeys 的 JSON 是规范的）。
        let saved = try #require(try await world.store.loadEngineSnapshot())
        let savedSnapshot = try JSONDecoder().decode(EngineSnapshot.self, from: saved.data)
        // The payload carries the service's digest of the processed rows besides the engine's keys (`StoredEngineSnapshot`).
        #expect(try EngineFixtures.storedPayload(saved.data, isByteForByte: reference.snapshot), "快照与全量重放逐字节不同")
        #expect(savedSnapshot == reference.snapshot)

        // 这一步逐日算出的每一天。
        let computed = world.engine.computed
        #expect(!computed.isEmpty)
        for (index, output) in computed {
            let actual = try Self.canonical(output)
            let expected = try Self.canonical(reference.outputs[index])
            #expect(actual == expected, "第 \(index) 天的输出不同")
        }
        let target = try Self.canonical(try #require(returned))
        let referenceTarget = try Self.canonical(try #require(reference.outputs.last))
        #expect(target == referenceTarget)

        // 这一步写下的 engineRun 事件：内容与全量重放的对应天相同；天集合 = {≥ 上次 lastDayIndex} ∪ {目标}（R-17-2），
        // 语义性全量重放（本测试第 12 步的档案变化）是全部天（阶段 4 收口）。
        let summaries = try await world.store.events(kind: EngineService.replayEventKind)
            .filter { $0.recordedAt == world.clock.now }
            .map { try JSONDecoder().decode(EngineReplayEvent.self, from: $0.detail) }
        let runs = try await world.store.events(kind: EngineService.engineRunEventKind)
            .filter { $0.recordedAt == world.clock.now }
            .map { try JSONDecoder().decode(DailyEngineOutput.self, from: $0.detail) }
        for run in runs {
            let actual = try Self.canonical(run)
            let expected = try Self.canonical(reference.outputs[run.dayIndex])
            #expect(actual == expected, "第 \(run.dayIndex) 天的 engineRun 事件不同")
        }
        if let summary = summaries.last, summary.reason != .noSnapshot {
            let firstNew = summary.reason.rewritesAllEngineRuns ? 0 : summary.previousLastDayIndex ?? 0
            let expected = Set(rows.indices.filter { $0 >= firstNew || $0 == rows.count - 1 })
            #expect(Set(runs.map(\.dayIndex)) == expected)
        }
    }

    @Test("编排器按 ingest 结果报得晚了的真实场景：来源把一个已闭合周期的开始往后挪 14 小时，编排器只报新的开始；与前一周期隔了 36 小时以上、它原来的位置插进一条更早的占位行——那一行的检查点被核对挡掉，从再前一份续跑，结果与全量重放逐字节相同")
    func shiftedCycleStartInsertsEarlierPlaceholder() async throws {
        let days = SyntheticHistory.days(90, seed: seed &+ 2)
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let engine = RecordingRealEngine(calibrationSimulations: Self.budget)
        let clock = SteppingClock(Date(timeIntervalSince1970: 1_900_000_000))
        let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        let world = World(
            store: store, engine: engine, clock: clock,
            service: EngineService(store: store, profile: profile, seed: seed, now: { clock.now }, engine: engine),
            profile: profile
        )
        let fetchedAt = Date(timeIntervalSince1970: 1_890_000_000)
        for (index, day) in days.enumerated() {
            let end = index + 1 < days.count ? days[index + 1].onset : day.onset.addingTimeInterval(86_400)
            _ = try await store.ingest(cycle: day.closedCycle(end: end), fetchedAt: fetchedAt)
            _ = try await store.ingest(appleDaily: day.appleDaily(end: end, fetchedAt: fetchedAt), fetchedAt: fetchedAt)
            _ = try await store.ingest(sleep: day.sleep(), fetchedAt: fetchedAt)
            _ = try await store.ingest(recovery: day.recovery(), fetchedAt: fetchedAt)
        }
        let target = try #require(days.last)
        _ = try await world.service.run(upTo: target.cycleID, forceReplay: false)
        let targetIndex = engine.lastRows.count - 1

        // 挪的是目标前第二个周期（下标 T−2）；它与前一个周期连续（中间没有占位行），挪后间隔 ≈ 38 小时 > 36 小时。
        let shifted = days[days.count - 3]
        let before = days[days.count - 4]
        try #require(shifted.day == before.day + 1)
        try #require(engine.lastRows[targetIndex - 2].cycleID == shifted.cycleID)
        let newStart = shifted.onset.addingTimeInterval(14 * 3600)
        try #require(newStart.timeIntervalSince(before.onset) > FeatureRowBuilder.missingCycleGapThreshold)
        clock.advance(by: 3_600)
        let revised = CycleRecord(
            cycleID: shifted.cycleID, start: newStart, end: days[days.count - 2].onset, timezoneOffset: shifted.offset,
            strain: shifted.strain, scoreState: .scored, updatedAt: Date(timeIntervalSince1970: 7_000)
        )
        #expect(try await store.ingest(cycle: revised, fetchedAt: clock.now).requiresReplay)

        // 编排器的口径：周期取（新的）开始时刻。旧位置上现在是一条开始早于它的占位行（下标 T−2），挪过的周期在 T−1、目标在 T+1。
        engine.beginRun()
        let output = try await world.service.run(upTo: target.cycleID, forceReplay: true, earliestChange: newStart)
        let rows = engine.lastRows
        #expect(rows.count == targetIndex + 2)
        #expect(rows[targetIndex - 2].cycleID.rawValue.hasPrefix(FeatureRowBuilder.missingCycleIDPrefix))
        #expect(rows[targetIndex - 2].cycleStart < newStart)
        try await verify(world, returned: output)
        // 上界 = min(c − 1, …) = T−2：检查点 T−2 算的是挪之前的那一行（lastCycleID 与摘要都对不上）被挡掉，从 T−3 续跑。
        let summary = try #require(try await store.events(kind: EngineService.replayEventKind).last)
        #expect(try JSONDecoder().decode(EngineReplayEvent.self, from: summary.detail).resumedFromCheckpoint == targetIndex - 3)
    }

    @Test("变化没报（earliestChange 报晚了）：摘要核对不过的检查点被跳过，结果仍与全量重放逐字节相同")
    func unreportedEarlierChangeStillMatches() async throws {
        let days = SyntheticHistory.days(90, seed: seed &+ 1)
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let engine = RecordingRealEngine(calibrationSimulations: Self.budget)
        let clock = SteppingClock(Date(timeIntervalSince1970: 1_900_000_000))
        let profile = UserProfile(sex: .female, ageYears: 33, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        let world = World(
            store: store, engine: engine, clock: clock,
            service: EngineService(store: store, profile: profile, seed: seed, now: { clock.now }, engine: engine),
            profile: profile
        )
        let fetchedAt = Date(timeIntervalSince1970: 1_890_000_000)
        for (index, day) in days.enumerated() {
            let end = index + 1 < days.count ? days[index + 1].onset : day.onset.addingTimeInterval(86_400)
            _ = try await store.ingest(cycle: day.closedCycle(end: end), fetchedAt: fetchedAt)
            _ = try await store.ingest(appleDaily: day.appleDaily(end: end, fetchedAt: fetchedAt), fetchedAt: fetchedAt)
            _ = try await store.ingest(sleep: day.sleep(), fetchedAt: fetchedAt)
            _ = try await store.ingest(recovery: day.recovery(), fetchedAt: fetchedAt)
        }
        let target = try #require(days.last)
        _ = try await world.service.run(upTo: target.cycleID, forceReplay: false)

        // 第 3 行（所有检查点之前）的 recovery 被重算，调用方只报了最后一行的变化。
        clock.advance(by: 3_600)
        let early = days[3]
        _ = try await store.ingest(recovery: early.recovery(updatedAt: 5_000, hrvScale: 0.7), fetchedAt: clock.now)
        engine.beginRun()
        let output = try await world.service.run(upTo: target.cycleID, forceReplay: true, earliestChange: target.onset)
        try await verify(world, returned: output)
        let summary = try #require(try await store.events(kind: EngineService.replayEventKind).last)
        #expect(try JSONDecoder().decode(EngineReplayEvent.self, from: summary.detail).resumedFromCheckpoint == nil)
    }
}
