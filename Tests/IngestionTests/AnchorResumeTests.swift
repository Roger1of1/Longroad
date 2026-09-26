import Foundation
import ModelEngine
import Synchronization
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 锚定相位规则下的真实引擎（小校准预算）外面套一层记录：每次运行收到的整段行。全部方法转发给 `EngineRunnerDriver(menstrual:)`，
/// 续跑、检查点、备忘走的都是生产代码路径（阶段 7 Task 12）。
final class RecordingCycleEngine: EngineDriving, Sendable {
    let inner: EngineRunnerDriver
    private let rows = Mutex<[FeatureRow]>([])

    init(calibrationSimulations: Int, menstrual: MenstrualTuning) {
        inner = EngineRunnerDriver(calibrationSimulations: calibrationSimulations, menstrual: menstrual)
    }

    var calibrationSimulations: Int { inner.calibrationSimulations }
    var menstrual: MenstrualTuning { inner.menstrual }
    var lastRows: [FeatureRow] { rows.withLock { $0 } }

    func replay(
        rows: [FeatureRow], profile: UserProfile, seed: UInt64, anchor: MenstrualAnchor?
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        self.rows.withLock { $0 = rows }
        return inner.replay(rows: rows, profile: profile, seed: seed, anchor: anchor)
    }

    func advance(_ snapshot: inout EngineSnapshot, rows: [FeatureRow], at t: Int) -> DailyEngineOutput {
        self.rows.withLock { $0 = rows }
        return inner.advance(&snapshot, rows: rows, at: t)
    }

    func replay(
        rows: [FeatureRow], profile: UserProfile, seed: UInt64, anchor: MenstrualAnchor?, cycle: CycleModel?,
        memo: inout CalibrationMemo, capturingAt indices: Set<Int>
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput], checkpoints: [Int: EngineSnapshot]) {
        self.rows.withLock { $0 = rows }
        return inner.replay(rows: rows, profile: profile, seed: seed, anchor: anchor, cycle: cycle, memo: &memo, capturingAt: indices)
    }

    func advance(
        _ snapshot: inout EngineSnapshot, rows: [FeatureRow], at t: Int, memo: inout CalibrationMemo
    ) -> DailyEngineOutput {
        self.rows.withLock { $0 = rows }
        return inner.advance(&snapshot, rows: rows, at: t, memo: &memo)
    }
}

/// 可换的周期模型来源。
final class CycleBox: Sendable {
    private let value: Mutex<CycleModel?>
    init(_ model: CycleModel?) { value = Mutex(model) }
    func read() -> CycleModel? { value.withLock { $0 } }
    func set(_ model: CycleModel?) { value.withLock { $0 = model } }
}

/// 阶段 7 Task 12（裁定 R-P7-21，缺陷 10）：月经周期模型变化时从最早受影响夜之前的检查点续跑，结果 = 对同一库内容的全量重放。
/// 历史：约 130 天的 `SyntheticHistory`，女性档案（周期 28），经期起点每 28 天一次；先落前 110 天首跑，再逐日按生产的触发（上一周期闭合 →
/// `forceReplay` + `earliestChange`）推进，检查点因此每天都在。每一步之后服务存下的快照与 `EngineRunner.replay(同一份行, 最终模型)` 逐字节相同
///（含 T16 的持续带位置 `swc.sustained`：续跑从检查点换回整份状态）。
@Suite("锚点变化从检查点续跑 = 全量重放（阶段 7 Task 12）", .serialized)
struct AnchorResumeTests {

    private static let budget = 200
    private let seed: UInt64 = 20_260_925
    private let profile = UserProfile(sex: .female, ageYears: 31, isRegularlyTrained: false, menstrualCycleLengthDays: 28)
    private static let tuning = MenstrualTuning(phaseRule: .anchoredCycle, handling: .offsetNoR0)
    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    /// 第 d 天那一夜的当地日零点（`SyntheticHistory` 的时区偏移在第 45–51 天之外为 0）。
    private static func night(_ day: Int) -> Date {
        Date(timeIntervalSince1970: SyntheticHistory.epoch + Double(day) * 86_400)
    }

    private func model(starts: [Int], status: ReproductiveStatusCoverage = .unavailable) -> CycleModel {
        CycleModel(periodStarts: starts.map(Self.night), fallbackCycleLengthDays: 28, reproductiveStatus: status)
    }

    private struct World {
        let store: VitalsStore
        let engine: RecordingCycleEngine
        let clock: SteppingClock
        let service: EngineService
        let cycles: CycleBox
        let days: [SyntheticDay]
        var stamp: TimeInterval = 1_000
    }

    /// 落前 `historyCount` 天并首跑。
    private func makeWorld(initial: CycleModel, historyCount: Int = 110, totalDays: Int = 130) async throws -> World {
        let days = SyntheticHistory.days(totalDays, seed: seed)
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let engine = RecordingCycleEngine(calibrationSimulations: Self.budget, menstrual: Self.tuning)
        let clock = SteppingClock(Date(timeIntervalSince1970: 1_900_000_000))
        let cycles = CycleBox(initial)
        let service = EngineService(
            store: store, profile: profile, seed: seed, now: { clock.now }, engine: engine,
            cycleProvider: { cycles.read() }
        )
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
        _ = try await service.run(upTo: days[historyCount - 1].cycleID, forceReplay: false)
        return World(store: store, engine: engine, clock: clock, service: service, cycles: cycles, days: days)
    }

    /// 一个清晨：昨天的目标闭合、Apple 日聚合落库、今天的周期落库，按生产的口径 `forceReplay` + `earliestChange` 运行。返回这一步的摘要。
    @discardableResult
    private func morning(_ world: inout World, index: Int) async throws -> EngineReplayEvent? {
        world.clock.advance(by: 86_400)
        let today = world.days[index]
        let yesterday = world.days[index - 1]
        world.stamp += 1
        _ = try await world.store.ingest(
            cycle: yesterday.closedCycle(end: today.onset, updatedAt: world.stamp), fetchedAt: world.clock.now
        )
        _ = try await world.store.ingest(
            appleDaily: yesterday.appleDaily(end: today.onset, fetchedAt: world.clock.now), fetchedAt: world.clock.now
        )
        _ = try await world.store.ingest(cycle: today.openCycle(), fetchedAt: world.clock.now)
        _ = try await world.store.ingest(sleep: today.sleep(), fetchedAt: world.clock.now)
        _ = try await world.store.ingest(recovery: today.recovery(), fetchedAt: world.clock.now)
        _ = try await world.service.run(upTo: today.cycleID, forceReplay: true, earliestChange: yesterday.onset)
        return try await summary(world)
    }

    private func summary(_ world: World) async throws -> EngineReplayEvent? {
        try await world.store.events(kind: EngineService.replayEventKind)
            .filter { $0.recordedAt == world.clock.now }
            .map { try JSONDecoder().decode(EngineReplayEvent.self, from: $0.detail) }
            .last
    }

    /// 服务存下的快照 ≡ 对同一份行、当前模型的全量重放（逐字节）。
    private func expectMatchesFullReplay(_ world: World) async throws {
        let rows = world.engine.lastRows
        let reference = EngineRunner.replay(
            rows: rows, profile: profile, seed: seed, calibrationSimulations: Self.budget, cycle: world.cycles.read(),
            menstrual: Self.tuning
        )
        let saved = try #require(try await world.store.loadEngineSnapshot())
        #expect(saved.data == (try Self.encoder.encode(reference.snapshot)), "快照与全量重放逐字节不同")
        // 逐字节相同已含全部状态；持续带位置（阶段 7 Task 16，坡度档滞回）单独再钉一次：续跑换回的检查点必须带着它，不能从初值重来。
        let decoded = try JSONDecoder().decode(EngineSnapshot.self, from: saved.data)
        #expect(decoded.swc.sustained == reference.snapshot.swc.sustained)
    }

    /// 这份行里夜锚点是第 `day` 天的那一行。
    private func row(ofDay day: Int, in world: World) -> Int? {
        world.engine.lastRows.firstIndex { CycleModel.nightDate(of: $0) == Self.night(day) }
    }

    // MARK: - 续跑 = 全量

    @Test("晚 3 天登记一次开始 → 从受影响夜之前的检查点续跑，结果 = 全量重放（缺陷 10）；理由 menstrualAnchorChanged、为续跑的天重写 engineRun")
    func lateLoggedStartResumesFromCheckpoint() async throws {
        var world = try await makeWorld(initial: model(starts: [3, 31, 59, 87]))
        try await expectMatchesFullReplay(world)
        // 第 110…117 天照常；第 115 天的开始第 118 天清晨才登记（晚 3 天）。
        for index in 110...117 {
            try await morning(&world, index: index)
            try await expectMatchesFullReplay(world)
        }
        world.cycles.set(model(starts: [3, 31, 59, 87, 115]))
        let target = try #require(world.days.firstIndex { $0.day == 118 })
        let event = try #require(try await morning(&world, index: target))
        #expect(event.reason == .menstrualAnchorChanged)
        let affected = try #require(row(ofDay: 115, in: world))
        let resumed = try #require(event.resumedFromCheckpoint)
        #expect(resumed <= affected - 1)
        try await expectMatchesFullReplay(world)
        // 续跑算过的每一天都重写了 engineRun（旧天的 LUTEAL 变了）：受影响的第 115 夜在这一步的事件里，且不再打 LUTEAL。
        let runs = try await world.store.events(kind: EngineService.engineRunEventKind)
            .filter { $0.recordedAt == world.clock.now }
            .map { try JSONDecoder().decode(DailyEngineOutput.self, from: $0.detail) }
        let night115 = try #require(runs.first { $0.dayIndex == affected })
        #expect(!night115.labels.contains(.luteal))
        // 之后照常：模型不再变，下一天是普通的续跑（理由 forced）。
        try await morning(&world, index: target + 1)
        #expect(try await summary(world)?.reason == .forced)
        try await expectMatchesFullReplay(world)
    }

    @Test("晚登记的开始落在旧模型的卵泡期（LUTEAL 不变、只有相位角变，行摘要挡不住）→ 续跑 = 全量：只有最早受影响夜算对才对（变异验证 2 的对象）")
    func lateStartInFollicularPhaseResumes() async throws {
        // 读到了区间（空）：已登记周期不足 3 个时用模型的周期长 35 → 卵泡期是第 0–21 夜。第 101 天（第 80 天后第 21 夜，旧模型的卵泡期最后一夜）
        // 开始的一次晚 3 天登记：第 101 夜旧模型是 follicular(21)、新模型是 follicular(0)，都不打 LUTEAL，但回归 Fourier 的相位角不同。
        func cycle(_ starts: [Int]) -> CycleModel {
            CycleModel(periodStarts: starts.map(Self.night), fallbackCycleLengthDays: 35, reproductiveStatus: .available([]))
        }
        var world = try await makeWorld(initial: cycle([80]), historyCount: 98)
        for index in 98...103 {
            try await morning(&world, index: index)
        }
        world.cycles.set(cycle([80, 101]))
        let target = try #require(world.days.firstIndex { $0.day == 104 })
        let event = try #require(try await morning(&world, index: target))
        #expect(event.reason == .menstrualAnchorChanged)
        let affected = try #require(row(ofDay: 101, in: world))
        #expect(try #require(event.resumedFromCheckpoint) <= affected - 1)
        try await expectMatchesFullReplay(world)
    }

    @Test("生殖健康区间新增（读到了区间：第 113 天起激素避孕）→ 从第 113 夜之前的检查点续跑，结果 = 全量重放；门控之后不再打 LUTEAL")
    func gateIntervalAddedResumes() async throws {
        let starts = [3, 31, 59, 87]
        var world = try await makeWorld(initial: model(starts: starts, status: .available([])))
        for index in 110...115 {
            try await morning(&world, index: index)
        }
        let interval = ReproductiveStatusInterval(kind: .contraceptionOral, start: Self.night(113), end: nil)
        world.cycles.set(model(starts: starts, status: .available([interval])))
        let target = try #require(world.days.firstIndex { $0.day == 116 })
        let event = try #require(try await morning(&world, index: target))
        #expect(event.reason == .menstrualAnchorChanged)
        let affected = try #require(row(ofDay: 113, in: world))
        #expect(try #require(event.resumedFromCheckpoint) <= affected - 1)
        try await expectMatchesFullReplay(world)
        let saved = try #require(try await world.store.loadEngineSnapshot())
        let snapshot = try JSONDecoder().decode(EngineSnapshot.self, from: saved.data)
        #expect(snapshot.cycleModel?.gates == [interval])
    }

    @Test("锚点不变 → 不重放（非强制的一天只增量推进、不落 engineReplay）")
    func unchangedAnchorDoesNotReplay() async throws {
        let world = try await makeWorld(initial: model(starts: [3, 31, 59, 87]))
        world.clock.advance(by: 86_400)
        let today = world.days[110]
        _ = try await world.store.ingest(cycle: today.openCycle(), fetchedAt: world.clock.now)
        _ = try await world.store.ingest(sleep: today.sleep(), fetchedAt: world.clock.now)
        _ = try await world.store.ingest(recovery: today.recovery(), fetchedAt: world.clock.now)
        _ = try await world.service.run(upTo: today.cycleID, forceReplay: false)
        #expect(try await summary(world) == nil)
        try await expectMatchesFullReplay(world)
    }

    @Test("当天登记、按时开始的一次（只影响还没处理的目标这一夜）→ 不重放，新模型写进快照再增量推进，结果 = 全量重放")
    func sameDayLogOnlyAffectsTarget() async throws {
        let world = try await makeWorld(initial: model(starts: [3, 31, 59, 87]))
        // 第 110 天的开始当天登记：它只影响第 110 夜及以后，而第 110 夜正是这次的目标。
        world.cycles.set(model(starts: [3, 31, 59, 87, 110]))
        world.clock.advance(by: 86_400)
        let today = world.days[110]
        _ = try await world.store.ingest(cycle: today.openCycle(), fetchedAt: world.clock.now)
        _ = try await world.store.ingest(sleep: today.sleep(), fetchedAt: world.clock.now)
        _ = try await world.store.ingest(recovery: today.recovery(), fetchedAt: world.clock.now)
        _ = try await world.service.run(upTo: today.cycleID, forceReplay: false)
        #expect(try await summary(world) == nil)
        try await expectMatchesFullReplay(world)
    }

    @Test("补登的是很久以前的一次（早于所有检查点）→ 全量重放（理由 menstrualAnchorChanged、没有续跑的检查点），结果 = 全量重放")
    func noEarlierCheckpointFallsBackToReplay() async throws {
        var world = try await makeWorld(initial: model(starts: [3, 31, 59, 87]))
        try await morning(&world, index: 110)
        world.cycles.set(model(starts: [3, 31, 45, 59, 87]))
        let event = try #require(try await morning(&world, index: 111))
        #expect(event.reason == .menstrualAnchorChanged)
        #expect(event.resumedFromCheckpoint == nil)
        try await expectMatchesFullReplay(world)
    }

    // MARK: - 最早受影响夜

    @Test("earliestAffectedDay：新增一个起点 → 它那一夜所在的行；模型相同或只差在已处理的夜之后 → nil；档案周期长不同 → 第 0 行；nil 与空模型等价")
    func earliestAffectedDayRules() {
        let rows = (0..<40).map { day in
            FeatureRow.missing(cycleID: CycleID("\(day)"), cycleStart: Self.night(day).addingTimeInterval(23 * 3600), timezoneOffset: 0)
        }
        let base = model(starts: [3, 31])
        #expect(EngineService.earliestAffectedDay(old: base, new: base, rows: rows, through: 39) == nil)
        #expect(EngineService.earliestAffectedDay(old: base, new: model(starts: [3, 20, 31]), rows: rows, through: 39) == 20)
        #expect(EngineService.earliestAffectedDay(old: base, new: model(starts: [3, 20, 31]), rows: rows, through: 19) == nil)
        let longer = CycleModel(periodStarts: [3, 31].map(Self.night), fallbackCycleLengthDays: 30)
        #expect(EngineService.earliestAffectedDay(old: base, new: longer, rows: rows, through: 39) == 0)
        let empty = CycleModel(periodStarts: [], fallbackCycleLengthDays: 28)
        #expect(EngineService.earliestAffectedDay(old: nil, new: empty, rows: rows, through: 39) == nil)
        #expect(EngineService.earliestAffectedDay(old: nil, new: base, rows: rows, through: 39) == 3)
    }
}
