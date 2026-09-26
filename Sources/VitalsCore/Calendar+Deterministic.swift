import Foundation

extension Calendar {

    /// 引擎内唯一允许的日历（全局约束「日历确定性」）。ModelEngine、AgeEngine、SceneEngine、Ingestion、AppCore 共用这一份，
    /// 放在 VitalsCore 是为了不让 SceneEngine（widget 进程链接）为了一个日历去依赖 ModelEngine。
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

    /// 一天的秒数。固定偏移没有夏令时、POSIX 时间没有闰秒，所以每个本地日恰好这么长。
    private static let secondsPerDay: TimeInterval = 86_400

    /// 固定偏移时区。非有限、或绝对值超过 18 小时的偏移回退 GMT。
    /// 先按 Double 判范围再转 Int：`Int(_:)` 对超出 Int 值域的 Double 会崩溃，
    /// 所以不能只靠 `TimeZone(secondsFromGMT:)` 返回 nil 兜底。
    public static func fixedTimeZone(offset: TimeInterval) -> TimeZone {
        guard let seconds = fixedOffsetSeconds(offset) else { return .gmt }
        return TimeZone(secondsFromGMT: seconds) ?? .gmt
    }

    /// 本地日内秒数 [0, 86 400)：与 `deterministic(offset:).dateComponents([.hour, .minute, .second], from:)`
    /// 换算成 `h × 3600 + m × 60 + s` 逐位相同（亚秒向下截掉），但不构造 Calendar / Locale / TimeZone，只做整数值的浮点算术。
    ///
    /// 偏移的归一与 `fixedTimeZone(offset:)` 同一条路（非有限或超 ±18 小时 → 0，范围内四舍五入到整分钟）。
    /// 结果是整秒：`s = ⌊t + o⌋`，返回 `s − ⌊s / 86 400⌋ × 86 400`；向下取整让 1970 年以前的负时间戳也落在 [0, 86 400)。
    /// 固定偏移没有夏令时、POSIX 时间没有闰秒，所以每个本地日恰好 86 400 秒，与 Calendar 路径一致；对拍测试钉住这一点。
    public static func localSecondsOfDay(_ date: Date, offset: TimeInterval) -> TimeInterval {
        let local = (date.timeIntervalSince1970 + TimeInterval(fixedOffsetSeconds(offset) ?? 0)).rounded(.down)
        return local - (local / secondsPerDay).rounded(.down) * secondsPerDay
    }

    /// 合法偏移（有限且 |offset| ≤ 18 h）四舍五入到整分钟、以秒返回；否则 nil（调用方回退 GMT / 0）。
    ///
    /// 整分钟而不是整秒（2026-09-26）：macOS 26 的 Foundation 不再保留秒级的固定偏移（`TimeZone(secondsFromGMT: 1)` 按 GMT 算），
    /// 按整秒归一时 Calendar 路与 `localSecondsOfDay` 的算术路差 1 秒（GitHub Actions macOS 基线上 `LocalSecondsOfDayTests` 红）。
    /// 真实偏移都是整分钟（WHOOP `timezone_offset` 是 `±hh:mm`，ISO 8601 同），所以对真实数据逐位不变；
    /// 两条路共用这一处归一，就不再依赖各版本 Foundation 怎么处理秒级偏移。
    private static func fixedOffsetSeconds(_ offset: TimeInterval) -> Int? {
        guard offset.isFinite, abs(offset) <= maximumFixedOffsetSeconds else { return nil }
        return Int((offset / 60).rounded()) * 60
    }
}
