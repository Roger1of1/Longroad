import Insights
import SceneEngine
import Testing
import VitalsCore
@testable import AppPresentation

/// The card "Last night" in Details: the hours beside the usual on a day that is about them, the record's reason on every other day.
@Suite("Readouts: the line under last night's hours")
struct NightCardLineTests {

    private static let usual = DurationParts(hours: 7, minutes: 36)

    private static func slept(_ hours: Int, _ minutes: Int) -> SleepAgainstUsual {
        SleepAgainstUsual(slept: DurationParts(hours: hours, minutes: minutes), usual: usual)
    }

    private static func person(_ level: FigureAgeLevel, _ reason: DailyFigureAge.Reason) -> FigureAgeReadout.State {
        .reading(FigureAgeReadout(level: level, reason: reason))
    }

    @Test("Slept less, slept more: less or more than the usual; where the two rules disagree the record's sentence stands")
    func sleepLength() {
        let old = Self.person(.old, .sleepLength)
        let kid = Self.person(.child, .sleepLength)
        #expect(NightCardLine.make(person: old, sleep: Self.slept(5, 50)) == .less(Self.usual))
        #expect(NightCardLine.make(person: kid, sleep: Self.slept(8, 20)) == .more(Self.usual))
        #expect(NightCardLine.make(person: old, sleep: Self.slept(7, 40)) == .reason(FigureAgeReadout(level: .old, reason: .sleepLength)))
        #expect(NightCardLine.make(person: kid, sleep: Self.slept(7, 30)) == .reason(FigureAgeReadout(level: .child, reason: .sleepLength)))
        #expect(NightCardLine.make(person: old, sleep: nil) == .reason(FigureAgeReadout(level: .old, reason: .sleepLength)))
        // Half an hour is "about the usual" on an ordinary day, so here the hours do not stand for "less" or "more" either.
        #expect(NightCardLine.make(person: old, sleep: Self.slept(7, 6)) == .reason(FigureAgeReadout(level: .old, reason: .sleepLength)))
        #expect(NightCardLine.make(person: old, sleep: Self.slept(7, 5)) == .less(Self.usual))
        #expect(NightCardLine.make(person: kid, sleep: Self.slept(8, 6)) == .reason(FigureAgeReadout(level: .child, reason: .sleepLength)))
        #expect(NightCardLine.make(person: kid, sleep: Self.slept(8, 7)) == .more(Self.usual))
    }

    @Test("The usual self: about the usual within half an hour, else less or more")
    func usualSelf() {
        let usual = Self.person(.middle, .usual)
        #expect(NightCardLine.make(person: usual, sleep: Self.slept(7, 30)) == .about(Self.usual))
        #expect(NightCardLine.make(person: usual, sleep: Self.slept(7, 6)) == .about(Self.usual), "thirty minutes are still about it")
        #expect(NightCardLine.make(person: usual, sleep: Self.slept(7, 5)) == .less(Self.usual))
        #expect(NightCardLine.make(person: usual, sleep: Self.slept(8, 7)) == .more(Self.usual))
    }

    @Test("Every other reason keeps its sentence, whatever the hours", arguments: [
        (FigureAgeLevel.old, DailyFigureAge.Reason.nightHeart), (.old, .lateBedtime), (.old, .movement), (.old, .strain), (.old, .unwell),
        (.old, .usual), (.child, .nightHeart), (.child, .movement), (.child, .usual), (.middle, .travel),
    ])
    func otherReasons(level: FigureAgeLevel, reason: DailyFigureAge.Reason) {
        let line = NightCardLine.make(person: Self.person(level, reason), sleep: Self.slept(5, 50))
        #expect(line == .reason(FigureAgeReadout(level: level, reason: reason)))
    }

    @Test("Before the morning's record: the hours beside the usual, or nothing")
    func beforeTheRecord() {
        #expect(NightCardLine.make(person: .waiting, sleep: Self.slept(6, 0)) == .less(Self.usual))
        #expect(NightCardLine.make(person: .waiting, sleep: nil) == nil)
    }
}
