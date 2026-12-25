import AppPresentation
import Insights
import Testing
import VitalsCore

/// What the page You today says to do with the day, in both languages, and that it promises no more than the engine keeps (D-UI-25,
/// 25 December 2026).
struct FigureAgeAdviceTests {

    struct Day: Sendable, CustomTestStringConvertible {
        let level: FigureAgeLevel
        let reason: DailyFigureAge.Reason
        let english: [String]

        init(_ level: FigureAgeLevel, _ reason: DailyFigureAge.Reason, _ english: String...) {
            self.level = level
            self.reason = reason
            self.english = english
        }

        var advice: FigureAgeAdvice? { .make(FigureAgeReadout(level: level, reason: reason)) }
        var testDescription: String { "\(level), \(reason)" }
    }

    static let freshStart = "Tomorrow morning starts fresh."
    static let days: [Day] = [
        Day(.child, .sleepLength, "A good day for the harder things."),
        Day(.middle, .usual),
        Day(.middle, .travel),
        Day(.old, .sleepLength, "An earlier night could change how you look tomorrow.", freshStart),
        Day(.old, .nightHeart, "An earlier night could change how you look tomorrow.", freshStart),
        Day(.old, .lateBedtime, "An earlier night could change how you look tomorrow.", freshStart),
        Day(.old, .movement, "A walk today could change how you look tomorrow.", freshStart),
        Day(.old, .usual, "An earlier night could change how you look tomorrow.", freshStart),
        // Not tomorrow (until later on 25 December 2026 it said so): see `aHardNightLastsAWeek`.
        Day(.old, .strain, "A hard night can show for up to a week."),
        Day(.old, .unwell, "When you're better, take the mark off under “How do you feel?”."),
    ]

    @Test("What each day says, and under it how long it lasts", arguments: days)
    func words(_ day: Day) {
        let lines: [CatalogLine] = [day.advice?.sentence, day.advice?.note].compactMap { $0 }
        #expect(lines.map { CatalogText.shared.words($0, .english) } == day.english)
        #expect(lines.allSatisfy { !CatalogText.shared.words($0, .chinese).contains("[") }, "in Chinese too")
    }

    /// The engine behind the sentence: after one confirmed hard night the person looks old that morning and on the six after it, however
    /// good the nights between; the eighth morning is judged afresh.
    @Test("One hard night draws an old person for a week, and no longer")
    func aHardNightLastsAWeek() {
        let nights: [DailyFigureAge.Night] = (1...9).map { day in DailyFigureAge.Night(day: day, hrvZ: 1.5, cusumIsRed: day == 1) }
        let outcomes: [DailyFigureAge.Outcome] = DailyFigureAge.outcomes(DailyFigureAge.mornings(nights))
        #expect(outcomes.map(\.day) == Array(1...9))
        #expect(outcomes.filter { $0.level == .old && $0.reason == .strain }.map(\.day) == Array(1...7))
    }
}
