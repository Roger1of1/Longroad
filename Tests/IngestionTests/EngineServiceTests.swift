import Foundation
import ModelEngine
import Synchronization
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 记录调用的假引擎外壳。`replay` 把快照的 `lastDayIndex` / `lastCycleID` 推到最后一行，`advance` 推到第 t 行，
/// 所以「下一天该走增量」的判断能被真实地测出来。`outputFor` 让单条测试注入发现与降级。
/// 记下每次调用收到的整段行：切片（「最近 60 行 + 新增」）与标签接线都只能从这里看出来。
final class FakeEngineDriver: EngineDriving, Sendable {
    enum Call: Equatable {
        case replay(rows: Int)
        case advance(at: Int)
    }

    private let state = Mutex<(calls: [Call], rows: [FeatureRow])>(([], []))
    private let outputFor: @Sendable (FeatureRow, Int) -> DailyEngineOutput
    /// 审查第三步 S1：为 true 时全量重放交出请求的检查点（与 `advance` 同一种假状态：只有 lastDayIndex / lastCycleID）。
    /// 默认 false = 协议的默认实现（不交检查点），既有测试的调用记录与库里的行都不变。
    private let capturesCheckpoints: Bool
    /// 阶段 7 Task 12：外壳的月经处理（`EngineService` 按它的相位规则决定锚点变化续不续跑）；缺省 `.production`。
    let menstrual: MenstrualTuning

    init(
        capturesCheckpoints: Bool = false,
        menstrual: MenstrualTuning = .production,
        outputFor: @escaping @Sendable (FeatureRow, Int) -> DailyEngineOutput = {
            EngineFixtures.output(cycleID: $0.cycleID, dayIndex: $1)
        }
    ) {
        self.capturesCheckpoints = capturesCheckpoints
        self.menstrual = menstrual
        self.outputFor = outputFor
    }

    func replay(
        rows: [FeatureRow], profile: UserProfile, seed: UInt64, anchor: MenstrualAnchor?,
        memo: inout CalibrationMemo, capturingAt indices: Set<Int>
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput], checkpoints: [Int: EngineSnapshot]) {
        replay(rows: rows, profile: profile, seed: seed, anchor: anchor, cycle: nil, memo: &memo, capturingAt: indices)
    }

    /// 同上，快照与检查点都带上周期模型（锚定相位规则的 `EngineService` 拿它比锚点变化）。
    func replay(
        rows: [FeatureRow], profile: UserProfile, seed: UInt64, anchor: MenstrualAnchor?, cycle: CycleModel?,
        memo: inout CalibrationMemo, capturingAt indices: Set<Int>
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput], checkpoints: [Int: EngineSnapshot]) {
        var result = replay(rows: rows, profile: profile, seed: seed, anchor: anchor)
        result.snapshot.cycleModel = cycle
        guard capturesCheckpoints else { return (result.snapshot, result.outputs, [:]) }
        var checkpoints: [Int: EngineSnapshot] = [:]
        for index in indices where index >= 0 && index < rows.count - 1 {
            var snapshot = EngineSnapshot.initial(profile: profile, seed: seed, anchor: anchor, cycleModel: cycle)
            snapshot.lastDayIndex = index
            snapshot.lastCycleID = rows[index].cycleID
            checkpoints[index] = snapshot
        }
        return (result.snapshot, result.outputs, checkpoints)
    }

    var calls: [Call] { state.withLock { $0.calls } }
    /// 最近一次调用收到的整段行。
    var lastRows: [FeatureRow] { state.withLock { $0.rows } }

    func replay(
        rows: [FeatureRow], profile: UserProfile, seed: UInt64, anchor: MenstrualAnchor?
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        state.withLock {
            $0.calls.append(.replay(rows: rows.count))
            $0.rows = rows
        }
        var snapshot = EngineSnapshot.initial(profile: profile, seed: seed, anchor: anchor)
        snapshot.lastDayIndex = rows.count - 1
        snapshot.lastCycleID = rows.last?.cycleID
        // 与真实引擎同一口径记下处理过的换设备行（`EngineService` 的前置条件 (v) 拿它核对）。
        let changed = rows.indices.filter { rows[$0].hardwareChanged }
        snapshot.hardwareChangeDays = changed.isEmpty ? nil : changed
        let outputs = rows.enumerated().map { outputFor($0.element, $0.offset) }
        return (snapshot, outputs)
    }

    func advance(_ snapshot: inout EngineSnapshot, rows: [FeatureRow], at t: Int) -> DailyEngineOutput {
        state.withLock {
            $0.calls.append(.advance(at: t))
            $0.rows = rows
        }
        snapshot.lastDayIndex = t
        snapshot.lastCycleID = rows[t].cycleID
        if rows[t].hardwareChanged {
            snapshot.hardwareChangeDays = (snapshot.hardwareChangeDays ?? []) + [t]
        }
        return outputFor(rows[t], t)
    }
}

/// 可替换的锚点来源：测试里在两次运行之间换锚点，模拟 HealthKit 新记了一次经期。
actor AnchorBox {
    private(set) var value: MenstrualAnchor?
    /// 为 true 时 `read()` 抛错（模拟锁屏时 HealthKit 读不到经期记录）。
    private(set) var failing = false

    init(_ value: MenstrualAnchor?) {
        self.value = value
    }

    func set(_ newValue: MenstrualAnchor?) {
        value = newValue
    }

    func setFailing(_ failing: Bool) {
        self.failing = failing
    }

    struct ReadFailure: Error {}

    func read() throws -> MenstrualAnchor? {
        if failing { throw ReadFailure() }
        return value
    }
}

/// 串行执行。SwiftData 内存容器并发创建会段错误，见阶段 1 Task 8 的结论。
@Suite("引擎服务", .serialized)
struct EngineServiceTests {

    private let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_918
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    /// 把一组三件套（可带 Apple 日聚合）落进库。`fetchedAt` 用夹具纪元之后的固定时刻。
    private func ingest(_ set: EngineFixtures.DaySet, appleDailies: [AppleDailyRecord] = [], into store: VitalsStore) async throws {
        let fetchedAt = EngineFixtures.date(day: 400)
        for cycle in set.cycles { _ = try await store.ingest(cycle: cycle, fetchedAt: fetchedAt) }
        for sleep in set.sleeps { _ = try await store.ingest(sleep: sleep, fetchedAt: fetchedAt) }
        for recovery in set.recoveries.values.sorted(by: { $0.cycleID.rawValue < $1.cycleID.rawValue }) {
            _ = try await store.ingest(recovery: recovery, fetchedAt: fetchedAt)
        }
        for daily in appleDailies { _ = try await store.ingest(appleDaily: daily, fetchedAt: fetchedAt) }
    }

    private func makeService(
        store: VitalsStore, engine: any EngineDriving, profile: UserProfile? = nil,
        anchorProvider: EngineService.AnchorProvider? = nil
    ) -> EngineService {
        EngineService(
            store: store, profile: profile ?? self.profile, seed: seed, now: { now }, engine: engine,
            anchorProvider: anchorProvider
        )
    }

    private func replayEvents(in store: VitalsStore) async throws -> [EngineReplayEvent] {
        try await store.events(kind: EngineService.replayEventKind)
            .map { try JSONDecoder().decode(EngineReplayEvent.self, from: $0.detail) }
    }

    private func degradedDetails(in store: VitalsStore) async throws -> [(cycleID: String, detail: DegradationDetail)] {
        try await store.events(kind: EventLogEntry.degradedKind)
            .map { ($0.cycleID, try JSONDecoder().decode(DegradationDetail.self, from: $0.detail)) }
    }

    private func savedSnapshot(in store: VitalsStore) async throws -> EngineSnapshot {
        let saved = try #require(try await store.loadEngineSnapshot())
        return try JSONDecoder().decode(EngineSnapshot.self, from: saved.data)
    }

    @Test("真实引擎跑 5 个周期：快照非 nil 且版本正确，engineRun 事件 5 条，返回目标日输出")
    func realEngineFiveCycles() async throws {
        let store = try makeStore()
        let set = EngineFixtures.consecutiveDays(5)
        try await ingest(set, appleDailies: (0..<5).map { EngineFixtures.appleDaily(day: $0) }, into: store)
        let service = makeService(store: store, engine: EngineRunnerDriver())

        let output = try await service.run(upTo: CycleID("5"), forceReplay: false)

        #expect(output?.cycleID == CycleID("5"))
        #expect(output?.dayIndex == 4)
        let saved = try #require(try await store.loadEngineSnapshot())
        #expect(saved.engineVersion == ModelEngine.version)
        let snapshot = try JSONDecoder().decode(EngineSnapshot.self, from: saved.data)
        #expect(snapshot.lastDayIndex == 4)
        #expect(snapshot.lastCycleID == CycleID("5"))
        #expect(snapshot.engineVersion == ModelEngine.version)
        #expect(snapshot.profile == profile)
        // 同一次运行的事件共用一个 recordedAt，按它排序时并列，所以下面只比集合不比顺序。
        let runs = try await store.events(kind: EngineService.engineRunEventKind)
        #expect(runs.count == 5)
        #expect(Set(runs.map(\.cycleID)) == ["1", "2", "3", "4", "5"])
        #expect(runs.allSatisfy { $0.recordedAt == now })
        // engineRun 的 detail 就是 DailyEngineOutput 的 JSON，能解回来，五天各一条。
        let decoded = try runs.map { try JSONDecoder().decode(DailyEngineOutput.self, from: $0.detail) }
        #expect(Set(decoded.map(\.dayIndex)) == [0, 1, 2, 3, 4])
        #expect(decoded.first { $0.dayIndex == 4 } == output)
        #expect(try await replayEvents(in: store).count == 1)
    }

    @Test("快照的 engineVersion 与 ModelEngine.version 不同：走全量重放；同一份快照版本正确时走增量")
    func versionMismatchReplays() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(6), into: store)
        var stale = EngineSnapshot.initial(profile: profile, seed: seed)
        stale.lastDayIndex = 4
        stale.lastCycleID = CycleID("5")
        let payload = try JSONEncoder().encode(stale)

        try await store.saveEngineSnapshot(payload, engineVersion: "1.9.0", at: EngineFixtures.date(day: 4, hour: 23))
        let engine = FakeEngineDriver()
        _ = try await makeService(store: store, engine: engine).run(upTo: CycleID("6"), forceReplay: false)
        #expect(engine.calls == [.replay(rows: 6)])
        #expect(try await replayEvents(in: store).map(\.reason) == [.versionChanged])

        // 对照：同一份快照、正确的版本 → 从第 5 行推进一天。
        let control = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(6), into: control)
        // The service stores its snapshot with the digest of the rows it processed; a hand-placed one without it is
        // checked from the checkpoints first (none here: a full replay).
        try await control.saveEngineSnapshot(
            try await EngineFixtures.storedSnapshotPayload(stale, over: control), engineVersion: ModelEngine.version,
            at: EngineFixtures.date(day: 4, hour: 23)
        )
        try await EngineFixtures.recordHolidayTable(in: control)
        let controlEngine = FakeEngineDriver()
        _ = try await makeService(store: control, engine: controlEngine).run(upTo: CycleID("6"), forceReplay: false)
        #expect(controlEngine.calls == [.advance(at: 5)])
    }

    @Test("app 档案与快照里的不一致（前置条件 iv）：全量重放，理由 profileChanged；档案相同时走增量")
    func profileChangeReplays() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(6), into: store)
        // 快照是按「有月经记录、周期 28 天」的档案建的；app 现在的档案是 40 岁男性——状态布局不同，增量会静默错算。
        let snapshotProfile = UserProfile(sex: .female, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: 28)
        var stored = EngineSnapshot.initial(profile: snapshotProfile, seed: seed)
        stored.lastDayIndex = 4
        stored.lastCycleID = CycleID("5")
        let payload = try JSONEncoder().encode(stored)
        try await store.saveEngineSnapshot(payload, engineVersion: ModelEngine.version, at: EngineFixtures.date(day: 4, hour: 23))

        let engine = FakeEngineDriver()
        _ = try await makeService(store: store, engine: engine).run(upTo: CycleID("6"), forceReplay: false)
        #expect(engine.calls == [.replay(rows: 6)])
        let summaries = try await replayEvents(in: store)
        #expect(summaries.map(\.reason) == [.profileChanged])
        #expect(summaries.first?.previousLastDayIndex == 4)
        // 重放后的快照带上了 app 当前的档案。
        #expect(try await savedSnapshot(in: store).profile == profile)

        // 对照：档案相同 → 增量。
        let control = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(6), into: control)
        // The service stores its snapshot with the digest of the rows it processed; a hand-placed one without it is
        // checked from the checkpoints first (none here: a full replay).
        try await control.saveEngineSnapshot(
            try await EngineFixtures.storedSnapshotPayload(stored, over: control), engineVersion: ModelEngine.version,
            at: EngineFixtures.date(day: 4, hour: 23)
        )
        try await EngineFixtures.recordHolidayTable(in: control)
        let controlEngine = FakeEngineDriver()
        _ = try await makeService(store: control, engine: controlEngine, profile: snapshotProfile)
            .run(upTo: CycleID("6"), forceReplay: false)
        #expect(controlEngine.calls == [.advance(at: 5)])
    }

    @Test("快照的种子与服务的不同（导入备份换回了原装机的种子，导入前在跑的旧引擎事后写回了旧种子的快照）：本可增量的新一天也全量重放，理由 seedChanged，快照换成服务的种子；种子相同时走增量")
    func seedChangeReplays() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(6), into: store)
        // 快照是本机首装时的种子跑出来的；导入备份后 app 用回原装机的种子（`EngineSeed`）重建了引擎服务。
        let localSeed: UInt64 = 0xDEAD_BEEF
        var stored = EngineSnapshot.initial(profile: profile, seed: localSeed)
        stored.lastDayIndex = 4
        stored.lastCycleID = CycleID("5")
        let payload = try JSONEncoder().encode(stored)
        try await store.saveEngineSnapshot(payload, engineVersion: ModelEngine.version, at: EngineFixtures.date(day: 4, hour: 23))
        try await EngineFixtures.recordHolidayTable(in: store)

        let engine = FakeEngineDriver()
        _ = try await makeService(store: store, engine: engine).run(upTo: CycleID("6"), forceReplay: false)
        #expect(engine.calls == [.replay(rows: 6)])
        let summaries = try await replayEvents(in: store)
        #expect(summaries.map(\.reason) == [.seedChanged])
        #expect(summaries.first?.previousLastDayIndex == 4)
        #expect(try await savedSnapshot(in: store).seed == seed)
        #expect(EngineReplayReason.seedChanged.rewritesAllEngineRuns, "种子变了校准阈值就变，已处理的天按新种子的输出都可能不同")

        // 之后种子不再变：下一天照常增量。
        try await ingest(EngineFixtures.consecutiveDays(1, from: 6), into: store)
        _ = try await makeService(store: store, engine: engine).run(upTo: CycleID("7"), forceReplay: false)
        #expect(engine.calls == [.replay(rows: 6), .advance(at: 6)])

        // 对照：同一份快照、服务用同一个种子 → 从第 5 行推进一天。
        let control = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(6), into: control)
        // The service stores its snapshot with the digest of the rows it processed; a hand-placed one without it is
        // checked from the checkpoints first (none here: a full replay).
        try await control.saveEngineSnapshot(
            try await EngineFixtures.storedSnapshotPayload(stored, over: control), engineVersion: ModelEngine.version,
            at: EngineFixtures.date(day: 4, hour: 23)
        )
        try await EngineFixtures.recordHolidayTable(in: control)
        let controlEngine = FakeEngineDriver()
        let sameSeed = EngineService(store: control, profile: profile, seed: localSeed, now: { now }, engine: controlEngine)
        _ = try await sameSeed.run(upTo: CycleID("6"), forceReplay: false)
        #expect(controlEngine.calls == [.advance(at: 5)])
    }

    @Test("种子变了且调用方带了 earliestChange 的强制重放：不从检查点续跑（检查点是旧种子的），理由记 seedChanged 而不是 forced；真实引擎的结果与新库用新种子全量重放逐位相同")
    func seedChangeBeatsCheckpointResume() async throws {
        let engine = EngineRunnerDriver(calibrationSimulations: 200)
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(70), into: store)
        let original = EngineService(store: store, profile: profile, seed: 0xDEAD_BEEF, now: { now }, engine: engine)
        _ = try await original.run(upTo: CycleID("70"), forceReplay: false)
        #expect(!(try await store.loadStates(featureKeyPrefix: EngineCheckpointPolicy.featureKeyPrefix)).isEmpty)

        let restored = EngineService(store: store, profile: profile, seed: seed, now: { now }, engine: engine)
        _ = try await restored.run(upTo: CycleID("70"), forceReplay: true, earliestChange: EngineFixtures.date(day: 69, hour: 23))
        let replay = try #require(try await replayEvents(in: store).last)
        #expect(replay.reason == .seedChanged)
        #expect(replay.from == 0 && replay.resumedFromCheckpoint == nil)
        // 语义性重放：70 天的 engineRun 全部重写（第一次 70 条 + 这次 70 条）。
        #expect(try await store.events(kind: EngineService.engineRunEventKind).count == 140)

        let fresh = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(70), into: fresh)
        _ = try await EngineService(store: fresh, profile: profile, seed: seed, now: { now }, engine: engine)
            .run(upTo: CycleID("70"), forceReplay: false)
        #expect(try await savedSnapshot(in: store) == (try await savedSnapshot(in: fresh)))
    }

    @Test("第二天在快照上推进一天，不重放；engineRun 累计 6 条")
    func nextDayAdvancesIncrementally() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(5), into: store)
        let engine = FakeEngineDriver()
        let service = makeService(store: store, engine: engine)

        _ = try await service.run(upTo: CycleID("5"), forceReplay: false)
        try await ingest(EngineFixtures.consecutiveDays(1, from: 5), into: store)
        let output = try await service.run(upTo: CycleID("6"), forceReplay: false)

        #expect(engine.calls == [.replay(rows: 5), .advance(at: 5)])
        #expect(output?.dayIndex == 5)
        #expect(try await store.events(kind: EngineService.engineRunEventKind).count == 6)
        #expect(try await savedSnapshot(in: store).lastDayIndex == 5)
        #expect(try await replayEvents(in: store).count == 1)
    }

    @Test("隔了几天再触发：从快照逐日推进到目标，t 是绝对下标，每天一条 engineRun")
    func multiDayAdvanceWalksEveryIndex() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(3), into: store)
        let engine = FakeEngineDriver()
        let service = makeService(store: store, engine: engine)
        _ = try await service.run(upTo: CycleID("3"), forceReplay: false)

        try await ingest(EngineFixtures.consecutiveDays(2, from: 3), into: store)
        let output = try await service.run(upTo: CycleID("5"), forceReplay: false)

        #expect(engine.calls == [.replay(rows: 3), .advance(at: 3), .advance(at: 4)])
        #expect(output?.dayIndex == 4)
        #expect(output?.cycleID == CycleID("5"))
        let runs = try await store.events(kind: EngineService.engineRunEventKind)
        #expect(runs.count == 5)
        #expect(runs.filter { $0.cycleID == "4" }.count == 1)
        #expect(runs.filter { $0.cycleID == "5" }.count == 1)
        #expect(try await savedSnapshot(in: store).lastDayIndex == 4)
    }

    @Test("行永远从库里第一个周期建起（风险闸约定）：71 个周期时推进第 71 天收到 71 行、t = 70")
    func rowsAlwaysStartFromFirstStoredCycle() async throws {
        // 「最近 60 行 + 新增」的切片会让快照里的绝对下标失效：这里 71 > 60，切片会把行数变成 61、t 变成 60。
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(70), into: store)
        let engine = FakeEngineDriver()
        let service = makeService(store: store, engine: engine)
        _ = try await service.run(upTo: CycleID("70"), forceReplay: false)
        #expect(engine.lastRows.count == 70)

        try await ingest(EngineFixtures.consecutiveDays(1, from: 70), into: store)
        _ = try await service.run(upTo: CycleID("71"), forceReplay: false)

        #expect(engine.calls == [.replay(rows: 70), .advance(at: 70)])
        let rows = engine.lastRows
        #expect(rows.count == 71)
        #expect(rows.first?.cycleID == CycleID("1"))
        #expect(rows[70].cycleID == CycleID("71"))
        #expect(rows.map(\.cycleID.rawValue) == (1...71).map(String.init))
        let snapshot = try await savedSnapshot(in: store)
        #expect(snapshot.lastDayIndex == 70)
        #expect(snapshot.lastCycleID == CycleID("71"))
    }

    @Test("forceReplay 为 true 时即使快照可用也全量重放")
    func forceReplayReplays() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(5), into: store)
        let engine = FakeEngineDriver()
        let service = makeService(store: store, engine: engine)

        _ = try await service.run(upTo: CycleID("5"), forceReplay: false)
        _ = try await service.run(upTo: CycleID("5"), forceReplay: true)

        #expect(engine.calls == [.replay(rows: 5), .replay(rows: 5)])
        #expect(Set(try await replayEvents(in: store).map(\.reason)) == [.noSnapshot, .forced])
    }

    @Test("快照解不开时全量重放，理由 undecodableSnapshot")
    func undecodableSnapshotReplays() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(5), into: store)
        try await store.saveEngineSnapshot(Data("not json".utf8), engineVersion: ModelEngine.version, at: EngineFixtures.date(day: 4, hour: 23))
        let engine = FakeEngineDriver()

        _ = try await makeService(store: store, engine: engine).run(upTo: CycleID("5"), forceReplay: false)

        #expect(engine.calls == [.replay(rows: 5)])
        #expect(try await replayEvents(in: store).map(\.reason) == [.undecodableSnapshot])
    }

    @Test("回填插入了更早的周期：lastCycleID 的下标不再等于 lastDayIndex，全量重放")
    func backfilledEarlierCycleReplays() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(5, from: 1), into: store)      // 周期 2…6
        let engine = FakeEngineDriver()
        let service = makeService(store: store, engine: engine)
        _ = try await service.run(upTo: CycleID("6"), forceReplay: false)

        try await ingest(EngineFixtures.consecutiveDays(1, from: 0), into: store)      // 回填周期 1
        _ = try await service.run(upTo: CycleID("6"), forceReplay: false)

        #expect(engine.calls == [.replay(rows: 5), .replay(rows: 6)])
        #expect(Set(try await replayEvents(in: store).map(\.reason)) == [.noSnapshot, .historyChanged])
    }

    @Test("目标周期的下标不大于 lastDayIndex（重跑已处理的那天）：全量重放到目标为止")
    func targetAlreadyProcessedReplays() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(5), into: store)
        let engine = FakeEngineDriver()
        let service = makeService(store: store, engine: engine)

        _ = try await service.run(upTo: CycleID("5"), forceReplay: false)
        let output = try await service.run(upTo: CycleID("4"), forceReplay: false)

        #expect(engine.calls == [.replay(rows: 5), .replay(rows: 4)])
        #expect(output?.cycleID == CycleID("4"))
        #expect(Set(try await replayEvents(in: store).map(\.reason)) == [.noSnapshot, .targetAlreadyProcessed])
        #expect(try await savedSnapshot(in: store).lastCycleID == CycleID("4"))
    }

    @Test("重放只为新的天与目标日写事件：5 → 6 → 7，不是 5 → 11 → 17，也不是 5 → 6 → 6")
    func replayEventsCoverNewDaysAndTargetOnly() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(5), into: store)
        let service = makeService(store: store, engine: FakeEngineDriver())
        _ = try await service.run(upTo: CycleID("5"), forceReplay: false)
        #expect(try await store.events(kind: EngineService.engineRunEventKind).count == 5)

        try await ingest(EngineFixtures.consecutiveDays(1, from: 5), into: store)
        _ = try await service.run(upTo: CycleID("6"), forceReplay: true)
        let afterNewDay = try await store.events(kind: EngineService.engineRunEventKind)
        // 重放时上次的最后一行（5）也重写：它的白天字段到今天才齐（WHOOP 模型），
        // 今天的重放才第一次算出它的完整输出。所以 5 有 2 条、6 有 1 条，共 7。
        #expect(afterNewDay.count == 7)
        #expect(afterNewDay.filter { $0.cycleID == "6" }.count == 1)
        #expect(afterNewDay.filter { $0.cycleID == "5" }.count == 2)
        #expect(afterNewDay.filter { $0.cycleID == "4" }.count == 1)

        _ = try await service.run(upTo: CycleID("6"), forceReplay: true)
        let afterSameDay = try await store.events(kind: EngineService.engineRunEventKind)
        // 同日重跑：上次最后一行就是 6 自己，只重写 6。
        #expect(afterSameDay.count == 8)
        #expect(afterSameDay.filter { $0.cycleID == "6" }.count == 2)
        #expect(afterSameDay.filter { $0.cycleID == "5" }.count == 2)
    }

    @Test(
        "语义性全量重放（引擎版本、档案、种子、换设备日期、假日表、影响到已处理夜的月经周期或身体不适标签变了）为全部天重写 engineRun，每个周期最新的一条来自这次；finding / degraded 仍只写新天，不重复；之后的普通重放与增量照旧",
        arguments: [
            EngineReplayReason.versionChanged, .profileChanged, .seedChanged, .hardwareChangesChanged, .holidayTableChanged,
            .menstrualAnchorChanged, .userStateTagsChanged,
        ]
    )
    func semanticReplayRewritesEveryEngineRun(reason: EngineReplayReason) async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(6), into: store)
        let clock = SteppingClock(now)
        let steps = BehaviorFinding(key: .steps, slopePerWeek: -300, probabilityDeclining: 0.97, cumulativeChange: -2_100, weeks: 8)
        // 月经周期变化只在锚定相位规则的外壳上触发续跑 / 重放（阶段 7 Task 12）；其余理由用生产外壳。
        let menstrual = reason == .menstrualAnchorChanged
            ? MenstrualTuning(phaseRule: .anchoredCycle, handling: .stratifiedR0) : MenstrualTuning.production
        let engine = FakeEngineDriver(menstrual: menstrual) { row, dayIndex in
            EngineFixtures.output(
                cycleID: row.cycleID, dayIndex: dayIndex,
                behaviorFindings: dayIndex == 2 ? [steps] : [],
                degradations: dayIndex == 1 ? [Degradation(key: "lnRMSSD.missing", reason: "当夜 lnRMSSD 缺失")] : []
            )
        }
        func service(
            profile: UserProfile? = nil, seed: UInt64? = nil, holidays: HolidayCalendar = .weekdayOnly, changes: [Date] = [],
            cycle: CycleModel? = nil
        ) -> EngineService {
            EngineService(
                store: store, profile: profile ?? self.profile, seed: seed ?? self.seed, now: { clock.tick() }, engine: engine,
                cycleProvider: cycle.map { cycle in { @Sendable in cycle } }, holidays: { holidays }, hardwareChanges: { changes },
                labels: reason == .userStateTagsChanged ? .withoutAltitude : .production
            )
        }
        _ = try await service().run(upTo: CycleID("6"), forceReplay: false)
        let firstRun = try await store.events(kind: EngineService.engineRunEventKind)
        #expect(firstRun.count == 6)
        #expect(try await store.events(kind: EngineService.findingEventKind).count == 1)
        #expect(try await degradedDetails(in: store).count == 1)

        let changed: EngineService
        switch reason {
        case .versionChanged:
            let saved = try #require(try await store.loadEngineSnapshot())
            try await store.saveEngineSnapshot(saved.data, engineVersion: "2.0.0", at: EngineFixtures.date(day: 5, hour: 23))
            changed = service()
        case .profileChanged:
            changed = service(profile: UserProfile(sex: .male, ageYears: 41, isRegularlyTrained: false, menstrualCycleLengthDays: nil))
        case .seedChanged:
            changed = service(seed: seed &+ 1)
        case .hardwareChangesChanged:
            changed = service(changes: [EngineFixtures.date(day: 2, hour: 12)])
        case .holidayTableChanged:
            changed = service(holidays: HolidayCalendar(
                region: "CN", coveredYears: [2026], restDays: ["2026-09-03"], makeUpWorkdays: [], sources: []
            ))
        case .menstrualAnchorChanged:
            // 阶段 7 Task 12（锚定相位规则的外壳）：补登的起点落在第 0 夜，最早受影响夜 = 第 0 行，没有更早的检查点 → 全量重放、全部天重写。
            changed = service(cycle: CycleModel(periodStarts: [EngineFixtures.date(day: 0)], fallbackCycleLengthDays: 28))
        case .userStateTagsChanged:
            // 阶段 7 Task 15：补标第 0 夜身体不适，最早受影响行 = 第 0 行，没有更早的检查点 → 全量重放、全部天重写。
            let tag = UserStateTag(
                id: "state.1", kind: .feelingUnwell, firstDay: EngineFixtures.date(day: 0), lastDay: EngineFixtures.date(day: 0),
                createdAt: now, source: .userTag
            )
            try await store.appendEvent(
                cycleID: "6", kind: UserStateTagChange.eventKind,
                detail: try CanonicalJSON.encode(UserStateTagChange(action: .upsert, tag: tag)), at: now
            )
            changed = service()
        case .noSnapshot, .undecodableSnapshot, .forced, .historyChanged, .targetAlreadyProcessed, .processedRowsChanged:
            Issue.record("不是语义性重放的理由")
            return
        }
        _ = try await changed.run(upTo: CycleID("6"), forceReplay: false)
        #expect(try await replayEvents(in: store).last?.reason == reason)

        // 全部 6 天各多一条 engineRun，且都晚于第一次运行的：消费方取每个周期 recordedAt 最新的一条，拿到的全是新口径。
        let runs = try await store.events(kind: EngineService.engineRunEventKind)
        #expect(runs.count == 12)
        let firstRunEnd = try #require(firstRun.map(\.recordedAt).max())
        let rewritten = runs.filter { $0.recordedAt > firstRunEnd }
        #expect(rewritten.map(\.cycleID).sorted() == ["1", "2", "3", "4", "5", "6"])
        // finding 与 degraded 只按 R-17-2 的新天集合（上次最后一行 5 ∪ 目标 5）写：第 2 天的发现、第 1 天的降级不重写、不重推。
        #expect(try await store.events(kind: EngineService.findingEventKind).count == 1)
        #expect(try await degradedDetails(in: store).count == 1)

        // 输入不再变：同日强制重放只重写目标一天，第二天增量只写新的一天。
        _ = try await changed.run(upTo: CycleID("6"), forceReplay: true)
        #expect(try await replayEvents(in: store).last?.reason == .forced)
        #expect(try await store.events(kind: EngineService.engineRunEventKind).count == 13)
        try await ingest(EngineFixtures.consecutiveDays(1, from: 6), into: store)
        _ = try await changed.run(upTo: CycleID("7"), forceReplay: false)
        #expect(try await store.events(kind: EngineService.engineRunEventKind).count == 14)
    }

    @Test("engineReplay 摘要：rows、from、to、previousLastDayIndex、reason、engineVersion 逐一正确")
    func replaySummaryFields() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(5), into: store)
        let service = makeService(store: store, engine: FakeEngineDriver())

        _ = try await service.run(upTo: CycleID("5"), forceReplay: false)
        _ = try await service.run(upTo: CycleID("5"), forceReplay: true)

        // 两次运行的 recordedAt 相同（注入的时钟固定），按 reason 排序后再比。
        let summaries = try await replayEvents(in: store).sorted { $0.reason.rawValue < $1.reason.rawValue }
        #expect(summaries == [
            EngineReplayEvent(engineVersion: ModelEngine.version, reason: .forced, rows: 5, from: 0, to: 4, previousLastDayIndex: 4),
            EngineReplayEvent(engineVersion: ModelEngine.version, reason: .noSnapshot, rows: 5, from: 0, to: 4, previousLastDayIndex: nil),
        ])
        let raw = try await store.events(kind: EngineService.replayEventKind)
        #expect(raw.map(\.cycleID) == ["5", "5"])
        #expect(raw.allSatisfy { $0.recordedAt == now })
    }

    @Test("长期层与行为层的发现各写一条 finding 事件，能解回原结构")
    func findingsBecomeFindingEvents() async throws {
        let longTerm = LongTermFinding(
            key: .sleepRHR, cumulativeChange: -1.5, credibleInterval: -2.4...(-0.6),
            isImprovement: true, exceedsMDC: true, exceedsMCID: false, evaluatedAtDay: 4
        )
        let behavior = BehaviorFinding(key: .steps, slopePerWeek: -350, probabilityDeclining: 0.97, cumulativeChange: -2_800, weeks: 8)
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(5), into: store)
        let engine = FakeEngineDriver { row, dayIndex in
            EngineFixtures.output(
                cycleID: row.cycleID, dayIndex: dayIndex,
                longTermFindings: dayIndex == 4 ? [longTerm] : [],
                behaviorFindings: dayIndex == 4 ? [behavior] : []
            )
        }

        _ = try await makeService(store: store, engine: engine).run(upTo: CycleID("5"), forceReplay: false)

        let events = try await store.events(kind: EngineService.findingEventKind)
        #expect(events.map(\.cycleID) == ["5", "5"])
        let decoded = try events
            .map { try JSONDecoder().decode(EngineFindingEvent.self, from: $0.detail) }
            .sorted { $0.layer.rawValue < $1.layer.rawValue }      // "behavior" < "longTerm"
        // 周报按发现所在周期的时刻判龄：事件带上那一行的周期开始（第 4 行 = 周期 "5"，第 4 天 23:00）。
        let cycleStart = EngineFixtures.date(day: 4, hour: 23)
        #expect(decoded == [
            EngineFindingEvent(dayIndex: 4, layer: .behavior, longTerm: nil, behavior: behavior, cycleStart: cycleStart),
            EngineFindingEvent(dayIndex: 4, layer: .longTerm, longTerm: longTerm, behavior: nil, cycleStart: cycleStart),
        ])
    }

    @Test("finding 事件没有 cycleStart 键（这一版之前落的）照样解得开，cycleStart 为 nil；有值时往返相等")
    func findingEventCycleStartIsOptional() throws {
        let legacy = Data(#"{"dayIndex":3,"layer":"behavior","behavior":{"key":"steps","slopePerWeek":-300,"probabilityDeclining":0.97,"cumulativeChange":-2100,"weeks":8}}"#.utf8)
        let decoded = try JSONDecoder().decode(EngineFindingEvent.self, from: legacy)
        #expect(decoded.cycleStart == nil)
        #expect(decoded.behavior?.key == .steps)
        let withStart = EngineFindingEvent(
            dayIndex: 3, layer: .behavior, longTerm: nil, behavior: decoded.behavior, cycleStart: EngineFixtures.date(day: 3, hour: 23)
        )
        #expect(try JSONDecoder().decode(EngineFindingEvent.self, from: try JSONEncoder().encode(withStart)) == withStart)
    }

    @Test("输出里的降级与 recovery.sleepID 不一致各落一条 degraded；不一致只在首次处理那一行时记")
    func degradationsAndPairingMismatchBecomeDegradedEvents() async throws {
        let store = try makeStore()
        var set = EngineFixtures.consecutiveDays(5)
        set.recoveries[CycleID("2")] = EngineFixtures.recovery(day: 1, sleepID: "ghost")
        try await ingest(set, into: store)
        let engine = FakeEngineDriver { row, dayIndex in
            EngineFixtures.output(
                cycleID: row.cycleID, dayIndex: dayIndex,
                degradations: dayIndex == 2 ? [Degradation(key: "lnRMSSD.missing", reason: "当夜 lnRMSSD 缺失")] : []
            )
        }
        let service = makeService(store: store, engine: engine)

        _ = try await service.run(upTo: CycleID("5"), forceReplay: false)
        let first = try await degradedDetails(in: store)
        #expect(first.count == 2)
        #expect(Set(first.map(\.detail.key)) == ["lnRMSSD.missing", SettlementDegradation.recoverySleepMismatch])
        let mismatch = try #require(first.first { $0.detail.key == SettlementDegradation.recoverySleepMismatch })
        #expect(mismatch.cycleID == "2")
        #expect(mismatch.detail.reason.contains("ghost"))
        #expect(mismatch.detail.reason.contains("s2"))
        let missing = try #require(first.first { $0.detail.key == "lnRMSSD.missing" })
        #expect(missing.cycleID == "3")

        // 第二天增量：第 1 行不是新处理的行，不重复记不一致；第 5 行没有降级。
        try await ingest(EngineFixtures.consecutiveDays(1, from: 5), into: store)
        _ = try await service.run(upTo: CycleID("6"), forceReplay: false)
        #expect(try await degradedDetails(in: store).count == 2)
    }

    @Test("降级按 (周期, key) 去重：同日重跑的目标、次日重放里上次的最后一行不再重记已记过的降级与配对不一致；重算后新出现的 key 照落")
    func degradationsAreNotRelogged() async throws {
        let store = try makeStore()
        var set = EngineFixtures.consecutiveDays(5)
        set.recoveries[CycleID("5")] = EngineFixtures.recovery(day: 4, sleepID: "ghost")
        try await ingest(set, into: store)
        // 第 4 行（周期 5）的降级：前两次运行只有 lnRMSSD 缺失；白天字段到齐之后的重算（第三次）多一条静息心率缺失。
        let complete = Mutex(false)
        let engine = FakeEngineDriver { row, dayIndex in
            var degradations: [Degradation] = []
            if dayIndex == 4 {
                degradations.append(Degradation(key: "lnRMSSD.missing", reason: "当夜 lnRMSSD 缺失"))
                if complete.withLock({ $0 }) {
                    degradations.append(Degradation(key: "restingHeartRate.missing", reason: "当夜静息心率缺失"))
                }
            }
            return EngineFixtures.output(cycleID: row.cycleID, dayIndex: dayIndex, degradations: degradations)
        }
        let service = makeService(store: store, engine: engine)
        func recorded() async throws -> [String] {
            try await degradedDetails(in: store).map { "\($0.cycleID):\($0.detail.key)" }.sorted()
        }

        _ = try await service.run(upTo: CycleID("5"), forceReplay: false)
        let first = try await recorded()
        #expect(first == ["5:lnRMSSD.missing", "5:\(SettlementDegradation.recoverySleepMismatch)"])

        // 同日重跑（临时结算之后打分、回填后的重结算）：目标照写 engineRun，降级与配对不一致不再重记。
        _ = try await service.run(upTo: CycleID("5"), forceReplay: true)
        #expect(try await store.events(kind: EngineService.engineRunEventKind).filter { $0.cycleID == "5" }.count == 2)
        #expect(try await recorded() == first)

        // 次日：上次的最后一行（5）在 R-17-2 集合里重算、重写 engineRun；已记过的降级不重记，重算后新出现的 key 落一条。
        complete.withLock { $0 = true }
        try await ingest(EngineFixtures.consecutiveDays(1, from: 5), into: store)
        _ = try await service.run(upTo: CycleID("6"), forceReplay: true)
        #expect(try await store.events(kind: EngineService.engineRunEventKind).filter { $0.cycleID == "5" }.count == 3)
        #expect(try await recorded() == (first + ["5:restingHeartRate.missing"]).sorted())
    }

    @Test("序列器的标签进了喂给引擎的行：时区东移那一行带 TRAVEL，前一行不带")
    func sequencerLabelsReachEngineRows() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(8, offset: { $0 >= 4 ? 3 * 3600 : 0 }), into: store)
        let engine = FakeEngineDriver()

        _ = try await makeService(store: store, engine: engine).run(upTo: CycleID("8"), forceReplay: false)

        let rows = engine.lastRows
        #expect(rows.count == 8)
        #expect(rows[3].labels.contains(.travel) == false)
        #expect(rows[4].labels.contains(.travel) == true)
        #expect(rows[6].labels.contains(.travel) == true)
        #expect(rows[7].labels.contains(.travel) == false)
    }

    // MARK: - 月经锚点（阶段 3 Task 2）

    private let femaleProfile = UserProfile(sex: .female, ageYears: 30, isRegularlyTrained: false, menstrualCycleLengthDays: 28)

    @Test("锚点进快照且不触发重放：重放时写进快照；次日锚点变了（新经期）走增量、快照里是新锚点；LUTEAL 标签按锚点进行")
    func anchorReachesSnapshotWithoutReplay() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(20), into: store)
        let engine = FakeEngineDriver()
        // 第一次：经期起点 = 第 0 天零点 → 第 14…19 天的夜（锚点日 = 第 d 天）是黄体期
        let firstAnchor = MenstrualAnchor(periodStarts: [EngineFixtures.date(day: 0)], cycleLengthDays: 28)
        let provider = AnchorBox(firstAnchor)
        let service = makeService(store: store, engine: engine, profile: femaleProfile) { await provider.value }

        _ = try await service.run(upTo: CycleID("20"), forceReplay: false)
        #expect(engine.calls == [.replay(rows: 20)])
        #expect(try await savedSnapshot(in: store).anchor == firstAnchor)
        let rows = engine.lastRows
        #expect(rows[13].labels.contains(.luteal) == false)
        #expect(rows[14].labels.contains(.luteal) == true)
        #expect(rows[19].labels.contains(.luteal) == true)

        // 第二次：又记了一次经期（第 20 天）→ 锚点变化；仍走增量，快照里是新锚点，第 20 夜相位归零、不是黄体期
        let secondAnchor = MenstrualAnchor(
            periodStarts: [EngineFixtures.date(day: 0), EngineFixtures.date(day: 20)], cycleLengthDays: 28
        )
        await provider.set(secondAnchor)
        try await ingest(EngineFixtures.consecutiveDays(1, from: 20), into: store)
        _ = try await service.run(upTo: CycleID("21"), forceReplay: false)
        #expect(engine.calls == [.replay(rows: 20), .advance(at: 20)])
        #expect(try await savedSnapshot(in: store).anchor == secondAnchor)
        #expect(engine.lastRows[20].labels.contains(.luteal) == false)
        #expect(try await replayEvents(in: store).count == 1)
    }

    @Test("锚点读取失败：按无锚点运行——不打 LUTEAL、快照 anchor 为 nil、引擎照常推进")
    func anchorFailureFallsBackToNoAnchor() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(20), into: store)
        let engine = FakeEngineDriver()
        struct AnchorFailure: Error {}
        let service = makeService(store: store, engine: engine, profile: femaleProfile) { throw AnchorFailure() }

        let output = try await service.run(upTo: CycleID("20"), forceReplay: false)
        #expect(output?.dayIndex == 19)
        #expect(engine.calls == [.replay(rows: 20)])
        #expect(try await savedSnapshot(in: store).anchor == nil)
        #expect(engine.lastRows.allSatisfy { !$0.labels.contains(.luteal) })
    }

    @Test("没有锚点来源（男性档案的默认）：快照 anchor 为 nil，行里没有 LUTEAL")
    func noAnchorProviderMeansNoAnchor() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(20), into: store)
        let engine = FakeEngineDriver()
        _ = try await makeService(store: store, engine: engine).run(upTo: CycleID("20"), forceReplay: false)
        #expect(try await savedSnapshot(in: store).anchor == nil)
        #expect(engine.lastRows.allSatisfy { !$0.labels.contains(.luteal) })
    }

    @Test("目标周期不在库里：返回 nil，不调引擎、不写快照、不写事件")
    func unknownTargetReturnsNilWithoutSnapshot() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(3), into: store)
        let engine = FakeEngineDriver()

        let output = try await makeService(store: store, engine: engine).run(upTo: CycleID("nope"), forceReplay: false)

        #expect(output == nil)
        #expect(engine.calls.isEmpty)
        #expect(try await store.loadEngineSnapshot() == nil)
        #expect(try await store.eventCount() == 0)
    }

    @Test("The snapshot row is stamped with the target cycle's start, not the write time")
    func snapshotIsStampedWithTargetCycleStart() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(5), into: store)
        _ = try await makeService(store: store, engine: FakeEngineDriver()).run(upTo: CycleID("5"), forceReplay: false)

        let rows = try await store.loadStates(featureKeyPrefix: EngineStateRecord.snapshotFeatureKey)
        #expect(rows.map { $0.updatedAt } == [EngineFixtures.date(day: 4, hour: 23)])
    }

    // MARK: - 阶段 3 Task 11：导入去重（承接清单第一节第 2 条）与 missing 降级收窄

    @Test("导入后无快照重放：已有 engineRun 事件的周期不再重写 engineRun / finding / degraded，只补没有的；摘要带 skippedEventCycles")
    func importedEventsAreNotRewrittenOnNoSnapshotReplay() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(6), into: store)
        // 模拟从备份导入：第 1–4 天（周期 "1"…"4"）各已有一条 engineRun、一条 finding、一条 degraded；没有快照。
        let importedAt = EngineFixtures.date(day: 3)
        let encoder = JSONEncoder()
        var imported: [(cycleID: String, kind: String, detail: Data, at: Date)] = []
        for day in 0..<4 {
            let output = EngineFixtures.output(cycleID: CycleID("\(day + 1)"), dayIndex: day)
            imported.append(("\(day + 1)", EngineService.engineRunEventKind, try encoder.encode(output), importedAt))
            imported.append(("\(day + 1)", EngineService.findingEventKind, Data("{}".utf8), importedAt))
            imported.append(("\(day + 1)", EventLogEntry.degradedKind, try encoder.encode(DegradationDetail(key: "lnRMSSD.missing", reason: "x")), importedAt))
        }
        try await store.appendEvents(imported)
        #expect(try await store.loadEngineSnapshot() == nil)

        // 每一天都有一条降级与一条长期发现，让三种事件都有机会被重写。
        let engine = FakeEngineDriver { row, dayIndex in
            EngineFixtures.output(
                cycleID: row.cycleID, dayIndex: dayIndex,
                degradations: [Degradation(key: "sleepRHR.missing", reason: "当夜 sleepRHR 缺失")]
            )
        }
        _ = try await makeService(store: store, engine: engine).run(upTo: CycleID("6"), forceReplay: false)

        // 周期 1–4 的三种事件各仍是导入的那一条；周期 5、6 各新写一条 engineRun 与一条 degraded。
        let runs = try await store.events(kind: EngineService.engineRunEventKind)
        for cycle in ["1", "2", "3", "4"] {
            #expect(runs.filter { $0.cycleID == cycle }.count == 1, "周期 \(cycle) 的 engineRun 不该重写")
            #expect(runs.first { $0.cycleID == cycle }?.recordedAt == importedAt)
        }
        #expect(runs.filter { $0.cycleID == "5" }.count == 1)
        #expect(runs.filter { $0.cycleID == "6" }.count == 1)
        #expect(runs.count == 6)
        #expect(try await store.events(kind: EngineService.findingEventKind).count == 4)
        let degraded = try await degradedDetails(in: store)
        #expect(degraded.filter { $0.cycleID == "1" }.count == 1)
        #expect(degraded.filter { $0.cycleID == "5" || $0.cycleID == "6" }.count == 2)
        let replays = try await replayEvents(in: store)
        #expect(replays.map(\.reason) == [.noSnapshot])
        #expect(replays.first?.skippedEventCycles == 4)
        // 快照照常落盘：下一次是增量。
        #expect(try await store.loadEngineSnapshot() != nil)
    }

    @Test("非 noSnapshot 的重放（forced）不做导入去重：目标日照常再写一条 engineRun，skippedEventCycles 为 0")
    func forcedReplayDoesNotDeduplicate() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(5), into: store)
        let service = makeService(store: store, engine: FakeEngineDriver())
        _ = try await service.run(upTo: CycleID("5"), forceReplay: false)
        _ = try await service.run(upTo: CycleID("5"), forceReplay: true)
        let runs = try await store.events(kind: EngineService.engineRunEventKind)
        #expect(runs.filter { $0.cycleID == "5" }.count == 2)
        let replays = try await replayEvents(in: store)
        #expect(replays.map(\.skippedEventCycles) == [0, 0])
    }

    @Test("旧的 engineReplay 事件（没有 skippedEventCycles 键）解码为 0")
    func replayEventDecodesWithoutSkippedKey() throws {
        let legacy = Data(#"{"engineVersion":"2.1.0","from":0,"previousLastDayIndex":null,"reason":"noSnapshot","rows":5,"to":4}"#.utf8)
        let decoded = try JSONDecoder().decode(EngineReplayEvent.self, from: legacy)
        #expect(decoded.skippedEventCycles == 0)
        #expect(decoded.previousLastDayIndex == nil)
    }

    @Test("引擎的降级逐条原样落事件（审查第三步 S1 第 3 条：.missing 的收窄已在引擎一处完成，服务不再按键过滤）：night.unscored、夜间五键的 .missing、regressors.missing 与非 missing 都落")
    func engineDegradationsAreRecordedVerbatim() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(1), into: store)
        // 第二波起引擎只对打分夜的夜间五键发 `<key>.missing`、未打分或占位夜发一条 `night.unscored`；
        // 服务端原先那张按字符串过滤的名单删了，任何键都照写——包括引擎今天不再发出的白天键（假引擎硬发，证明没有过滤）。
        let keys = [
            "lnRMSSD.missing", "sleepRHR.missing", "respiratoryRate.missing", "skinTemp.missing", "spo2.missing",
            "night.unscored", "vo2Max.missing", "steps.missing",
            "regressors.missing", "baseline.insufficient", "lnRMSSD.nonFinite", "engine.reset.detectors",
        ]
        let engine = FakeEngineDriver { row, dayIndex in
            EngineFixtures.output(cycleID: row.cycleID, dayIndex: dayIndex, degradations: keys.map { Degradation(key: $0, reason: $0) })
        }
        _ = try await makeService(store: store, engine: engine).run(upTo: CycleID("1"), forceReplay: false)
        let recorded = try await degradedDetails(in: store).map(\.detail.key)
        #expect(recorded.sorted() == keys.sorted())
        #expect(recorded.contains("night.unscored"))
    }
}
