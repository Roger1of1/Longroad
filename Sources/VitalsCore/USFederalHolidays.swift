import Foundation

/// 美国联邦假日的 OPM observed 日，按规则生成（阶段 5 C 线；取代 `Holidays.json` 里 2024–2027 的逐年静态表，裁定 R-P5-C1）。
///
/// 十一个法定假日（5 U.S.C. 6103(a)）：
/// - New Year's Day 1-1；Birthday of Martin Luther King, Jr. 1 月第 3 个周一（1986 起）；Washington's Birthday 2 月第 3 个周一；
///   Memorial Day 5 月最后一个周一；Juneteenth National Independence Day 6-19（Pub. L. 117-17，**2021 起**）；Independence Day 7-4；
///   Labor Day 9 月第 1 个周一；Columbus Day 10 月第 2 个周一；Veterans Day 11-11；Thanksgiving Day 11 月第 4 个周四；Christmas Day 12-25。
/// - **observed 规则**（5 U.S.C. 6103(b)、EO 11582，OPM 各年表）：落在周六 → 前一个周五；落在周日 → 后一个周一。New Year's Day 逢周六时
///   observed 日是**前一年**的 12-31——记在前一年（OPM 把它列在次年表的第一行，如 2028 表首行的 2027-12-31）。
/// - 不收：Inauguration Day（只适用华盛顿特区一带，与旧表同口径）；总统令临时加的休息日（如 2024-12-24）——不是规则，旧表也没有。
///
/// `firstYear = 1986`：MLK Day 首次放假的一年；其余各项的现行规则自 1971 年（Uniform Monday Holiday Act）/ 1978 年（Veterans Day 回到
/// 11-11）起即如此。更早的年份不归规则管（只判星期）——可穿戴数据不会早到那里。
///
/// 纯算术：星期用 Sakamoto 公式（前推公历），不经 `Calendar`、不读时钟，任何进程任何时区结果相同。
public enum USFederalHolidays {
    /// 区域名（与寿命表的 US 同一个字符串）。
    public static let region = "US"
    /// Juneteenth 成为联邦假日的第一年（2021-06-17 签署，当年 observed 日为 06-18 周五）。
    public static let juneteenthFirstYear = 2021
    /// 现行规则（见类型注释）。改了输出就升 `version`（`USFederalHolidaysTests` 钉着全部日期的摘要）。
    public static let rule = HolidayRule(kind: .usFederalObserved, version: 1, firstYear: 1986)

    /// 规则日历：静态集合为空，覆盖年份交给规则（`HolidayCalendar.covers(year:)`）。
    public static let calendar = HolidayCalendar(
        region: region, coveredYears: [], restDays: [], makeUpWorkdays: [], sources: sources, rule: rule
    )

    /// 规则的出处（2026-09-24 取得）：法条、observed 的行政令、Juneteenth 的立法、OPM 的逐年表（2011–2030 与规则逐日核对过）。
    public static let sources = [
        HolidaySource(
            title: "5 U.S.C. 6103 Holidays（十一个法定假日与周末顺延，(a)(b) 两款）",
            url: "https://www.law.cornell.edu/uscode/text/5/6103", retrievedOn: "2026-09-24"
        ),
        HolidaySource(
            title: "Executive Order 11582（周六 → 前一个周五、周日 → 后一个周一）",
            url: "https://www.archives.gov/federal-register/codification/executive-order/11582.html", retrievedOn: "2026-09-24"
        ),
        HolidaySource(
            title: "Juneteenth National Independence Day Act（Pub. L. 117-17，2021 起）",
            url: "https://www.congress.gov/bill/117th-congress/senate-bill/475", retrievedOn: "2026-09-24"
        ),
        HolidaySource(
            title: "OPM「Federal Holidays」2011–2030 Holiday Schedules（observed 日；Inauguration Day 只适用华盛顿特区一带，不收）",
            url: "https://www.opm.gov/policy-data-oversight/pay-leave/federal-holidays/", retrievedOn: "2026-09-24"
        ),
    ]

    /// `year` 这一年里的 observed 日（按日期升序）：本年各假日落在本年的 observed 日，加上次年 New Year's Day 逢周六时本年的 12-31；
    /// 本年 New Year's Day 逢周六时它记在上一年，不在这里。`year` 早于 `rule.firstYear` 时为空。
    public static func observedDays(year: Int) -> [(month: Int, day: Int)] {
        guard year >= rule.firstYear else { return [] }
        var days: [(month: Int, day: Int)] = []
        for nominal in nominalDays(year: year) {
            let observed = observe(year: year, month: nominal.month, day: nominal.day)
            if observed.year == year { days.append((observed.month, observed.day)) }
        }
        let nextNewYear = observe(year: year + 1, month: 1, day: 1)
        if nextNewYear.year == year { days.append((nextNewYear.month, nextNewYear.day)) }
        return days.sorted { ($0.month, $0.day) < ($1.month, $1.day) }
    }

    /// 本年十一个（2021 之前十个）假日的名义日期（未顺延），按日期升序。
    static func nominalDays(year: Int) -> [(month: Int, day: Int)] {
        var days: [(month: Int, day: Int)] = [
            (1, 1),
            (1, nthWeekday(3, of: monday, month: 1, year: year)),
            (2, nthWeekday(3, of: monday, month: 2, year: year)),
            (5, lastWeekday(monday, month: 5, year: year)),
        ]
        if year >= juneteenthFirstYear { days.append((6, 19)) }
        days += [
            (7, 4),
            (9, nthWeekday(1, of: monday, month: 9, year: year)),
            (10, nthWeekday(2, of: monday, month: 10, year: year)),
            (11, 11),
            (11, nthWeekday(4, of: thursday, month: 11, year: year)),
            (12, 25),
        ]
        return days
    }

    // MARK: - 星期算术（Gregorian：1 = 周日 … 7 = 周六，与 `Calendar.component(.weekday)` 同编号）

    static let sunday = 1
    static let monday = 2
    static let thursday = 5
    static let saturday = 7

    /// 前推公历的星期（Sakamoto）。`year` ≥ 1。
    static func weekday(year: Int, month: Int, day: Int) -> Int {
        let offsets = [0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4]
        let y = month < 3 ? year - 1 : year
        let zeroBasedSunday = (y + y / 4 - y / 100 + y / 400 + offsets[month - 1] + day) % 7
        return zeroBasedSunday + 1
    }

    /// 某月第 `n` 个星期 `weekday` 是几号。
    static func nthWeekday(_ n: Int, of weekday: Int, month: Int, year: Int) -> Int {
        let first = Self.weekday(year: year, month: month, day: 1)
        return 1 + (weekday - first + 7) % 7 + 7 * (n - 1)
    }

    /// 某月最后一个星期 `weekday` 是几号。
    static func lastWeekday(_ weekday: Int, month: Int, year: Int) -> Int {
        let last = daysInMonth(year: year, month: month)
        let lastWeekday = Self.weekday(year: year, month: month, day: last)
        return last - (lastWeekday - weekday + 7) % 7
    }

    /// OPM 顺延：周六 → 前一天，周日 → 后一天。只会从 1-1 退到上一年的 12-31；其余固定日期（6-19、7-4、11-11、12-25）前后一天都不跨月。
    static func observe(year: Int, month: Int, day: Int) -> (year: Int, month: Int, day: Int) {
        switch weekday(year: year, month: month, day: day) {
        case saturday:
            return day > 1 ? (year, month, day - 1) : previousDay(year: year, month: month)
        case sunday:
            return day < daysInMonth(year: year, month: month) ? (year, month, day + 1) : nextDay(year: year, month: month)
        default:
            return (year, month, day)
        }
    }

    private static func previousDay(year: Int, month: Int) -> (year: Int, month: Int, day: Int) {
        month == 1 ? (year - 1, 12, 31) : (year, month - 1, daysInMonth(year: year, month: month - 1))
    }

    private static func nextDay(year: Int, month: Int) -> (year: Int, month: Int, day: Int) {
        month == 12 ? (year + 1, 1, 1) : (year, month + 1, 1)
    }

    static func daysInMonth(year: Int, month: Int) -> Int {
        switch month {
        case 2: (year % 4 == 0 && year % 100 != 0) || year % 400 == 0 ? 29 : 28
        case 4, 6, 9, 11: 30
        default: 31
        }
    }
}
