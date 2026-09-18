import Foundation

extension Calendar {

    /// 引擎内唯一允许的日历（全局约束「日历确定性」）。
    ///
    /// - 公历（`.gregorian`），不随用户系统设置变化。
    /// - `Locale(identifier: "en_US_POSIX")`：星期、月份符号与解析规则固定，与设备语言无关。
    /// - 时区取固定偏移 `TimeZone(secondsFromGMT:)`，值来自 `FeatureRow.timezoneOffset`
    ///   （规格 12「时区变化 → 用 cycle 的 timezone_offset」）；不用命名时区，所以没有夏令时规则参与。
    /// - 周规则显式钉死为 ISO 8601（周一起，首周至少 4 天；裁定 R-2-1），供行为层的
    ///   「非重叠日历周」（规格 7.3）用，周报固定周日晚（规格 7.4）正好收整一周；
    ///   不依赖 locale 数据推断，locale 数据升级也不会改变周序号。
    ///
    /// 偏移非有限或超出 ±18 小时时回退到 GMT，而不是崩溃。
    public static func deterministic(offset: TimeInterval) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.timeZone = fixedTimeZone(offset: offset)
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }

    /// `TimeZone(secondsFromGMT:)` 接受的最大绝对偏移（±18 小时，Foundation 的限制）。
    private static let maximumFixedOffsetSeconds: TimeInterval = 18 * 3600

    /// 固定偏移时区。非有限、或绝对值超过 18 小时的偏移回退 GMT。
    /// 先按 Double 判范围再转 Int：`Int(_:)` 对超出 Int 值域的 Double 会崩溃，
    /// 所以不能只靠 `TimeZone(secondsFromGMT:)` 返回 nil 兜底。
    static func fixedTimeZone(offset: TimeInterval) -> TimeZone {
        guard offset.isFinite, abs(offset) <= maximumFixedOffsetSeconds else { return .gmt }
        return TimeZone(secondsFromGMT: Int(offset.rounded())) ?? .gmt
    }
}
