import AppPresentation
import Insights
import Testing
import VitalsCore

/// What the page You today says to do with the day, in both languages, and that it promises no more than the engine keeps (D-UI-25 and
/// D-UI-28, 25 December 2026).
struct FigureAgeAdviceTests {

    struct Day: Sendable, CustomTestStringConvertible {
        let level: FigureAgeLevel
        let reason: DailyFigureAge.Reason
        let english: String

        init(_ level: FigureAgeLevel, _ reason: DailyFigureAge.Reason, _ english: String) {
            self.level = level
            self.reason = reason
            self.english = english
        }

        var testDescription: String { "\(level), \(reason)" }
    }

    private static let earlierNight = "Go to bed earlier tonight, and tomorrow you could be yourself again."
    static let days: [Day] = [
        Day(.child, .sleepLength, "A good day for the harder things."),
        Day(.middle, .usual, "Sleep a little longer tonight, and tomorrow you could be the kid."),
        Day(.middle, .travel, "Nothing to do. It starts again once you've settled in."),
        Day(.old, .sleepLength, earlierNight), Day(.old, .nightHeart, earlierNight), Day(.old, .lateBedtime, earlierNight),
        Day(.old, .usual, earlierNight),
        Day(.old, .movement, "Take an easy walk today, and tomorrow you could be yourself again."),
        // Not tomorrow (until later on 25 December 2026 it said so): see `aHardNightLastsAWeek`.
        Day(.old, .strain, "Take it easy today, and go to bed earlier tonight."),
        Day(.old, .unwell, "Rest today. When you're better, take the mark off under “How do you feel?”."),
    ]

    /// Every look has one: the box is never missing where there is a reading (`docs/plans/2026-12-25-coast-and-pages.md`, 4.1).
    @Test("What each day says", arguments: days)
    func words(_ day: Day) {
        let line: CatalogLine = FigureAgeAdvice.make(FigureAgeReadout(level: day.level, reason: day.reason))
        #expect(CatalogText.shared.words(line, .english) == day.english)
        #expect(!CatalogText.shared.words(line, .chinese).contains("["), "in Chinese too")
    }

    /// Home and the page never ask for opposite things: on an easy day a good night is not for the harder things, and the sentence knows
    /// that the night was good.
    @Test("A good night on a day Home keeps easy", arguments: [
        (DayCall.easy(.hardNight), "Take it easy today, even so.", "不过今天还是轻松点。"),
        (.easy(.lowRecovery), "Last night was good, but your week is still low. Take it easy today.", "昨晚歇得好，但这几晚还偏低，今天轻松点。"),
        (.easy(.hardDays), "Two hard days in a row. Take it easy today.", "连着累了两天，今天轻松点。"),
        (.bedEarlier(minutes: 40), "Go to bed 40 min earlier tonight.", "今晚提前 40 分钟上床。"),
    ])
    func aGoodNightOnAnEasyDay(call: DayCall, english: String, chinese: String) {
        let line: CatalogLine = FigureAgeAdvice.make(FigureAgeReadout(level: .child, reason: .sleepLength), call: call)
        #expect(CatalogText.shared.words(line, .english) == english)
        #expect(CatalogText.shared.words(line, .chinese) == chinese)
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
