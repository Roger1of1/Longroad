import Foundation
import VitalsCore

/// 报告里的数值与时刻格式。纯函数：数值一律 `FormatStyle`（`en_US_POSIX`、不分组），时刻一律按记录自带的固定偏移
/// （`Calendar.localSecondsOfDay` / `Calendar.deterministic(offset:)`）拼，不随 Mac 的语言、地区与时区变——
/// 报告要能原样抄进 `docs/field-validation.md`，同一份库两次生成逐字相同。
enum InspectFormat {

    private static let posix = Locale(identifier: "en_US_POSIX")
    private static let secondsPerHour: TimeInterval = 3_600

    /// 固定小数位；非有限值原样描述（`nan` / `inf`），不冒充数字。
    static func number(_ value: Double, _ fractionDigits: Int) -> String {
        guard value.isFinite else { return String(describing: value) }
        let text = value.formatted(.number.precision(.fractionLength(fractionDigits)).grouping(.never).locale(posix))
        // 舍入成零的负数（-0.001 → "-0.00"）不带负号：报告里的「-0.00」只会让人去找一个不存在的方向。
        if text.hasPrefix("-"), text.dropFirst().allSatisfy({ $0 == "0" || $0 == "." }) {
            return String(text.dropFirst())
        }
        return text
    }

    /// 带符号的固定小数位（正数前加 `+`），偏离量与贡献用。
    static func signed(_ value: Double, _ fractionDigits: Int) -> String {
        let text = number(value, fractionDigits)
        return value > 0 ? "+" + text : text
    }

    /// 可选数值；nil 显示 `—`。
    static func optional(_ value: Double?, _ fractionDigits: Int) -> String {
        value.map { number($0, fractionDigits) } ?? "—"
    }

    /// 百分比（0.25 → `25%`）。
    static func percent(_ fraction: Double) -> String {
        number(fraction * 100, 0) + "%"
    }

    /// 当地日期 `yyyy-MM-dd`。
    static func date(_ date: Date, offset: TimeInterval) -> String {
        let calendar = Calendar.deterministic(offset: offset)
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(padded(parts.year ?? 0, 4))-\(padded(parts.month ?? 0, 2))-\(padded(parts.day ?? 0, 2))"
    }

    /// 当地日期加星期（`2026-09-12 周六`）。
    static func dateWithWeekday(_ date: Date, offset: TimeInterval) -> String {
        "\(self.date(date, offset: offset)) \(weekday(date, offset: offset))"
    }

    /// 星期（`周一`…`周日`）。
    static func weekday(_ date: Date, offset: TimeInterval) -> String {
        let names = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
        let index = Calendar.deterministic(offset: offset).component(.weekday, from: date) - 1
        return names.indices.contains(index) ? names[index] : "周?"
    }

    /// 当地钟点 `HH:mm`（亚分钟截掉）。
    static func clock(_ date: Date, offset: TimeInterval) -> String {
        let seconds = Int(Calendar.localSecondsOfDay(date, offset: offset))
        return "\(padded(seconds / 3_600, 2)):\(padded(seconds % 3_600 / 60, 2))"
    }

    /// 当地日期与钟点 `yyyy-MM-dd HH:mm`，再带偏移（`+08:00`）。
    static func timestamp(_ date: Date, offset: TimeInterval) -> String {
        "\(self.date(date, offset: offset)) \(clock(date, offset: offset)) \(offsetLabel(offset))"
    }

    /// 偏移 `+08:00` / `-05:30`。
    static func offsetLabel(_ offset: TimeInterval) -> String {
        guard offset.isFinite else { return "±??" }
        let total = Int(offset.rounded())
        let sign = total < 0 ? "-" : "+"
        let magnitude = abs(total)
        return "\(sign)\(padded(magnitude / 3_600, 2)):\(padded(magnitude % 3_600 / 60, 2))"
    }

    /// 时长 `7:45`（小时:分钟）；负数带 `-`。
    static func duration(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite else { return "—" }
        let minutes = Int((abs(seconds) / 60).rounded())
        let sign = seconds < 0 ? "-" : ""
        return "\(sign)\(minutes / 60):\(padded(minutes % 60, 2))"
    }

    /// 小时数，一位小数。
    static func hours(_ seconds: TimeInterval) -> String {
        number(seconds / secondsPerHour, 1)
    }

    /// 是 / 否。
    static func yesNo(_ value: Bool) -> String {
        value ? "是" : "否"
    }

    /// 左侧补零到 `width` 位（负数不补）。
    static func padded(_ value: Int, _ width: Int) -> String {
        let digits = String(value)
        guard value >= 0 else { return digits }
        return String(repeating: "0", count: max(0, width - digits.count)) + digits
    }
}
