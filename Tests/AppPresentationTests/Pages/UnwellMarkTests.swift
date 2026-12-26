import AppPresentation
import Foundation
import Testing
import VitalsCore

/// The person's own mark "not feeling well" as the pages take it, and the day it ends on (`UnwellMark`). A night is counted by the day it begins
/// on: the night that decides tomorrow's look is tonight's.
struct UnwellMarkTests {

    private static let calendar = SceneAnswerTests.calendar

    /// `hour` o'clock on the day `back` days before 9 October 2026.
    private static func at(_ hour: Int, back: Int = 0) throws -> Date {
        try #require(calendar.date(byAdding: .day, value: -back, to: SceneAnswerTests.at(hour)))
    }

    private static func day(back: Int) throws -> Date { calendar.startOfDay(for: try at(12, back: back)) }

    private static func mark(from first: Int, to last: Int? = nil, source: UserStateSource = .userTag, id: String = "state.1") throws -> UserStateTag {
        UserStateTag(
            id: id, kind: .feelingUnwell, firstDay: try day(back: first), lastDay: try last.map { try day(back: $0) }, createdAt: try at(9, back: first),
            source: source
        )
    }

    private static func state(_ marks: [UserStateTag]) throws -> UnwellMark {
        UnwellMark.make(marks, at: try at(10), calendar: calendar)
    }

    @Test("On from the day it is set until it is taken back, or for its fourteen days")
    func on() throws {
        #expect(try Self.state([Self.mark(from: 0)]) == .on && Self.state([Self.mark(from: 13)]) == .on)
        #expect(try Self.state([Self.mark(from: 14)]) == .off, "run out by itself: the person never said that they feel better")
        #expect(try Self.state([]) == .off)
        #expect(try Self.state([Self.mark(from: 5, to: 1), Self.mark(from: 0, id: "state.2")]) == .on, "unwell again")
        #expect(try UnwellMark.current([Self.mark(from: 5, to: 1), Self.mark(from: 0, id: "state.2")], at: Self.at(10), calendar: Self.calendar)?.id
            == "state.2")
    }

    /// Its last day is today only where an earlier build ended it.
    @Test("Over on the day the person says so, and no longer")
    func over() throws {
        #expect(try Self.state([Self.mark(from: 3, to: 1)]) == .over && Self.state([Self.mark(from: 3, to: 0)]) == .over)
        #expect(try Self.state([Self.mark(from: 3, to: 2)]) == .off)
    }

    @Test("A sick day in an imported journal is not the person's own mark")
    func journal() throws {
        #expect(try Self.state([Self.mark(from: 1, to: 0, source: .importedJournal)]) == .off)
        #expect(try Self.state([Self.mark(from: 0, source: .importedJournal)]) == .off)
    }

    @Test("\"I feel better\" ends it on the day before: last night still counts, tonight does not", arguments: [7, 23, 1])
    func better(hour: Int) throws {
        let mark: UserStateTag = try Self.mark(from: 3)
        let now: Date = try Self.at(hour)
        let ended: UserStateTag = mark.ending(on: try #require(UnwellMark.lastDay(of: mark, betterOn: now, calendar: Self.calendar)))
        #expect(ended.lastDay == (try Self.day(back: 1)))
        #expect(ended.covers(try Self.day(back: 1), today: try Self.day(back: 0), calendar: Self.calendar))
        #expect(!ended.covers(try Self.day(back: 0), today: try Self.day(back: 0), calendar: Self.calendar))
        #expect(UnwellMark.make([ended], at: now, calendar: Self.calendar) == .over)
    }

    @Test("Set and taken back on the same day nothing is left of it; set yesterday, one night is")
    func sameDay() throws {
        #expect(try UnwellMark.lastDay(of: Self.mark(from: 0), betterOn: Self.at(23), calendar: Self.calendar) == nil)
        #expect(try UnwellMark.lastDay(of: Self.mark(from: 1), betterOn: Self.at(1), calendar: Self.calendar) == Self.day(back: 1))
    }

    /// Set on Thursday in London, taken back on Friday in Shanghai, where that Thursday began eight hours earlier.
    @Test("The days are the calendar's, also after a flight")
    func otherZone() throws {
        var shanghai = Self.calendar
        shanghai.timeZone = try #require(TimeZone(secondsFromGMT: 8 * 3_600))
        let mark: UserStateTag = try Self.mark(from: 1)
        let lastDay: Date = try #require(UnwellMark.lastDay(of: mark, betterOn: try Self.at(10), calendar: shanghai))
        #expect(mark.ending(on: lastDay).lastDay == mark.firstDay)
    }
}
