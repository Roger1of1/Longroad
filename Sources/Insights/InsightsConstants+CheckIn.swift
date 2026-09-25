import Foundation

extension InsightsConstants {
    /// 感觉打卡（B4；裁定 R-P7-40，T22 往里加其余常量，校准清单第 57 条）。
    public enum CheckIn {
        /// 感觉与精力的取值。
        public static let scale: ClosedRange<Int> = 1...5
        /// 早上时段在当地 12:00 之前（之后到 18:00 为午、其余为晚——T22 定晚段的界）。
        public static let morningEndsHour = 12
        /// 累计这么多条之后才出一致率，每这么多周出一次。
        public static let agreementReportingMinimum = 60
        public static let agreementReportingWeeks = 4
    }
}
