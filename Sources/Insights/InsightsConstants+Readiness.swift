import Foundation

extension InsightsConstants {
    /// 准备度（B2；Task 3 立基线深度，T19 / T20 往里加显示档与贡献因素的常量）。
    public enum Readiness {
        /// 累计有效 HRV 夜少于这个数 = 基线暂定（裁定 R-P7-4；与 R-P7-5 的「累计有效夜 ≥ 21」同一个数）。
        public static let tentativeBelowValidNights = 21
        /// `BaselineDepth.validHRVNights` 的封顶（计划第 4.2 节）。
        public static let validNightsCap = 999
        /// 带位置 (7 日 ln 均值 − 带中心) / 半宽 裁到 ±3（计划第 4.2 节 `ReadinessSummary.bandPosition`）。
        public static let bandPositionLimit = 3.0
        /// 贡献因素至多几条、|偏离| 至少多少（裁定 R-P7-29；校准清单第 69 条）。
        public static let maximumContributors = 3
        public static let minimumContributorDeviation = 1.0
        /// Steady 日不作解释，只在测到的信号 |偏离| ≥ 这个数时给一条「值得注意」（计划 Task 20）。
        public static let notableSteadyDeviation = 1.5
        /// 前一天负荷的个人范围取最近多少行的 strain、至少几个值（裁定 R-P7-E40：与 SWC 带、睡眠 RHR 范围同为 28 行 / 14 个）。
        public static let priorLoadWindowCycles = 28
        public static let priorLoadMinimumCount = 14
    }
}
