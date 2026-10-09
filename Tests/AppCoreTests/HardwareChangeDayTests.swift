import AppCore
import Foundation
import Ingestion
import Testing

/// 换设备日（阶段 6 Task 6，裁定 R-P6-15；承接清单第三节「硬件更换」）：只让选日期时存当地当天 12:00，由时刻读回同一当地日；
/// 夏令时切换当天仍是钟面 12:00；同一当地日只存一条、删除只删那一天。
@Suite("换设备日（HardwareChangeDay）")
struct HardwareChangeDayTests {

    private static func calendar(_ identifier: String, fallbackOffsetHours: Int) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: identifier) ?? TimeZone(secondsFromGMT: fallbackOffsetHours * 3_600) ?? .gmt
        return calendar
    }

    /// UTC−5（无夏令时）、UTC+8、UTC+13（汤加，无夏令时）。
    private static let fixedOffsetCalendars: [(name: String, calendar: Calendar)] = [
        ("UTC−5", calendar("America/Bogota", fallbackOffsetHours: -5)),
        ("UTC+8", calendar("Asia/Shanghai", fallbackOffsetHours: 8)),
        ("UTC+13", calendar("Pacific/Tongatapu", fallbackOffsetHours: 13)),
    ]

    private static let newYork = calendar("America/New_York", fallbackOffsetHours: -5)

    private static func local(_ calendar: Calendar, _ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)))
    }

    @Test("换设备日：当地日 → 当天 12:00；由时刻读回同一日（UTC−5、UTC+8、UTC+13）")
    func localDayMapsToLocalNoonAndBack() throws {
        let day = HardwareChangeDay(year: 2026, month: 9, day: 30)
        for (name, calendar) in Self.fixedOffsetCalendars {
            let instant = day.instant(calendar: calendar)
            #expect(instant == (try Self.local(calendar, 2026, 9, 30, 12)), "\(name)")
            #expect(calendar.component(.hour, from: instant) == 12 && calendar.component(.minute, from: instant) == 0, "\(name)")
            #expect(HardwareChangeDay(instant: instant, calendar: calendar) == day, "\(name)")
            // 当地这一天里的任何时刻（凌晨、深夜）都读回同一日：选日期的时刻带着当前钟点。
            #expect(HardwareChangeDay(instant: try Self.local(calendar, 2026, 9, 30, 0, 5), calendar: calendar) == day, "\(name)")
            #expect(HardwareChangeDay(instant: try Self.local(calendar, 2026, 9, 30, 23, 55), calendar: calendar) == day, "\(name)")
        }
        // 同一时刻在不同时区是不同的当地日（UTC+13 已经是第二天）：日是当地的，不是 UTC 的。
        let instant = try Self.local(Self.fixedOffsetCalendars[0].calendar, 2026, 9, 30, 12)
        #expect(HardwareChangeDay(instant: instant, calendar: Self.fixedOffsetCalendars[2].calendar) == HardwareChangeDay(year: 2026, month: 10, day: 1))
    }

    @Test("换设备日：夏令时切换当天仍是 12:00（America/New_York 3 月、11 月）")
    func dstTransitionDaysStayAtWallClockNoon() throws {
        let calendar = Self.newYork
        #expect(calendar.timeZone.identifier == "America/New_York")
        for (month, day) in [(3, 8), (11, 1)] {
            let changeDay = HardwareChangeDay(year: 2026, month: month, day: day)
            let instant = changeDay.instant(calendar: calendar)
            #expect(calendar.component(.hour, from: instant) == 12 && calendar.component(.minute, from: instant) == 0)
            #expect(instant == (try Self.local(calendar, 2026, month, day, 12)))
            #expect(instant != calendar.startOfDay(for: instant).addingTimeInterval(12.0 * 3_600), "零点 + 12 h 在这天差一小时")
            #expect(HardwareChangeDay(instant: instant, calendar: calendar) == changeDay)
        }
    }

    @Test("换设备日：同一当地日加两次只存一条；删除只删那一天；比较按日历先后")
    func addingIsIdempotentPerLocalDayAndRemovingTouchesOnlyThatDay() throws {
        let calendar = Self.fixedOffsetCalendars[1].calendar
        let first = HardwareChangeDay(year: 2026, month: 3, day: 2)
        let second = HardwareChangeDay(year: 2026, month: 9, day: 14)
        let base = ProfileSettings(isRegularlyTrained: true, lifeTableRegion: "CN", sleepRHRReferenceOverride: 58)

        let once = HardwareChangeDay.adding(second, to: base, calendar: calendar)
        let twice = HardwareChangeDay.adding(second, to: once, calendar: calendar)
        #expect(once.whoopHardwareChanges == [second.instant(calendar: calendar)])
        #expect(twice == once, "同一当地日加两次只存一条")

        // 以前存的不在 12:00 的时刻也算那一天：不再加一条。
        var legacy = base
        legacy.whoopHardwareChanges = [try Self.local(calendar, 2026, 9, 14, 8, 30)]
        #expect(HardwareChangeDay.adding(second, to: legacy, calendar: calendar) == legacy)

        // 两天都登记后按时间升序；其余设置项原样。
        let both = HardwareChangeDay.adding(first, to: once, calendar: calendar)
        #expect(both.whoopHardwareChanges == [first.instant(calendar: calendar), second.instant(calendar: calendar)])
        #expect(both.isRegularlyTrained && both.lifeTableRegion == "CN" && both.sleepRHRReferenceOverride == 58)

        // 删除只删那一天（连同那天的旧时刻）。
        let removed = HardwareChangeDay.removing(second, from: both, calendar: calendar)
        #expect(removed.whoopHardwareChanges == [first.instant(calendar: calendar)])
        var withLegacy = both
        withLegacy.whoopHardwareChanges.append(try Self.local(calendar, 2026, 9, 14, 21))
        #expect(HardwareChangeDay.removing(second, from: withLegacy, calendar: calendar).whoopHardwareChanges == [first.instant(calendar: calendar)])
        #expect(HardwareChangeDay.removing(HardwareChangeDay(year: 2025, month: 1, day: 1), from: both, calendar: calendar) == both)

        #expect(first < second)
        #expect(HardwareChangeDay(year: 2026, month: 12, day: 31) < HardwareChangeDay(year: 2027, month: 1, day: 1))
        #expect(!(second < first) && !(first < first))
    }
}
