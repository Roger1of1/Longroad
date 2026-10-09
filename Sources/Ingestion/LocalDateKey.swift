import Foundation

/// 当地日键 `yyyy-MM-dd`（年补足 4 位、月日补足 2 位）。不用 `DateFormatter`（不是 Sendable，且受 locale 影响）。
/// 请求预算的当地日（`WhoopRequestBudget.dayKey`）、占位行号（`FeatureRowBuilder.missingCycleID`）、跨源检查的日期串
///（`CrossSourceRHRCheck`）与回放实验室共用这一份格式化。
public enum LocalDateKey {
    /// `calendar` 时区下 `date` 所在的当地日；取不到的分量按 0。
    public static func string(for date: Date, calendar: Calendar) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return string(year: components.year ?? 0, month: components.month ?? 0, day: components.day ?? 0)
    }

    /// 年月日直接拼。
    public static func string(year: Int, month: Int, day: Int) -> String {
        padded(year, width: 4) + "-" + padded(month, width: 2) + "-" + padded(day, width: 2)
    }

    private static func padded(_ value: Int, width: Int) -> String {
        let digits = String(value)
        return String(repeating: "0", count: max(0, width - digits.count)) + digits
    }
}
