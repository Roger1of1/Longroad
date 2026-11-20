import Foundation
import Testing
@testable import AppPresentation

/// 试用的日子（`TrialDates`）：开始 = 结束 − 长度，第几天按当地日历日、钳在 1…总天数。
@Suite("付费墙：试用的日子 TrialDates")
struct TrialDatesTests {

    static let fourteenDays: TimeInterval = 14 * 86_400

    /// 固定时区的公历（测试不随机器的时区变）。
    static func calendar(_ identifier: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: identifier))
        return calendar
    }

    static func date(_ calendar: Calendar, _ year: Int, _ month: Int, _ day: Int, _ hour: Int = 10, _ minute: Int = 2) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)))
    }

    @Test("开始 = 结束 − 长度；十四天的试用一共 14 天")
    func startIsEndMinusLength() throws {
        let calendar = try Self.calendar("UTC")
        let end = try Self.date(calendar, 2026, 10, 18)
        let dates = TrialDates(end: end, length: Self.fourteenDays)
        #expect(dates.end == end)
        #expect(dates.start == end.addingTimeInterval(-Self.fourteenDays))
        #expect(dates.lengthDays == 14)
        #expect(TrialDates(end: end, length: 0).lengthDays == 1, "长度为零也至少一天，不出除零与第 0 天")
    }

    @Test("From the trial transaction's start and end (the yearly plan's introductory offer): the same as the end and the length")
    func fromStartAndEnd() throws {
        let calendar = try Self.calendar("UTC")
        let end = try Self.date(calendar, 2026, 10, 18)
        let start = end.addingTimeInterval(-Self.fourteenDays)
        #expect(TrialDates(start: start, end: end) == TrialDates(end: end, length: Self.fourteenDays))
        #expect(TrialDates(start: start, end: end).lengthDays == 14)
    }

    @Test("第几天：开始那天是第 1 天，样稿的 10 月 4 日开始、10 月 9 日是第 6 天，最后一天是第 14 天")
    func dayCountsCalendarDays() throws {
        let calendar = try Self.calendar("America/Los_Angeles")
        let dates = TrialDates(end: try Self.date(calendar, 2026, 10, 18), length: Self.fourteenDays)
        #expect(dates.day(at: try Self.date(calendar, 2026, 10, 4, 10, 2), calendar: calendar) == 1)
        #expect(dates.day(at: try Self.date(calendar, 2026, 10, 4, 23, 59), calendar: calendar) == 1)
        #expect(dates.day(at: try Self.date(calendar, 2026, 10, 9, 8, 0), calendar: calendar) == 6)
        #expect(dates.day(at: try Self.date(calendar, 2026, 10, 17, 23, 0), calendar: calendar) == 14)
    }

    @Test("钳在 1…14：开始之前（时钟拨乱）是第 1 天，结束之后（权益还没转成已结束）是第 14 天")
    func dayIsClamped() throws {
        let calendar = try Self.calendar("UTC")
        let dates = TrialDates(end: try Self.date(calendar, 2026, 10, 18), length: Self.fourteenDays)
        #expect(dates.day(at: try Self.date(calendar, 2026, 9, 30), calendar: calendar) == 1)
        #expect(dates.day(at: try Self.date(calendar, 2026, 10, 18, 12, 0), calendar: calendar) == 14)
        #expect(dates.day(at: try Self.date(calendar, 2026, 11, 2), calendar: calendar) == 14)
    }

    @Test("夏令时结束那一周（纽约 11 月 1 日）照样按日历日数，不因少一小时多算或少算一天")
    func dayAcrossDaylightSavingChange() throws {
        let calendar = try Self.calendar("America/New_York")
        let start = try Self.date(calendar, 2026, 10, 28, 21, 30)
        let dates = TrialDates(end: start.addingTimeInterval(Self.fourteenDays), length: Self.fourteenDays)
        #expect(dates.start == start)
        #expect(dates.day(at: try Self.date(calendar, 2026, 11, 1, 0, 30), calendar: calendar) == 5)
        #expect(dates.day(at: try Self.date(calendar, 2026, 11, 2, 7, 0), calendar: calendar) == 6)
    }
}
