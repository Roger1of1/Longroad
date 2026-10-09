import Foundation

extension InsightsConstants {
    /// 给医生 / 教练 / 自己的导出（B5；Task 24）。
    public enum Export {
        /// 导出的月度汇总覆盖近多少个月（计划第 4.4 节「12 个月序列」）：窗最长 = 图表序列的最长窗（400 天）。
        public static let months = 12

        /// 月度汇总的分位：中位与四分位（第 7 型，与序列的带同一种）。
        public static let lowerQuartile = 0.25
        public static let upperQuartile = 0.75

        /// 导出里有哪些指标（按 `MetricID` 顺序）。计划 Task 24：医生不含身体年龄（也不含微生命与行为关联——导出结构里本来就没有），
        /// 教练含训练负荷与 HRV 细节、不含生殖区间，自己全部；用户关闭身体年龄时哪个受众都不含（R-P7-A11）。训练负荷只取测到的步数、活动当量
        /// 与手表的心肺量——WHOOP 的 Strain 分不出现在任何数据产品里（R-P7-29）。
        public static func metrics(excludesBodyAge: Bool) -> [MetricID] {
            MetricID.allCases.filter { $0 != .bodyAge || !excludesBodyAge }
        }

        /// 身体年龄是否排除：受众为医生或用户关闭（计划第 4.4 节 `excludesBodyAge`）。
        public static func excludesBodyAge(audience: ExportAudience, optedOut: Bool) -> Bool {
            audience == .doctor || optedOut
        }

        /// 周期建模暂停的说明给不给这个受众（「不含生殖区间」：教练不给）。
        public static func includesCyclePause(_ audience: ExportAudience) -> Bool {
            audience != .coach
        }

        /// CSV 日期列的表头。
        public static let csvDateColumn = "date"
        /// CSV 里的值保留几位小数（再去掉末尾的 0）。
        public static let csvFractionDigits = 4
    }
}
