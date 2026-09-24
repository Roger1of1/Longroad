import AgeEngine
import Foundation
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import Ingestion

/// 固定答复的回填闸（只测编排器怎么用它）。
private struct FixedBackfillGate: BackfillGating {
    let blocks: Bool
    func blocksCatchUp() async -> Bool { blocks }
}

/// 内存里的日预算存储（跨编排器实例保留计数）。
private final class BudgetMemory: WhoopRequestBudgetStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var stored: WhoopRequestBudget?

    func load() -> WhoopRequestBudget? {
        lock.lock(); defer { lock.unlock() }
        return stored
    }

    func save(_ budget: WhoopRequestBudget) {
        lock.lock(); defer { lock.unlock() }
        stored = budget
    }
}

/// 回填与日常结算、追赶补拉的关系（规格 11.3；本次任务第 5 条）：
/// - 回填进行中不做追赶与补拉（同一段历史回填会拉，避免重复拉）；回填完成（或不需要）后日常路径照旧。
/// - 回填有自己的一次性额度，不挤占日常 12 次。
/// - 回填完成后按 `.backfill` 重结算当天：已结算且来源未变也重写（用上回填后的历史），引擎不再全量重放。
@Suite("结算：与首次启动回填的关系", .serialized)
struct SettlementBackfillTests {

    private let calendar = Calendar.deterministic(offset: 0)

    private func morning(day: Int) -> Date { EngineFixtures.date(day: day + 1, hour: 7.5) }

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    /// 第 `day` 天清晨的 WHOOP 假源（页 = 第 day 天进行中 + 第 day−1 天闭合），两条主睡眠、两条 recovery。
    private func whoop(day: Int) async -> FakeWhoopSource {
        let source = FakeWhoopSource(cycles: [EngineFixtures.cycle(day: day, isOpen: true), EngineFixtures.cycle(day: day - 1)])
        await source.setSleeps([EngineFixtures.sleep(day: day - 1), EngineFixtures.sleep(day: day)])
        await source.setRecovery(EngineFixtures.recovery(day: day - 1), for: CycleID("\(day)"))
        await source.setRecovery(EngineFixtures.recovery(day: day), for: CycleID("\(day + 1)"))
        return source
    }

    /// 库里第 0–4 天（旧版本装机后跑了几天），第 5–8 天 WHOOP 那边有、本地没拉过，第 5–8 天的 recovery 缺——平常这一次会追赶并补拉。
    private func gapScenario() async throws -> (VitalsStore, FakeWhoopSource) {
        let store = try makeStore()
        let fetchedAt = EngineFixtures.date(day: 400)
        for day in 0..<5 {
            _ = try await store.ingest(cycle: EngineFixtures.cycle(day: day), fetchedAt: fetchedAt)
            _ = try await store.ingest(sleep: EngineFixtures.sleep(day: day), fetchedAt: fetchedAt)
            _ = try await store.ingest(recovery: EngineFixtures.recovery(day: day), fetchedAt: fetchedAt)
        }
        let whoop = await whoop(day: 9)
        await whoop.setHistoryCycles((5..<8).map { EngineFixtures.cycle(day: $0) })
        await whoop.setSleeps((5..<10).map { EngineFixtures.sleep(day: $0) })
        for day in 5..<9 { await whoop.setRecovery(EngineFixtures.recovery(day: day), for: CycleID("\(day + 1)")) }
        return (store, whoop)
    }

    private func coordinator(
        whoop: FakeWhoopSource, store: VitalsStore, engine: FakeEngine = FakeEngine(),
        backfill: (any BackfillGating)?, budgetStore: (any WhoopRequestBudgetStoring)? = nil,
        now: @escaping @Sendable () -> Date
    ) -> SettlementCoordinator {
        SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(), engine: engine, age: nil,
            budgetStore: budgetStore, backfill: backfill, now: now, calendar: calendar
        )
    }

    // MARK: - 追赶闸

    @Test("回填进行中：不分页追赶、不补拉 recovery、不落 catchUp 事件；主路径照常结算")
    func catchUpIsBlockedWhileBackfillRuns() async throws {
        let (store, whoop) = try await gapScenario()
        let now = morning(day: 9)
        let coordinator = coordinator(whoop: whoop, store: store, backfill: FixedBackfillGate(blocks: true), now: { now })

        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("10")))
        #expect(await whoop.cyclesCalls.isEmpty)
        #expect(await whoop.recoveryCalls == [CycleID("10")], "只拉目标自己的 recovery")
        #expect(try await store.events(kind: SettlementCoordinator.catchUpEventKind).isEmpty)
    }

    @Test("回填闸放行（已完成 / 不需要）或没接回填：追赶照旧")
    func catchUpRunsWhenGateOpen() async throws {
        for gate in [FixedBackfillGate(blocks: false), nil] as [FixedBackfillGate?] {
            let (store, whoop) = try await gapScenario()
            let now = morning(day: 9)
            let coordinator = coordinator(whoop: whoop, store: store, backfill: gate, now: { now })
            #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("10")))
            #expect(await whoop.cyclesCalls.count == 1)
            #expect(await whoop.recoveryCalls == ["10", "6", "7", "8", "9"].map(CycleID.init))
        }
    }

    @Test("真实回填服务当闸：库里只有最近几天 → 挡住追赶；回填跑完之后同一个缺口场景追赶照旧")
    func realBackfillGatesThenReleases() async throws {
        let (store, whoop) = try await gapScenario()
        let now = morning(day: 9)
        // 回填源里只有库里已有的第 0–4 天：跑完之后第 5–8 天仍是缺口，留给追赶。
        let backfill = BackfillService(
            whoop: FakeBackfillWhoop(.days(0..<5, napEvery: nil)), store: store, health: FakeBackfillHealth(), now: { now }
        )
        let blocked = coordinator(whoop: whoop, store: store, backfill: backfill, now: { now })
        #expect(await blocked.settle(trigger: .foreground) == .settled(CycleID("10")))
        #expect(await whoop.cyclesCalls.isEmpty)

        guard case .completed = await backfill.run(engine: FakeEngine()) else {
            Issue.record("回填应跑完")
            return
        }
        let later = morning(day: 9).addingTimeInterval(60)
        let released = coordinator(whoop: whoop, store: store, backfill: backfill, now: { later })
        _ = await released.settle(trigger: .foreground)
        #expect(await whoop.cyclesCalls.count == 1, "回填完成后日常追赶照旧")
    }

    @Test("换机导入过（库里有覆盖回填窗的历史）：回填不需要，追赶照旧")
    func importedHistoryDoesNotBlockCatchUp() async throws {
        let (store, _) = try await gapScenario()
        let now = EngineFixtures.date(day: 90, hour: 7.5)
        let backfill = BackfillService(
            whoop: FakeBackfillWhoop(BackfillDataset()), store: store, health: FakeBackfillHealth(), now: { now }
        )
        #expect(await backfill.blocksCatchUp() == false, "第 0 天的周期早于 now − 83 天")
    }

    @Test("回填有自己的一次性额度：跑完 14 次请求之后，当地日的日常计数只记结算自己的 4 次（主路径 3 + 锻炼 1）")
    func backfillDoesNotSpendDailyBudget() async throws {
        let store = try makeStore()
        let now = morning(day: 99)
        let budget = BudgetMemory()
        let backfill = BackfillService(
            whoop: FakeBackfillWhoop(.days(0..<100)), store: store, health: FakeBackfillHealth(), now: { now }
        )
        let coordinator = coordinator(whoop: await whoop(day: 99), store: store, backfill: backfill, budgetStore: budget, now: { now })
        _ = await coordinator.settle(trigger: .foreground)
        guard case .completed(let event) = await backfill.run(engine: FakeEngine()) else {
            Issue.record("回填应跑完")
            return
        }
        #expect(event.requestsUsed == 14)
        #expect(budget.load()?.requests == 4)
        #expect(await coordinator.requestBudget(at: now).remainingRequests == WhoopRequestBudget.dailyLimit - 4)
    }

    // MARK: - 回填后的重结算

    @Test("`.backfill` 触发：已结算且来源未变也重写当天结算，结算事件记 backfill → rebuilt；引擎推进而不全量重放")
    func backfillTriggerRewritesSettlement() async throws {
        let store = try makeStore()
        let whoop = await whoop(day: 9)
        let engine = FakeEngine()
        let clock = SteppingClock(morning(day: 9))
        let coordinator = coordinator(whoop: whoop, store: store, engine: engine, backfill: nil, now: { clock.now })
        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("10")))
        clock.advance(by: 60)
        #expect(await coordinator.settle(trigger: .foreground) == .alreadySettled(CycleID("10")))
        let before = try #require(try await store.settlement(forCycle: CycleID("10")))

        clock.advance(by: 60)
        #expect(await coordinator.settle(trigger: .backfill) == .corrected(CycleID("10")))
        let after = try #require(try await store.settlement(forCycle: CycleID("10")))
        #expect(after.settledAt == clock.now)
        #expect(after.settledAt > before.settledAt)
        let events = try await store.events(kind: SettlementCoordinator.settlementEventKind)
        let last = try JSONDecoder().decode(SettlementEvent.self, from: try #require(events.last).detail)
        #expect(last == SettlementEvent(trigger: "backfill", outcome: "rebuilt"))
        // 引擎：不是全量重放——forceReplay 为 false，且带着目标周期的开始时刻（目标已处理时从检查点续跑）。
        #expect(await engine.calls.last == FakeEngine.Call(cycleID: CycleID("10"), forceReplay: false))
        #expect(await engine.earliestChanges.last == .some(EngineFixtures.cycle(day: 9).start))
    }

    @Test("`.backfill` 不并进在飞的普通结算：等它结束再跑自己的一次（否则当天结算不会被重写）")
    func backfillTriggerDoesNotMergeIntoInFlightSettle() async throws {
        let store = try makeStore()
        let whoop = await whoop(day: 9)
        await whoop.setRecentCyclesDelay(.milliseconds(80))
        let coordinator = coordinator(whoop: whoop, store: store, backfill: nil, now: { EngineFixtures.date(day: 10, hour: 7.5) })

        async let ordinary = coordinator.settle(trigger: .foreground)
        try await Task.sleep(for: .milliseconds(20))
        async let rebuild = coordinator.settle(trigger: .backfill)
        let results = await (ordinary, rebuild)
        #expect(results.0 == .settled(CycleID("10")))
        #expect(results.1 == .corrected(CycleID("10")))
        #expect(await whoop.recentCyclesCallCount == 2)
    }

    @Test("普通触发仍然并进在飞的 `.backfill` 重结算（合并语义只对 `.backfill` 自己放开）")
    func ordinaryTriggerStillMergesIntoBackfill() async throws {
        let store = try makeStore()
        let whoop = await whoop(day: 9)
        let coordinator = coordinator(whoop: whoop, store: store, backfill: nil, now: { EngineFixtures.date(day: 10, hour: 7.5) })
        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("10")))
        await whoop.setRecentCyclesDelay(.milliseconds(80))

        async let rebuild = coordinator.settle(trigger: .backfill)
        try await Task.sleep(for: .milliseconds(20))
        async let ordinary = coordinator.settle(trigger: .healthKitSleepObserver)
        let results = await (rebuild, ordinary)
        #expect(results.0 == .corrected(CycleID("10")))
        #expect(results.1 == results.0)
        #expect(await whoop.recentCyclesCallCount == 2)
    }

    // MARK: - 端到端：真实引擎与年龄服务

    @Test("端到端：薄历史结算 → 回填 → `.backfill` 重结算；回填之后引擎只全量重放一次，本周周更用上回填的打分夜（账本整表重建）")
    func endToEndReplaysOnceAndRebuildsWeekly() async throws {
        let store = try makeStore()
        let clock = SteppingClock(morning(day: 99))
        let dataset = BackfillDataset.days(0..<100, napEvery: nil)
        let health = FakeHealthSummary(heartSampleCount: 150)
        let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        let engine = EngineService(store: store, profile: profile, seed: 7, now: { clock.now })
        let age = AgeService(
            store: store, profile: profile, settings: ProfileSettings(),
            lifeTable: try LifeTable.bundled(region: "US"), health: health, calendar: calendar
        )
        let backfill = BackfillService(whoop: FakeBackfillWhoop(dataset), store: store, health: FakeBackfillHealth(), now: { clock.now })
        let coordinator = SettlementCoordinator(
            whoop: await whoop(day: 99), store: store, health: health, engine: engine, age: age,
            backfill: backfill, now: { clock.now }, calendar: calendar
        )

        // 首次连接：只有这一页的两天。
        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("100")))
        let thinWeekly = try await weeklyEvents(store)
        #expect(thinWeekly.count == 1)

        clock.advance(by: 1)
        let backfillAt = clock.now
        guard case .completed(let event) = await backfill.run(engine: engine) else {
            Issue.record("回填应跑完")
            return
        }
        #expect(event.replayedUpTo == "99")

        clock.advance(by: 1)
        #expect(await coordinator.settle(trigger: .backfill) == .corrected(CycleID("100")))

        // 回填之后的引擎运行：只有回填那一次全量重放（从第 0 行、不从检查点续跑）；重结算是推进，不落 engineReplay。
        let replays = try await store.events(kind: EngineService.replayEventKind, from: backfillAt, to: .distantFuture)
            .map { try JSONDecoder().decode(EngineReplayEvent.self, from: $0.detail) }
        #expect(replays.count == 1)
        #expect(replays.first?.reason == .forced)
        #expect(replays.first?.from == 0)
        #expect(replays.first?.resumedFromCheckpoint == nil)
        #expect(replays.first?.rows == 89, "第 10–98 天：重放到最后一个已闭合周期，进行中的第 99 天留给结算")

        // 本周周更重算：打分夜从薄历史的一夜（只有目标自己的 recovery——上一周期的 recovery 平常由补拉带回，回填进行中不补拉）
        // 变成回填后的 90 夜（账本从空整表重建）。
        let weekly = try await weeklyEvents(store)
        #expect(weekly.count == 2)
        #expect(weekly.first?.gate.scoredNights == 1)
        #expect(weekly.last?.gate.scoredNights == 90)
        #expect(weekly.last?.weekIndex == weekly.first?.weekIndex)
    }

    private func weeklyEvents(_ store: VitalsStore) async throws -> [AgeWeeklyEvent] {
        try await store.events(kind: AgeService.weeklyEventKind)
            .sorted { $0.recordedAt < $1.recordedAt }
            .map { try JSONDecoder().decode(AgeWeeklyEvent.self, from: $0.detail) }
    }
}
