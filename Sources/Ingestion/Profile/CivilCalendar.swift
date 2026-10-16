import Foundation

/// 组合根交给后端的日历（档案年龄、周序号、周任务、HealthKit 锚点、各日闸的日键）：公历，只取设备日历的时区、地区与周规则。
///
/// 后端按年月日算的都是公历：`LocalDay` 是公历日序号，`WeekIndex` 的纪元 2020-01-06 是公历，HealthKit 的生日也是公历。手机设成和历、
/// 佛历时直接拿设备日历取年月日会落到 8 年 / 2569 年——`UserProfileBuilder.ageYears` 得负数（建不出档案，`needsProfile` 一直成立）
/// 或差出几百岁，`WeekIndex.index` 得 -104941 / 28684。与 `HomeReadoutsModel`、`WeekIndexDate.mondayStart`、`ExperimentWiring.restDay`
/// 同一理由；显示照旧交给 SwiftUI 环境里的设备日历与日期格式。设备日历本来就是公历时原样返回，行为与改前逐位相同。
public enum CivilCalendar {
    /// `device`（app 传 `.current`）的公历版本：时区、地区、一周从星期几起、首周最少天数照抄；已是公历时原样返回。
    public static func gregorian(from device: Calendar) -> Calendar {
        guard device.identifier != .gregorian else { return device }
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = device.locale
        calendar.timeZone = device.timeZone
        // 周规则在设地区之后再抄：有的平台设地区会把它们重置成地区的缺省。
        calendar.firstWeekday = device.firstWeekday
        calendar.minimumDaysInFirstWeek = device.minimumDaysInFirstWeek
        return calendar
    }
}
