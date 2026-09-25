import Foundation

extension InsightsConstants {
    /// 置信三档（裁定 R-P7-5；校准清单第 48 条）。
    public enum Confidence {
        /// 7 日窗有效 HRV 夜少于这个数没有档（haze 全；规格 5.5 的 ≥ 3 夜门）。
        public static let minimumWeekNights = 3
        /// 7 日窗有效 HRV 夜达到这个数才可能 high（Plews 2014「理想 5 天」）。
        public static let highWeekNights = 5
    }
}
