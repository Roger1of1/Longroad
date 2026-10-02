import AgeEngine
import Foundation
import ModelEngine
import Testing
@testable import ActionEngine

@Suite("动作引擎常量（规格 8.1、8.2、8.4、6.5）")
struct ActionConstantsTests {

    @Test("常量：规格值，以及与别的包同义常量的相等")
    func constantsMatchSpecAndSources() {
        typealias T = ActionConstants.Triggers
        typealias P = ActionConstants.Parameters
        typealias C = ActionConstants.ColdStart

        // 规格 8.1 触发 2、3 的规格值即校准前的阈值。
        #expect(TriggerThresholds.spec == TriggerThresholds(behaviorAgeYears: 1.5, microlifeMargin: 1.0))
        #expect(T.behaviorAgeConsecutiveDays == 2)
        #expect(T.microlifeRecentCount == 7 && T.microlifeReferenceWindowDays == 60)

        // 规格 6.5 / 15：单夜 MDC95 与长期层的 MDC95 单次表是同一个 0.23。
        #expect(T.hrvDailyDropMaximumDeviation == -(EngineParameters.LongTerm.mdc95Single[.lnRMSSD] ?? .nan))
        // P90 的窗与门槛与 TRAINING（R-17-3）同源；分位 0.9 与 `ContextLabelSequencer.strainPercentile` 的相等在 Task 16 钉。
        #expect(T.strainPercentile == 0.9)
        #expect(T.strainPercentileWindowDays == 60 && T.strainPercentileMinimumCount == 14)
        // 中位入睡门槛与 LATE / bedtimeShift 同一个 14（R-5-2）；B 的 60 日窗、> 60 分钟（规格 8.2 B）。
        #expect(T.onsetMedianMinimumNights == 14 && T.onsetMedianWindowDays == 60 && T.lateOnsetThresholdMinutes == 60)
        #expect(T.sleepDebtThresholdMinutes == 30)
        // W：VO2 max 超 4 周 = 年龄引擎的 28 天；有氧指标 = VO2 max 与步速。
        #expect(T.vo2StaleAfterDays == 28)
        #expect(T.aerobicDeclineKeys == [.vo2Max, .walkingSpeed, .walkingHeartRate, .heartRateRecovery], "阶段 7 Task 27 加两个心肺通道")

        // 规格 8.2 参数列与 15「动作 N / M / X」。
        #expect(P.walkColdStartMinutes == 25 && P.walkMinutesRange == 15...45 && P.walkGranularityMinutes == 5)
        #expect(P.walkTargetSteps == 8_000 && P.walkTargetStepsOver60 == 6_000 && P.walkOver60Age == 60)
        // ≥ 60 岁目标比 < 60 岁低 2,000 步，恰是年龄引擎 ≥ 60 岁步数节点的平移量：两处的 60 岁口径一致。
        #expect(P.walkTargetStepsOver60 - P.walkTargetSteps == AgeParameters.Microlife.Steps.over60Shift)
        #expect(P.bedtimeGranularityMinutes == 30 && P.bedtimeOffsetMinutes == 30 && P.bedtimeWindowDays == 60)
        #expect(P.extraSleepMinutesRange == 30...90 && P.extraSleepGranularityMinutes == 10)

        // 规格 8.4、14：第 6 周（42 天）、约 19 有效夜、第 12 周（84 天）。
        #expect(C.dailyActionsOpenDay == 6 * 7 && C.easyDayMinimumHRVNights == 19 && C.vo2StaleOpenDay == 12 * 7)

        // Task 14：回看窗覆盖选择要读的每一个窗（触发判定、参数、冷却、措辞轮换），生产路径按它给历史与投放记录。
        let windows = [
            T.onsetMedianWindowDays, T.strainPercentileWindowDays - 1, T.microlifeReferenceWindowDays - 1,
            T.behaviorAgeChainMaxGapDays, T.acuteRedLookbackDays - 1, T.stepsDriftValidDays - 1,
            P.bedtimeWindowDays - 1, P.typicalStepsWindowDays - 1,
            ActionConstants.Cooldown.windowDays - 1, ActionConstants.Cooldown.variantLookbackDays,
        ]
        #expect(ActionConstants.decisionLookbackDays == windows.max())
        // 规格 8.3 反习惯化与 R-A12 的周冷却（5 / 14 ≈ 3 / 8）。
        #expect(ActionConstants.Cooldown.maxConsecutiveDays == 2 && ActionConstants.Cooldown.maxPerWindow == 5)
        #expect(ActionConstants.Weekly.maxConsecutiveWeeks == 2 && ActionConstants.Weekly.maxPerWindow == 3)
        // 周报读长期层发现的窗 = 周报候选作废的 4 周（`AppCoreConstants.Weekly.candidateMaxAgeDays`，Task 16 钉相等）。
        #expect(ActionConstants.Weekly.aerobicDeclineLookbackDays == 28)
    }

    @Test("采纳与校准常量：规格值；网格升序、首项即规格值、θ₂ 最严值即表口径上界")
    func adoptionAndCalibrationConstants() {
        typealias A = ActionConstants.Adoption
        typealias C = ActionConstants.Calibration

        // 规格 8.2 采纳信号列：A 12:00–20:00、100 步 / 分（与 N 的换算同一个 100）；B +15 分钟；C 0.6 M；D 70%、< 5 分钟；W 7 日、20 分钟、15 分钟。
        #expect(A.walkStepsWindowStartHour == 12 && A.walkStepsWindowEndHour == 20)
        #expect(A.walkStepsPerMinute == 100 && A.walkStepsPerMinute == ActionConstants.Parameters.walkStepsPerMinute)
        #expect(A.bedtimeToleranceMinutes == 15 && A.extraSleepFraction == 0.6)
        #expect(A.easyDayLowZones == [1, 2] && A.easyDayHighZones == [4, 5])
        #expect(A.easyDayMinimumLowFraction == 0.7 && A.easyDayMaximumHighSeconds == 5 * 60)
        #expect(A.weeklyWindowDays == 7 && A.weeklyMinimumWorkoutMinutes == 20 && A.weeklyMinimumHighZoneMinutes == 15)
        #expect(A.weeklySports == ["walking", "running", "hiking"] && A.weeklyHighZones == [4, 5])
        #expect(A.closingGraceSeconds == 2 * 3_600)

        // 规格 8.1：≤ 1 次 / 30 天、前 60 天；计数日下限 = 一个目标周期。
        #expect(C.targetEpisodesPerPeriod == 1 && C.targetPeriodDays == 30 && C.windowDays == 60)
        #expect(C.minimumCountedDays == C.targetPeriodDays)
        // 网格升序（由灵敏到严格）、不重复，首项即规格值：校准只会收紧、不会放松。
        for grid in [C.behaviorAgeGrid, C.microlifeMarginGrid] {
            #expect(grid == grid.sorted() && Set(grid).count == grid.count)
        }
        #expect(C.behaviorAgeGrid == [1.5, 2.0, 2.5, 3.0, 3.5] && C.microlifeMarginGrid == [1.0, 1.25, 1.5, 2.0])
        #expect(C.behaviorAgeGrid.first == TriggerThresholds.spec.behaviorAgeYears)
        #expect(C.microlifeMarginGrid.first == TriggerThresholds.spec.microlifeMargin)
        // θ₂ 最严值 3.5 = 表口径上界（≤ 4,000 步且短睡 2.2 + 1.3），而且可达：最严的网格值不是死触发。
        let tableMax = TriggerEvaluator.behaviorTableYears(steps: 4_000, totalSleepTime: 5 * 3_600, ageYears: 40)
        #expect(isApproximatelyEqual(tableMax, 3.5) && (tableMax ?? 0) >= (C.behaviorAgeGrid.last ?? .infinity))
    }
}
