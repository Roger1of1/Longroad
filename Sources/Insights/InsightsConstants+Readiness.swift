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
    }
}
