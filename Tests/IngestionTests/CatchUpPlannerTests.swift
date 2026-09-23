import Foundation
import Storage
import Testing
import VitalsCore
@testable import Ingestion

/// 用 `EngineFixtures` 的天序夹具：第 d 天的周期 "\(d+1)" 23:00 开启、次日 23:00 闭合。
@Suite("追赶计划")
struct CatchUpPlannerTests {

    /// 第 10 天清晨 07:30：这一页 = 进行中的第 9 天周期 "10" + 刚闭合的第 8 天周期 "9"。
    private let now = EngineFixtures.date(day: 10, hour: 7.5)
    private var page: [CycleRecord] {
        [EngineFixtures.cycle(day: 9, isOpen: true), EngineFixtures.cycle(day: 8)]
    }

    private func settlement(_ cycleID: String, provisional: Bool) -> DailySettlementSnapshot {
        DailySettlementSnapshot(
            cycleID: cycleID, sleepID: "s", sourceUpdatedAt: .distantPast, settledAt: now,
            microlives: 0, microlivesLower: 0, microlivesUpper: 0, baselineAgeLower: 0, baselineAgeUpper: 0,
            statusTier: 0, contextLabels: [], headline: "", advice: "", dataQuality: .partial, isProvisional: provisional
        )
    }

    // MARK: - 分页追赶

    @Test("库里最后一个已闭合周期是第 4 天、页里最早是第 8 天（中间缺 3 个）→ 从第 4 天周期的 start 起拉")
    func gapBetweenStoreAndPageStartsFetchAtLastClosed() {
        let stored = EngineFixtures.consecutiveDays(5).cycles + page   // 第 0–4 天 + 这一页
        let plan = CatchUpPlanner.plan(
            storedCycles: stored, storedRecoveries: [:], settlements: [], page: page, now: now, refetchesUsedToday: 0
        )
        #expect(plan.cycleFetchStart == EngineFixtures.cycle(day: 4).start)
    }

    @Test("库里紧挨着的上一周期（相差 24 h）→ 不分页追赶")
    func adjacentCyclesNeedNoFetch() {
        let stored = EngineFixtures.consecutiveDays(8).cycles + page   // 第 0–7 天 + 页里的 8、9
        let plan = CatchUpPlanner.plan(
            storedCycles: stored, storedRecoveries: [:], settlements: [], page: page, now: now, refetchesUsedToday: 0
        )
        #expect(plan.cycleFetchStart == nil)
    }

    @Test("库里只有这一页（首次运行）→ 不分页追赶，那是回填的事")
    func firstRunHasNothingToCatchUp() {
        let plan = CatchUpPlanner.plan(
            storedCycles: page, storedRecoveries: [:], settlements: [], page: page, now: now, refetchesUsedToday: 0
        )
        #expect(plan.cycleFetchStart == nil)
    }

    @Test("库里停在 end == nil 的陈旧开放周期不算已闭合：从它之前的闭合周期起拉，把它也拉齐")
    func staleOpenCycleIsNotTreatedAsClosed() {
        // 第 0–5 天闭合，第 6 天的周期昨天落库时还开放（那天没解锁手机之后再没更新），第 7 天完全缺失。
        var stored = EngineFixtures.consecutiveDays(6).cycles
        stored.append(EngineFixtures.cycle(day: 6, isOpen: true))
        stored += page
        let plan = CatchUpPlanner.plan(
            storedCycles: stored, storedRecoveries: [:], settlements: [], page: page, now: now, refetchesUsedToday: 0
        )
        #expect(plan.cycleFetchStart == EngineFixtures.cycle(day: 5).start)
    }

    @Test("缺口早于 90 天时起点钳到 now − 90 天（规格 11.3 回填深度）")
    func fetchStartIsClampedToNinetyDays() {
        let late = EngineFixtures.date(day: 200, hour: 7.5)
        let latePage = [EngineFixtures.cycle(day: 199, isOpen: true), EngineFixtures.cycle(day: 198)]
        let stored = EngineFixtures.consecutiveDays(3).cycles + latePage
        let plan = CatchUpPlanner.plan(
            storedCycles: stored, storedRecoveries: [:], settlements: [], page: latePage, now: late, refetchesUsedToday: 0
        )
        #expect(plan.cycleFetchStart == late.addingTimeInterval(-90 * 86_400))
    }

    @Test("离开 app 超过查询窗：窗内只有这一页、窗外有历史 → 从 now − 90 天起追赶；窗外也没有才是首次运行")
    func historyBeforeWindowStartsFetchAtFloor() {
        let late = EngineFixtures.date(day: 200, hour: 7.5)
        let floor = late.addingTimeInterval(-90 * 86_400)
        let latePage = [EngineFixtures.cycle(day: 199, isOpen: true), EngineFixtures.cycle(day: 198)]
        func plan(_ stored: [CycleRecord], history: Bool) -> CatchUpPlan {
            CatchUpPlanner.plan(
                storedCycles: stored, storedRecoveries: [:], settlements: [], page: latePage, now: late,
                refetchesUsedToday: 0, hasHistoryBeforeWindow: history
            )
        }

        // 编排器只给近 92 天的周期：窗内只有这一页，要数窗外。
        #expect(CatchUpPlanner.needsHistoryProbe(storedCycles: latePage, page: latePage))
        #expect(plan(latePage, history: true).cycleFetchStart == floor)
        #expect(plan(latePage, history: false).cycleFetchStart == nil)

        // 窗内只多一条陈旧的开放周期（不算已闭合）：同样从下限起拉，把它也拉齐。
        let withStaleOpen = latePage + [EngineFixtures.cycle(day: 150, isOpen: true)]
        #expect(CatchUpPlanner.needsHistoryProbe(storedCycles: withStaleOpen, page: latePage))
        #expect(plan(withStaleOpen, history: true).cycleFetchStart == floor)

        // 平常的一天：窗内有紧挨着的已闭合周期，不必数窗外，标志也不改变结论。
        let normal = Array(EngineFixtures.consecutiveDays(5, from: 193).cycles) + latePage
        #expect(!CatchUpPlanner.needsHistoryProbe(storedCycles: normal, page: latePage))
        #expect(plan(normal, history: true).cycleFetchStart == nil)
        // 窗内有较早的已闭合周期（缺口在窗内）：照旧从它起拉，不退到下限。
        let gapInWindow = Array(EngineFixtures.consecutiveDays(3, from: 150).cycles) + latePage
        #expect(plan(gapInWindow, history: true).cycleFetchStart == EngineFixtures.cycle(day: 152).start)
        // 空页没有可追的缺口。
        #expect(!CatchUpPlanner.needsHistoryProbe(storedCycles: [], page: []))
    }

    // MARK: - 补拉 recovery

    @Test("临时结算过的周期（recovery 仍 PENDING）与 recovery 缺失的周期都补拉，按 start 升序；目标周期不在内")
    func provisionalAndMissingRecoveriesAreRefetched() {
        let stored = EngineFixtures.consecutiveDays(8).cycles + page
        var recoveries = EngineFixtures.consecutiveDays(8).recoveries
        recoveries[CycleID("7")] = EngineFixtures.recovery(day: 6, scoreState: .pendingScore)   // 第 6 天 PENDING
        recoveries[CycleID("5")] = nil                                                          // 第 4 天缺失
        let plan = CatchUpPlanner.plan(
            storedCycles: stored, storedRecoveries: recoveries,
            settlements: [settlement("7", provisional: true)], page: page, now: now, refetchesUsedToday: 0
        )
        // 页里的第 8 天周期 "9" 的 recovery 库里也没有（主路径只拉目标的）→ 也在内；目标 "10" 不在。
        #expect(plan.recoveryCycleIDs == [CycleID("5"), CycleID("7"), CycleID("9")])
    }

    @Test("PENDING 但结算已是正式结算的周期不补拉；UNSCORABLE 是终态不补拉")
    func settledOrUnscorableAreSkipped() {
        let stored = EngineFixtures.consecutiveDays(9).cycles + page
        var recoveries = EngineFixtures.consecutiveDays(9).recoveries
        recoveries[CycleID("7")] = EngineFixtures.recovery(day: 6, scoreState: .pendingScore)
        recoveries[CycleID("6")] = EngineFixtures.recovery(day: 5, scoreState: .unscorable)
        let plan = CatchUpPlanner.plan(
            storedCycles: stored, storedRecoveries: recoveries,
            settlements: [settlement("7", provisional: false)], page: page, now: now, refetchesUsedToday: 0
        )
        #expect(plan.recoveryCycleIDs.isEmpty)
    }

    @Test("只看最近 14 天：更早的缺失 recovery 不补拉")
    func lookbackIsFourteenDays() {
        let late = EngineFixtures.date(day: 40, hour: 7.5)
        let latePage = [EngineFixtures.cycle(day: 39, isOpen: true), EngineFixtures.cycle(day: 38)]
        let stored = EngineFixtures.consecutiveDays(38).cycles + latePage
        // 第 20 天（20 天前）缺失；第 30 天（10 天前）缺失。
        var recoveries = EngineFixtures.consecutiveDays(38).recoveries
        recoveries[CycleID("21")] = nil
        recoveries[CycleID("31")] = nil
        let plan = CatchUpPlanner.plan(
            storedCycles: stored, storedRecoveries: recoveries, settlements: [], page: latePage, now: late, refetchesUsedToday: 0
        )
        #expect(plan.recoveryCycleIDs == [CycleID("31"), CycleID("39")])
    }

    @Test("每日补拉 ≤6 次：已用 4 次只剩 2 个名额，按 start 升序取前两个；用满则空")
    func dailyBudgetCapsRefetches() {
        let stored = EngineFixtures.consecutiveDays(8).cycles + page
        let plan = CatchUpPlanner.plan(
            storedCycles: stored, storedRecoveries: [:], settlements: [], page: page, now: now, refetchesUsedToday: 4
        )
        #expect(plan.recoveryCycleIDs.count == 2)
        #expect(plan.recoveryCycleIDs.first == stored.filter { $0.start >= now.addingTimeInterval(-14 * 86_400) }.first?.cycleID)
        let exhausted = CatchUpPlanner.plan(
            storedCycles: stored, storedRecoveries: [:], settlements: [], page: page, now: now,
            refetchesUsedToday: CatchUpPlanner.maxRecoveryRefetchesPerDay
        )
        #expect(exhausted.recoveryCycleIDs.isEmpty)
        #expect(CatchUpPlanner.maxRecoveryRefetchesPerDay == 6)
        #expect(CatchUpPlanner.unscoredLookbackDays == 14)
    }
}
