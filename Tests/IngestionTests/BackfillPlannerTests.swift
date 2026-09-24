import Foundation
import Testing
import VitalsCore
@testable import Ingestion

/// 回填的纯函数部分：窗口、「已有历史」的门槛、页数上限与一次性额度、日聚合的目标挑选、进度的天数换算。
@Suite("首次启动回填：计划（规格 11.3）")
struct BackfillPlannerTests {

    private static let now = EngineFixtures.date(day: 100, hour: 7.5)

    @Test("回填窗 = [now − 90 天, now)；追赶的回看深度与它同一个数（规格 11.3「追赶不超过回填深度」）")
    func windowIsNinetyDays() {
        let window = BackfillPlanner.window(endingAt: Self.now)
        #expect(window.upperBound == Self.now)
        #expect(window.lowerBound == Self.now.addingTimeInterval(-90 * 86_400))
        #expect(BackfillPlanner.windowDays == 90)
        #expect(CatchUpPlanner.maxCatchUpDays == BackfillPlanner.windowDays)
    }

    @Test("已有历史的门槛：库里有开始早于 now − 83 天的周期（回填窗 90 天减 7 天容差）才算已覆盖")
    func coverageThresholdLeavesSevenDayTolerance() {
        #expect(BackfillPlanner.coverageThreshold(now: Self.now) == Self.now.addingTimeInterval(-83 * 86_400))
        #expect(BackfillPlanner.coverageToleranceDays == 7)
    }

    @Test("拉取顺序：睡眠 → recovery → 周期 → 锻炼（进引擎的三类里周期最后落库；锻炼不进引擎排最后）；页数上限 8 / 4 / 4 / 4，合计 20 = 规格 11.3 的至多 20 次")
    func resourceOrderAndPageCaps() {
        #expect(BackfillResource.allCases == [.sleeps, .recoveries, .cycles, .workouts])
        #expect(BackfillResource.sleeps.pageCap == 8)
        #expect(BackfillResource.recoveries.pageCap == 4)
        #expect(BackfillResource.cycles.pageCap == 4)
        #expect(BackfillResource.workouts.pageCap == 4)
        #expect(BackfillPlanner.requestAllotment == 20)
        #expect(BackfillResource.workouts.displayName == "锻炼")
    }

    @Test("页数上限装得下 90 天：周期与 recovery 每天约一条（91 条 ≤ 4 × 25），睡眠留出每天一条多的小睡余量")
    func pageCapsCoverTheWindow() {
        let pageSize = BackfillPlanner.pageSize
        #expect(pageSize == 25)
        #expect(BackfillResource.cycles.pageCap * pageSize >= BackfillPlanner.windowDays + 1)
        #expect(BackfillResource.recoveries.pageCap * pageSize >= BackfillPlanner.windowDays + 1)
        #expect(BackfillResource.sleeps.pageCap * pageSize >= 2 * BackfillPlanner.windowDays)
    }

    @Test("日聚合目标：已闭合、配得到主睡眠、白天窗合法、库里还没有日聚合的周期，按开始时刻升序；配不到主睡眠的计入「不可用」")
    func dailyTargetsSkipOpenExistingAndUnpairable() {
        let set = EngineFixtures.consecutiveDays(6, from: 10)
        var cycles = set.cycles
        cycles[5] = EngineFixtures.cycle(day: 15, isOpen: true)            // 进行中：白天没结束，不聚合
        let sleeps = set.sleeps.filter { $0.sleepID != SleepID("s13") }   // 第 12 天的主睡眠缺失
        var recoveries = set.recoveries
        recoveries[CycleID("13")] = nil
        let plan = BackfillPlanner.dailyTargets(
            cycles: cycles.reversed(), sleeps: sleeps, recoveries: recoveries,
            existingWindows: [CycleID("12"): EngineFixtures.date(day: 12, hour: 7)..<EngineFixtures.date(day: 12, hour: 23)]  // 第 11 天已有日聚合（日常路径落过）
        )
        #expect(plan.targets.map(\.cycleID) == [CycleID("11"), CycleID("14"), CycleID("15")])
        #expect(plan.targets.first?.window == EngineFixtures.date(day: 11, hour: 7)..<EngineFixtures.date(day: 11, hour: 23))
        #expect(plan.unavailable == 1)
    }

    @Test("已有日聚合但窗口与现行白天窗不同（2026-09-24 之前的多日窗口径、或主睡眠被 WHOOP 改过）：重新聚合；窗口相同的不重查")
    func dailyTargetsRefetchStaleWindows() {
        let set = EngineFixtures.consecutiveDays(3, from: 30)
        let current = EngineFixtures.date(day: 31, hour: 7)..<EngineFixtures.date(day: 31, hour: 23)
        let stale = EngineFixtures.date(day: 32, hour: 7)..<EngineFixtures.date(day: 34, hour: 23)   // 旧口径的 64 h 窗
        let plan = BackfillPlanner.dailyTargets(
            cycles: set.cycles, sleeps: set.sleeps, recoveries: set.recoveries,
            existingWindows: [CycleID("31"): current, CycleID("32"): stale]
        )
        #expect(plan.targets.map(\.cycleID) == [CycleID("32"), CycleID("33")])
        #expect(plan.targets.first?.window == EngineFixtures.date(day: 32, hour: 7)..<EngineFixtures.date(day: 32, hour: 23))
        #expect(plan.unavailable == 0)
    }

    @Test("日间 RHR 补拉的目标：窗起点落在回填窗内、缺 RHR 的日聚合，按它自己的窗口、窗起点升序；有 RHR 的、窗外的（早于窗起点、晚于 now）都不拉")
    func restingHeartRateTargetsInWindowOnly() {
        func daily(_ cycle: String, day: Int, rhr: Double?) -> AppleDailyRecord {
            AppleDailyRecord(
                cycleID: CycleID(cycle), windowStart: EngineFixtures.date(day: day, hour: 7), windowEnd: EngineFixtures.date(day: day, hour: 23),
                steps: 8_000, walkingSpeed: nil, vo2Max: nil, standHours: nil, heartSampleCount: nil,
                fetchedAt: EngineFixtures.date(day: day + 1), restingHeartRate: rhr
            )
        }
        // 回填窗 = [第 10 天 07:30, 第 100 天 07:30)。
        let dailies = [
            daily("61", day: 61, rhr: nil),
            daily("60", day: 60, rhr: 57),
            daily("11", day: 11, rhr: nil),          // 窗内：第 11 天 07:00 ≥ 第 10 天 07:30
            daily("10", day: 10, rhr: nil),          // 窗外：第 10 天 07:00 早于窗起点半小时
            daily("100", day: 100, rhr: nil),        // 窗内：第 100 天 07:00 早于 now（07:30）
            daily("101", day: 101, rhr: nil),        // 窗外：晚于 now（时钟回拨后库里有未来的记录）
        ]
        let targets = BackfillPlanner.restingHeartRateTargets(dailies: dailies, now: Self.now)
        #expect(targets.map(\.cycleID) == [CycleID("11"), CycleID("61"), CycleID("100")])
        #expect(targets.first?.window == EngineFixtures.date(day: 11, hour: 7)..<EngineFixtures.date(day: 11, hour: 23))
        #expect(BackfillPlanner.restingHeartRateTargets(dailies: [daily("60", day: 60, rhr: 57)], now: Self.now).isEmpty)
    }

    @Test("日聚合按 recovery 指向的睡眠配主睡眠（WHOOP 自己给的答案优先于入睡时刻）")
    func dailyTargetsPreferRecoveryPairing() {
        let cycle = EngineFixtures.cycle(day: 20)
        // 入睡时刻相符的是 s21（8 小时），recovery 指向的是一条 22:50 入睡、7 小时的 alt——白天窗从 alt 的 end 起算。
        let alt = EngineFixtures.sleep(day: 20, onsetHour: 22.9, durationHours: 7, id: "alt")
        let plan = BackfillPlanner.dailyTargets(
            cycles: [cycle], sleeps: [EngineFixtures.sleep(day: 20), alt],
            recoveries: [CycleID("21"): EngineFixtures.recovery(day: 20, sleepID: "alt")], existingWindows: [:]
        )
        #expect(plan.targets.first?.window.lowerBound == alt.end)
    }

    @Test("进度的天数：拉完是满窗；还没拉到记录是 0；否则从窗口末端数到拉到的最早记录（向上取整、钳在窗长内）")
    func daysCovered() {
        let windowEnd = Self.now
        var progress = BackfillResourceProgress()
        #expect(progress.daysCovered(windowEnd: windowEnd, windowDays: 90) == 0)
        progress.oldestStart = windowEnd.addingTimeInterval(-10.2 * 86_400)
        #expect(progress.daysCovered(windowEnd: windowEnd, windowDays: 90) == 11)
        progress.oldestStart = windowEnd.addingTimeInterval(-200 * 86_400)
        #expect(progress.daysCovered(windowEnd: windowEnd, windowDays: 90) == 90)
        progress.oldestStart = windowEnd.addingTimeInterval(-3 * 86_400)
        progress.isDone = true
        #expect(progress.daysCovered(windowEnd: windowEnd, windowDays: 90) == 90)
    }
}
