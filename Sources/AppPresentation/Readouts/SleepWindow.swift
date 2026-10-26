import Foundation
import Insights

/// 昨晚在床的时段（「Slept 7 h 20 min · 11:10 PM – 6:30 AM」与天气详情页的「Woke up」；调研地图 map-ports-coverage 第 3 节）。纯函数。
///
/// 起点 = 入睡钟点序列（`series(.bedtime)`，主睡眠开始的当地分钟数，[0, 1440)）在报告的夜锚点日上：夜锚点日 = 周期开始 − 12 h，
/// 所以正午之前的入睡钟点落在锚点日的**次日**（凌晨入睡、夜班的上午入睡），正午及之后落在锚点日当天（与 `bedtimeWrapHour` 同一个圆周切口）。
/// 终点 = 起点 + 在床时长（`NightCoverage.inBedHours`）。任一缺失或不是有限数 → nil。只做日子与秒的算术，不经日历：
/// 锚点日的当地零点 = 日序号 × 86 400 − 那晚的时区偏移。
public enum SleepWindow {

    /// 入睡钟点的圆周切口（分钟）：早于它的算锚点日次日。
    public static let wrapMinute: Double = 12 * 60

    public static func make(
        bedtimeMinute: Double?, inBedHours: Double?, nightAnchorDay: LocalDay, timezoneOffset: TimeInterval
    ) -> ClosedRange<Date>? {
        guard let bedtimeMinute, let inBedHours, bedtimeMinute.isFinite, inBedHours.isFinite, inBedHours >= 0,
              timezoneOffset.isFinite else { return nil }
        let minute = bedtimeMinute < wrapMinute ? bedtimeMinute + 24 * 60 : bedtimeMinute
        let localMidnight = TimeInterval(nightAnchorDay.dayNumber) * 86_400 - timezoneOffset
        let start = Date(timeIntervalSince1970: localMidnight + minute * 60)
        return start...start.addingTimeInterval(inBedHours * 3_600)
    }
}
