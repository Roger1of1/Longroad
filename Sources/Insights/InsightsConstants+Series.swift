import Foundation

extension InsightsConstants {
    /// 图表序列（B7；T23 往里加门槛表，校准清单第 70 条）。
    public enum Series {
        /// 7 日线至少要几个有值的日（计划第 4.3 节 HRV 行「7 日 ln 均值（≥ 3 夜）」）。
        public static let rolling7MinimumDays = 3
    }
}
