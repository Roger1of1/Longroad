import Foundation
import Insights

/// 周序号 → 那一周的星期一（身体年龄的「updated Mon, Oct 6」、12 周图的横轴；调研地图 map-ports-coverage 第 3 节）。纯函数。
///
/// 周序号是周更节拍的序号（Ingestion `WeekIndex`）：自 2020-01-06（星期一）起的完整周数，周一 00:00 换周。这里只做反方向的日子算术
///（`LocalDay` 的公历日序号，不经日历）；与 `WeekIndex.index(of:calendar:)` 互逆由 app 一侧的测试钉住（`Readouts/` 不 import Ingestion）。
public enum WeekIndexDate {

    /// 纪元：2020-01-06（星期一）。
    public static let epoch = LocalDay(year: 2020, month: 1, day: 6)

    /// 第 `index` 周的星期一（当地日）。负数向纪元之前数。
    public static func monday(ofWeek index: Int) -> LocalDay {
        epoch.adding(days: 7 * index)
    }

    /// 第 `index` 周的星期一 00:00（显示用）：按公历建、只取调用方日历的时区——`LocalDay` 是公历年月日，交给和历、佛历会落到别的世纪、
    /// 别的星期几（同 `LandingStamp.startOfDay(in:)`）；显示时交给日期格式，按本人的日历与语言写出来。算不出时 nil。
    public static func mondayStart(ofWeek index: Int, calendar: Calendar) -> Date? {
        let day = monday(ofWeek: index)
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        return gregorian.date(from: DateComponents(year: day.year, month: day.month, day: day.day))
    }
}
