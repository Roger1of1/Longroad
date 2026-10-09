import Foundation

/// 句子里的数字（渲染层只经占位符放数；计划 Global Constraints「句子里的数字只来自占位符」）。与区域设置无关、确定性：四舍五入（半数远离 0）
/// 到 `fractionDigits` 位后用整数运算拼出十进制串，不分组、小数点固定为「.」（与 `ReportRenderer` 的整数口径同一种）。
public enum ReportNumber {

    public static func text(_ value: Double, fractionDigits: Int) -> String {
        guard value.isFinite else { return "0" }
        let digits = max(0, min(fractionDigits, 6))
        var scale = 1.0
        for _ in 0..<digits { scale *= 10 }
        let scaled = (abs(value) * scale).rounded(.toNearestOrAwayFromZero)
        guard scaled < 9e15 else { return String(Int64(value.rounded())) }
        let units = Int64(scaled)
        let sign = value < 0 && units != 0 ? "-" : ""
        guard digits > 0 else { return sign + String(units) }
        let divisor = Int64(scale)
        let fraction = String(units % divisor)
        return sign + String(units / divisor) + "." + String(repeating: "0", count: digits - fraction.count) + fraction
    }
}
