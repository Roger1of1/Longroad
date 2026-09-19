import Foundation

extension Calendar {

    /// 场景引擎内唯一允许的日历（阶段 3 计划 Global Constraints「确定性」）。
    ///
    /// 与 ModelEngine 的 `Calendar.deterministic(offset:)` **同定义**，在这里另抄一份是为了不让 SceneEngine
    ///（widget 进程链接）依赖 ModelEngine：
    /// - 公历（`.gregorian`），不随用户系统设置变化。
    /// - `Locale(identifier: "en_US_POSIX")`：星期、月份符号与解析规则固定，与设备语言无关。
    /// - 时区取固定偏移 `TimeZone(secondsFromGMT:)`，值来自输入的 `timezoneOffset`；不用命名时区，没有夏令时规则参与。
    /// - 周规则钉死为 ISO 8601（周一起，首周至少 4 天；裁定 R-2-1）。
    ///
    /// 偏移非有限或超出 ±18 小时时回退到 GMT，而不是崩溃。
    public static func sceneCalendar(offset: TimeInterval) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.timeZone = sceneFixedTimeZone(offset: offset)
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }

    /// `TimeZone(secondsFromGMT:)` 接受的最大绝对偏移（±18 小时，Foundation 的限制）。
    private static let sceneMaximumFixedOffsetSeconds: TimeInterval = 18 * 3_600

    /// 固定偏移时区。非有限、或绝对值超过 18 小时的偏移回退 GMT。
    /// 先按 Double 判范围再转 Int：`Int(_:)` 对超出 Int 值域的 Double 会崩溃，所以不能只靠 `TimeZone(secondsFromGMT:)` 返回 nil 兜底。
    static func sceneFixedTimeZone(offset: TimeInterval) -> TimeZone {
        guard offset.isFinite, abs(offset) <= sceneMaximumFixedOffsetSeconds else { return .gmt }
        return TimeZone(secondsFromGMT: Int(offset.rounded())) ?? .gmt
    }
}
