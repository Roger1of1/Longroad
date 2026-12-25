import Foundation

extension InsightsConstants {
    /// 感觉打卡（B4；裁定 R-P7-40、R-P7-E9；校准清单第 57 条）。
    public enum CheckIn {
        /// 感觉与精力的取值。
        public static let scale: ClosedRange<Int> = 1...5
        /// 早上时段在当地 12:00 之前。
        public static let morningEndsHour = 12
        /// 午后时段在当地 18:00 之前，其余为晚（计划 Task 22）。
        public static let afternoonEndsHour = 18
        /// 累计这么多条之后才出一致率，每这么多周出一次（R-P7-40 的「报告」节奏：周报与校准清单第 57 条用）。
        public static let agreementReportingMinimum = 60
        public static let agreementReportingWeeks = 4
        /// 滚动一致率取最近多少条可比的早上打卡（计划 Task 22「近 60 条」，与上面的 60 同一个数）。
        public static let statisticsWindow = agreementReportingMinimum
        /// 可比的早上打卡少于这么多条不出统计（计划 Task 22「< 20 条不出统计」；Wilson 区间在 n = 20 时半宽约 ±0.18）。
        public static let statisticsMinimum = 20
        /// Wilson 95% 区间的 z（Φ⁻¹(0.975)）。
        public static let wilsonZ95 = 1.959_963_984_540_054
        /// 校准清单第 57 条：同一方向的分歧超过这个比例、且它的 Wilson 95% 下界超过 `directionalDisagreementLowerBound` → 交 owner 裁
        ///（`FeelAgreementReport.directionalDisagreement`；只提示，不改阈值）。
        public static let directionalDisagreementRate = 0.40
        public static let directionalDisagreementLowerBound = 0.30
        /// The first question of the check-in sheet (R-P7-40), stored with each check-in since 31 October 2026 (LP6 protocol section 11,
        /// LP2 item 1). The values 1…5 are the same in both versions:
        ///
        /// | Version | Asked | Answers |
        /// |---|---|---|
        /// | 1 | "How do you feel right now?" | "Dragging" to "Full of energy", under five hikers, faces for a day |
        /// | 2, since 25 December 2026 (D-UI-25) | "How do you feel?" | "Bad", "Not great", "Okay", "Good", "Great", under five faces |
        public static let feelQuestion = CheckInQuestion(id: "checkIn.feel", version: 2)
        /// The second, "And your energy?", optional, five boxes 1…5:
        ///
        /// | Version | Answers |
        /// |---|---|
        /// | 1 | the ends "Dragging" and "Full of energy"; the word of a ticked box between them |
        /// | 2, since 25 December 2026 (D-UI-25) | a word under each box: "Very low", "Low", "Medium", "High", "Very high" |
        ///
        /// LP4-D5's band mapping covers both (SceneEngine `SceneConstants.Scene.CurrentEnergy.questionVersions`; AppCoreTests compare).
        public static let energyQuestion = CheckInQuestion(id: "checkIn.energy", version: 2)
        /// The steps window of a check-in's context (`CheckInContext.stepsBefore`, research EV-2): the 10 minutes before it.
        public static let contextStepsWindow: TimeInterval = 10 * 60
        /// The workout window of a check-in's context (`CheckInContext.minutesSinceWorkoutEnd`): a workout that ended in the
        /// 90 minutes before it, the spirit forecast's exercise time constant (τ_E, SceneEngine `SceneConstants.Forecast`).
        public static let contextWorkoutWindow: TimeInterval = 90 * 60
    }
}
