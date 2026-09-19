import Foundation

/// 周更节拍的周序号（规格 6.1「每周一更新」；阶段 3 计划 Task 11 契约）。
///
/// 序号 = 自 2020-01-06（星期一，ISO 8601 第 2020-W02 周的第一天）起经过的**完整周数**，
/// 以传入 `calendar` 的时区取当地日：周一 00:00 换周，跨年连续（不像 ISO 周号那样在 1 月归零），
/// 早于纪元的日期给负数。`DisplayLagState.weekIndex` / `BaselineAgeEstimate.weekIndex` /
/// `BodyShapeState.lastWeekIndex` 存的都是这个数。
///
/// 日历由调用方传入（R-2-1：`Calendar.deterministic(offset:)` 同款，公历、固定偏移、周一起），
/// 本类型不读系统时钟、不读系统时区。
public enum WeekIndex {
    /// 纪元：2020-01-06（星期一）。
    public static let epochComponents = DateComponents(year: 2020, month: 1, day: 6)

    /// `date` 所在的当地日距纪元的完整周数（向下取整，负数也向下取整）。
    /// `calendar` 无法构造纪元日（不可能的公历配置）时返回 0。
    public static func index(of date: Date, calendar: Calendar) -> Int {
        guard let epoch = calendar.date(from: epochComponents) else { return 0 }
        let epochDay = calendar.startOfDay(for: epoch)
        let day = calendar.startOfDay(for: date)
        let days = calendar.dateComponents([.day], from: epochDay, to: day).day ?? 0
        return floorDivide(days, by: 7)
    }

    /// 向下取整的整除：−1 / 7 → −1（Swift 的 `/` 对负数向零取整）。
    static func floorDivide(_ value: Int, by divisor: Int) -> Int {
        let quotient = value / divisor
        let remainder = value % divisor
        return (remainder != 0 && (remainder < 0) != (divisor < 0)) ? quotient - 1 : quotient
    }
}
