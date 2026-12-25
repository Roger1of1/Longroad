import Foundation
import Testing
import VitalsCore

/// The quarter-hour rule for estimated times (D-UI-25): the quarter a time falls on or the next one, so that no sentence names a time that
/// has passed. And the five minutes of a focus session's stretch: the nearest, never one that has passed.
@Suite("An estimated time is said to the quarter hour, a stretch's end to five minutes, and always ahead")
struct ApproximateClockTests {

    private static func calendar(_ zone: String, locale: String = "en_US") throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: locale)
        calendar.timeZone = try #require(TimeZone(identifier: zone))
        return calendar
    }

    /// A moment on 3 January 2027 (Seattle's winter clock), or on the day given.
    private static func moment(
        _ hour: Int, _ minute: Int, _ second: Int = 0, day: Int = 3, month: Int = 1, in calendar: Calendar
    ) throws -> Date {
        let parts = DateComponents(year: 2027, month: month, day: day, hour: hour, minute: minute, second: second)
        return try #require(calendar.date(from: parts))
    }

    /// The day, hour, minute and second a moment shows on the wall.
    private static func wall(_ date: Date, _ calendar: Calendar) -> [Int] {
        let parts = calendar.dateComponents([.day, .hour, .minute, .second], from: date)
        return [parts.day ?? -1, parts.hour ?? -1, parts.minute ?? -1, parts.second ?? -1]
    }

    @Test("2:39 PM becomes 2:45 PM, 2:50 PM becomes 3 PM; a quarter stays, to the end of its minute")
    func nextQuarter() throws {
        let calendar: Calendar = try Self.calendar("America/Los_Angeles")
        let morning: Date = try Self.moment(9, 0, in: calendar)
        let cases: [(at: [Int], shown: [Int])] = [
            ([14, 39, 0], [3, 14, 45, 0]), ([14, 45, 0], [3, 14, 45, 0]), ([14, 46, 0], [3, 15, 0, 0]), ([14, 50, 0], [3, 15, 0, 0]),
            ([14, 31, 0], [3, 14, 45, 0]), ([14, 30, 59], [3, 14, 30, 0]), ([15, 0, 59], [3, 15, 0, 0]), ([15, 1, 0], [3, 15, 15, 0]),
        ]
        for item in cases {
            let date: Date = try Self.moment(item.at[0], item.at[1], item.at[2], in: calendar)
            let said: Date = ApproximateClock.quarterHour(date, after: morning, calendar: calendar)
            #expect(Self.wall(said, calendar) == item.shown, "\(item.at)")
        }
    }

    @Test("Never a time that has passed: 2:52 at 2:50 is 3:00, a quarter reached now gives the next, and so does a moment gone by")
    func neverPassed() throws {
        let calendar: Calendar = try Self.calendar("America/Los_Angeles")
        let cases: [(date: [Int], now: [Int], shown: [Int])] = [
            ([14, 52], [14, 50], [3, 15, 0, 0]), ([14, 45], [14, 45], [3, 15, 0, 0]), ([14, 45], [14, 44], [3, 14, 45, 0]),
            ([14, 10], [14, 50], [3, 15, 0, 0]), ([14, 51], [14, 50], [3, 15, 0, 0]),
        ]
        for item in cases {
            let date: Date = try Self.moment(item.date[0], item.date[1], in: calendar)
            let now: Date = try Self.moment(item.now[0], item.now[1], in: calendar)
            let said: Date = ApproximateClock.quarterHour(date, after: now, calendar: calendar)
            #expect(Self.wall(said, calendar) == item.shown, "\(item.date) at \(item.now)")
        }
    }

    @Test("Across midnight the day goes with it: 11:55 PM is 12:00 AM tomorrow, and so is 11:52 PM said at 11:50 PM; 12:04 AM is 12:15 AM")
    func midnight() throws {
        let calendar: Calendar = try Self.calendar("America/Los_Angeles")
        let evening: Date = try Self.moment(20, 0, in: calendar)
        let late: Date = try Self.moment(23, 55, in: calendar)
        #expect(Self.wall(ApproximateClock.quarterHour(late, after: evening, calendar: calendar), calendar) == [4, 0, 0, 0])
        let soon: Date = try Self.moment(23, 52, in: calendar)
        let now: Date = try Self.moment(23, 50, in: calendar)
        #expect(Self.wall(ApproximateClock.quarterHour(soon, after: now, calendar: calendar), calendar) == [4, 0, 0, 0])
        let early: Date = try Self.moment(0, 4, day: 4, in: calendar)
        #expect(Self.wall(ApproximateClock.quarterHour(early, after: evening, calendar: calendar), calendar) == [4, 0, 15, 0])
    }

    @Test("The same moment under a 12-hour and a 24-hour locale: 2:45 PM, 14:45")
    func clockStyles() throws {
        var said: Set<Date> = []
        for locale in ["en_US", "en_GB", "de_DE", "zh_Hans_CN", "ja_JP"] {
            let calendar: Calendar = try Self.calendar("America/Los_Angeles", locale: locale)
            let date: Date = try Self.moment(14, 39, in: calendar)
            let morning: Date = try Self.moment(9, 0, in: calendar)
            let quarter: Date = ApproximateClock.quarterHour(date, after: morning, calendar: calendar)
            said.insert(quarter)
            let minute: Int = calendar.component(.hour, from: quarter) * 60 + calendar.component(.minute, from: quarter)
            #expect(ClockText.text(minuteOfDay: minute, language: .en) == "2:45 PM", "\(locale)")
            #expect(ClockText.text(minuteOfDay: minute, language: .zhHans) == "14:45", "\(locale)")
        }
        #expect(said.count == 1, "a locale moves nothing")
    }

    @Test("A quarter hour is the wall clock's own where the zone is not a whole hour from Greenwich", arguments: [
        "Asia/Kolkata", "Asia/Kathmandu", "Australia/Adelaide", "Pacific/Chatham", "America/St_Johns", "UTC",
    ])
    func oddZones(zone: String) throws {
        let calendar: Calendar = try Self.calendar(zone)
        let morning: Date = try Self.moment(9, 0, in: calendar)
        let date: Date = try Self.moment(14, 39, in: calendar)
        #expect(Self.wall(ApproximateClock.quarterHour(date, after: morning, calendar: calendar), calendar) == [3, 14, 45, 0])
    }

    @Test("Through a change of the clocks it is still the next quarter: 1:53 AM is 3:00 AM on the night they go forward")
    func clocksChange() throws {
        let calendar: Calendar = try Self.calendar("America/Los_Angeles")
        let forward: Date = try Self.moment(1, 53, day: 14, month: 3, in: calendar)
        let springNight: Date = try Self.moment(0, 30, day: 14, month: 3, in: calendar)
        let spring: Date = ApproximateClock.quarterHour(forward, after: springNight, calendar: calendar)
        #expect(Self.wall(spring, calendar) == [14, 3, 0, 0] && spring.timeIntervalSince(forward) == 7 * 60)
        // 7 November 2027: 1:53 AM summer time is followed by 1:00 AM standard time.
        let autumnNight: Date = try Self.moment(0, 30, day: 7, month: 11, in: calendar)
        let back: Date = autumnNight.addingTimeInterval(83 * 60)
        let autumn: Date = ApproximateClock.quarterHour(back, after: autumnNight, calendar: calendar)
        #expect(Self.wall(back, calendar) == [7, 1, 53, 0])
        #expect(Self.wall(autumn, calendar) == [7, 1, 0, 0] && autumn.timeIntervalSince(back) == 7 * 60)
    }

    @Test("A stretch's end goes to the nearest five minutes: 10:22 is 10:20, 10:23 is 10:25, and 10:20 said at 10:20 is 10:25")
    func fiveMinutes() throws {
        let calendar: Calendar = try Self.calendar("America/Los_Angeles")
        let cases: [(date: [Int], now: [Int], shown: [Int])] = [
            ([10, 22], [9, 57], [3, 10, 20, 0]), ([10, 23], [9, 58], [3, 10, 25, 0]), ([10, 20], [9, 40], [3, 10, 20, 0]),
            ([10, 20], [10, 20], [3, 10, 25, 0]), ([10, 22], [10, 21], [3, 10, 25, 0]), ([10, 24], [10, 23], [3, 10, 25, 0]),
        ]
        for item in cases {
            let date: Date = try Self.moment(item.date[0], item.date[1], in: calendar)
            let now: Date = try Self.moment(item.now[0], item.now[1], in: calendar)
            let said: Date = ApproximateClock.fiveMinutes(date, after: now, calendar: calendar)
            #expect(Self.wall(said, calendar) == item.shown, "\(item.date) at \(item.now)")
        }
        // A zone three quarters of an hour from Greenwich, and midnight.
        let kathmandu: Calendar = try Self.calendar("Asia/Kathmandu")
        let late: Date = try Self.moment(23, 58, in: kathmandu)
        let evening: Date = try Self.moment(23, 30, in: kathmandu)
        #expect(Self.wall(ApproximateClock.fiveMinutes(late, after: evening, calendar: kathmandu), kathmandu) == [4, 0, 0, 0])
    }

    @Test("Any minute of a day, said at an earlier minute: the same quarter whenever it is said, never before the true time, less than a quarter after it")
    func everyMinute() throws {
        let calendar: Calendar = try Self.calendar("America/Los_Angeles")
        let start: Date = try Self.moment(0, 0, in: calendar)
        for minute in stride(from: 60, to: 1_440, by: 7) {
            let date: Date = start.addingTimeInterval(TimeInterval(minute * 60))
            let shown: Date = start.addingTimeInterval(TimeInterval((minute + 14) / 15 * 15 * 60))
            for lead in [1, 4, 8, 15, 59] {
                let now: Date = date.addingTimeInterval(TimeInterval(-lead * 60))
                let said: Date = ApproximateClock.quarterHour(date, after: now, calendar: calendar)
                #expect(said == shown, "minute \(minute), \(lead) before")
                #expect(said > now && said >= date && said.timeIntervalSince(date) < 900, "minute \(minute), \(lead) before")
            }
        }
    }
}
