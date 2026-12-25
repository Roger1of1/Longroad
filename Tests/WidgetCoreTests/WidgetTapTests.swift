import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import WidgetCore

/// Which answer a touch gives (25 December 2026, D-UI-25; `WidgetTap`): the round of answers, when it starts again, what a second
/// touch does, and what is stored.
@Suite("The touch on the Home Screen widget")
struct WidgetTapTests {

    private static let calendar = Fixture.calendar
    private static let start = Fixture.at(hour: 10)

    /// The state after touches at these seconds after `start`, each on the control the timeline then shows.
    private static func touched(_ seconds: [TimeInterval], size: String = "small") -> WidgetTap? {
        var tap: WidgetTap?
        for second in seconds {
            let now: Date = start.addingTimeInterval(second)
            let turn: Int = WidgetTap.next(after: tap, at: now, size: size, calendar: calendar)
            tap = WidgetTap.touched(tap, turn: turn, size: size, at: now, calendar: calendar) ?? tap
        }
        return tap
    }

    @Test("The first touch gives the first answer, each later one the next")
    func theRound() {
        #expect(WidgetTap.next(after: nil, at: Self.start, size: "small", calendar: Self.calendar) == 1)
        #expect(Self.touched([0])?.count == 1)
        #expect(Self.touched([0, 11])?.count == 2)
        #expect(Self.touched([0, 11, 30, 600])?.count == 4, "round and round: the reader takes it modulo the answers there are")
    }

    @Test("An answer stands ten seconds, on its own size and day; a second touch while it stands changes nothing")
    func anAnswerStands() throws {
        let tap = try #require(Self.touched([0]))
        func standing(_ seconds: TimeInterval, size: String = "small") -> Int? {
            tap.standing(at: Self.start.addingTimeInterval(seconds), size: size, calendar: Self.calendar)
        }
        #expect(standing(0) == 1 && standing(9.9) == 1)
        #expect(standing(10) == nil)
        #expect(standing(5, size: "medium") == nil, "the other widget keeps its line")
        #expect(standing(-1) == nil, "the phone's clock was set back")
        for second in [0.3, 2, 9.9] {
            let again = WidgetTap.touched(tap, turn: 1, size: "small", at: Self.start.addingTimeInterval(second), calendar: Self.calendar)
            #expect(again == nil, "\(second) s after the first touch")
        }
        #expect(Self.touched([0, 0.3, 2, 9.9]) == tap)
    }

    @Test("A round starts again from the first answer after thirty minutes, on a new day and on the other size")
    func theRoundStartsAgain() {
        func next(_ tap: WidgetTap?, at date: Date, size: String = "small") -> Int {
            WidgetTap.next(after: tap, at: date, size: size, calendar: Self.calendar)
        }
        let tap = Self.touched([0, 11])
        let last = Self.start.addingTimeInterval(11)
        #expect(next(tap, at: last.addingTimeInterval(1_799)) == 3)
        #expect(next(tap, at: last.addingTimeInterval(1_800)) == 1)
        #expect(next(tap, at: last.addingTimeInterval(60), size: "medium") == 1)
        #expect(next(tap, at: Self.start.addingTimeInterval(-60)) == 1, "the phone's clock was set back")
        // The day ends at 04:00, not at midnight.
        let night = Fixture.at(hour: 23.9)
        let late = WidgetTap.touched(nil, turn: 1, size: "small", at: night, calendar: Self.calendar)
        #expect(late?.day == "2026-03-01")
        #expect(next(late, at: Fixture.at(day: 1, hour: 0.1)) == 2, "past midnight is still the same day")
        let beforeFour = WidgetTap.touched(nil, turn: 1, size: "small", at: Fixture.at(day: 1, hour: 3.9), calendar: Self.calendar)
        #expect(beforeFour?.day == "2026-03-01")
        #expect(next(beforeFour, at: Fixture.at(day: 1, hour: 4.1)) == 1)
    }

    @Test("The touch gives the answer its control promised, however late the entry was drawn")
    func thePromise() {
        // The control of an entry drawn before the thirty minutes were over, touched after them.
        let tap = Self.touched([0, 11])
        let now = Self.start.addingTimeInterval(11 + 1_805)
        let after = WidgetTap.touched(tap, turn: 3, size: "small", at: now, calendar: Self.calendar)
        #expect(after?.count == 3 && after?.at == now)
        #expect(WidgetTap.touched(nil, turn: 0, size: "small", at: now, calendar: Self.calendar)?.count == 1, "a number of no answer")
    }

    @Test("The hint goes after three answered touches, whatever the size or the day, and stays away")
    func theHint() {
        #expect(WidgetTap.teaches(nil))
        #expect(WidgetTap.teaches(Self.touched([0])) && WidgetTap.teaches(Self.touched([0, 11])))
        #expect(WidgetTap.teaches(Self.touched([0, 1, 2, 3])), "touches that changed nothing teach nothing")
        let learned = Self.touched([0, 11, 5_000])
        #expect(!WidgetTap.teaches(learned) && learned?.count == 1)
        let nextDay = WidgetTap.touched(learned, turn: 1, size: "medium", at: Fixture.at(day: 1, hour: 9), calendar: Self.calendar)
        #expect(nextDay?.day == "2026-03-02" && nextDay?.count == 1 && nextDay?.taught == 3 && !WidgetTap.teaches(nextDay))
    }

    @Test("What the App Group keeps: the keys and units of version one, read back exactly")
    func theStoredValue() throws {
        let tap = WidgetTap(day: "2026-12-25", size: "small", count: 2, at: Date(timeIntervalSince1970: 1_798_200_000.25), taught: 2)
        let data = try #require(tap.encoded())
        #expect(String(decoding: data, as: UTF8.self) == #"{"at":1798200000.25,"count":2,"day":"2026-12-25","size":"small","taught":2}"#)
        #expect(WidgetTap.decoded(data) == tap)
        let defaults = Fixture.makeDefaults()
        #expect(WidgetTap.stored(in: defaults) == nil)
        WidgetTap.touch(turn: 1, size: "small", at: Self.start, calendar: Self.calendar, in: defaults)
        #expect(WidgetTap.stored(in: defaults) == Self.touched([0]))
        #expect(defaults.data(forKey: "widget.tap") != nil)
        WidgetTap.touch(turn: 1, size: "small", at: Self.start.addingTimeInterval(1), calendar: Self.calendar, in: defaults)
        #expect(WidgetTap.stored(in: defaults) == Self.touched([0]), "a second quick touch writes nothing")
    }

    @Test("A stored value that cannot be read counts as none, and the next touch replaces it")
    func aBrokenValue() {
        for broken in ["", "not json", "{}", #"{"at":"noon","count":2,"day":"2026-03-01","size":"small","taught":1}"#, "[1]"] {
            let defaults = Fixture.makeDefaults()
            defaults.set(Data(broken.utf8), forKey: WidgetCoreConstants.Defaults.tapKey)
            #expect(WidgetTap.stored(in: defaults) == nil, "\(broken)")
            WidgetTap.touch(turn: 1, size: "small", at: Self.start, calendar: Self.calendar, in: defaults)
            #expect(WidgetTap.stored(in: defaults) == Self.touched([0]), "\(broken)")
        }
        let defaults = Fixture.makeDefaults()
        defaults.set("a string", forKey: WidgetCoreConstants.Defaults.tapKey)
        #expect(WidgetTap.stored(in: defaults) == nil)
    }
}
