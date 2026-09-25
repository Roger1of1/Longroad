import Foundation

extension InsightsConstants {
    /// 行为关联（B6；裁定 R-P7-31，T25 往里加其余常量，校准清单第 72 条）。
    public enum Associations {
        /// 近多少天的日序列。
        public static let windowDays = 120
        /// 行为的「有」「无」两态各至少几天。
        public static let minimumDaysPerState = 5
        /// Newey–West 标准误的滞后。
        public static let neweyWestLag = 7
        /// Benjamini–Hochberg 的 q：≤ 0.10 为 suggestive，≤ 0.05 为 clear（计划第 4.5 节）。
        public static let suggestiveQ = 0.10
        public static let clearQ = 0.05
        /// φ 系数 > 0.5 的行为说「常一起出现」。
        public static let coOccurrencePhi = 0.5
        /// 自我实验提议的块长（天；SleepBandits 2020：越短越多人做完）。
        public static let proposalBlockDays: ClosedRange<Int> = 2...4
    }
}
