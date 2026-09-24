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
        #expect(T.aerobicDeclineKeys == [.vo2Max, .walkingSpeed])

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
}
