import Foundation

extension InsightsConstants {
    /// 周报 v2（B5；裁定 R-P7-30，Task 24，校准清单第 71 条）。
    public enum Digest {
        /// 一周至多几句（按 `DigestTopic` 顺序）。
        public static let maximumSentences = 5
        /// 推送的那条发现必须出现在第几句（1 起；R-P7-30 的不变式）。
        public static let pushedFindingSentence = 2

        /// 第一句「本周对前四周」的候选指标（计划 Task 24 规则 1：HRV、睡眠 RHR、睡眠时长、步数），并列时按这个顺序。
        public static let weekVersusMonthMetrics: [MetricID] = [.hrv, .sleepingHeartRate, .sleepDuration, .steps]

        /// 「连续几周」往回看至多几周（含本周）。
        // 裁定值，计划未给：8 周 = 长期层与行为层的累计窗（规格 7.2、7.3）；再长的「连续」交给第二句的长期发现（裁定 R-P7-E23）。
        public static let maximumStreakWeeks = 8

        /// 规律性（第三句）：本周 SRI 对近 8 周（不含本周）的中位，|差| ≥ 5 分才说高 / 低（计划 Task 24 规则 3；5 分 = SRI 的 MCID，
        /// 与序列的规律性带同一个数），之前的周值至少 4 个（与规律性带的门同一个数），否则不比。
        public static let sriChangeThreshold = Series.sriBandHalfWidth
        public static let sriUsualWeeks = Series.sriBandWeeks
        public static let sriUsualMinimum = Series.sriBandMinimum

        /// 周报窗：本周（7 天）+ 前四周（28 天）+ 往回数「连续几周」要的 7 × (8 − 1) 天。
        public static var windowDays: Int {
            Series.summaryLatestDays + Series.summaryPreviousDays + 7 * (maximumStreakWeeks - 1)
        }
    }
}
