import Foundation

/// 一个当地日历日是工作日还是休息日（阶段 4 Task 3）。
///
/// 规格 5.2 的 WEEKEND（夜 D 打标签 ⇔ D + 1 是休息日）与规格 5.1 行为特征的工作日二值项（D 是工作日取 1）
/// 同源于这一个判定：`HolidayCalendar.dayKind`。
public enum DayKind: String, Sendable, Codable {
    case workday
    case restDay
}
