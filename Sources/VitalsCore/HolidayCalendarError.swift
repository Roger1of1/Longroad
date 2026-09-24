import Foundation

/// `HolidayCalendar.bundled(region:)` 的失败。调用方（`HolidayRegion.calendar`）一律回退 `.weekdayOnly`。
public enum HolidayCalendarError: Error, Sendable, Equatable {
    /// 内置表里没有这个区域（WORLD 本来就没有：它就是 `.weekdayOnly`）。
    case regionNotFound(String)
    /// 资源缺失或解不开；关联值是原因。
    case resourceUnavailable(String)
}
