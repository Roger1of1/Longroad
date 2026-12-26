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

    private static let earlierNight = "Go to bed earlier tonight."
    static let days: [Day] = [
        Day(.child, .sleepLength, "A good day for a hard workout or a big task."),
        Day(.middle, .usual, "Sleep a little longer tonight, and tomorrow you may feel like a kid."),
        Day(.middle, .travel, "Nothing to do. It takes a week at most."),
        Day(.old, .sleepLength, earlierNight), Day(.old, .lateBedtime, earlierNight),
        Day(.old, .nightHeart, "Take it easy today. Eat early and wind down tonight."),
        Day(.old, .usual, earlierNight),
        Day(.old, .movement, "Take an easy walk today."),
        // Not tomorrow (until later on 25 December 2026 it said so): see `aHardNightLastsAWeek`.
        Day(.old, .strain, "Take it easy today, and go to bed earlier tonight."),
        Day(.old, .unwell, "When you feel better, say so in “How do you feel?”."),
    ]

    /// Every look has one: the box is never missing where there is a reading (`docs/plans/2026-12-25-coast-and-pages.md`, 4.1).
    @Test("What each day says", arguments: days)
    func words(_ day: Day) {
        let line: CatalogLine = FigureAgeAdvice.make(FigureAgeReadout(level: day.level, reason: day.reason), call: .open, isEvening: false)
        #expect(CatalogText.shared.words(line, .english) == day.english)
        #expect(!CatalogText.shared.words(line, .chinese).contains("["), "in Chinese too")
    }

    // MARK: The evening

    /// "Take an easy walk today." stood on the page at nine in the evening, and "Eat early" after dinner, until the night of 25 December 2026.
    @Test("From eight in the evening an old look asks for nothing that is over: a walk tomorrow, else an earlier night", arguments: days)
    func evenings(_ day: Day) {
        let today = FigureAgeReadout(level: day.level, reason: day.reason)
        let line: CatalogLine = FigureAgeAdvice.make(today, call: .evening, isEvening: true)
        let expected: String = switch (day.level, day.reason) {
        case (.child, _): "Go to bed on time tonight to keep it that way."
        case (.middle, _), (.old, .unwell): day.english
        case (.old, .movement): "Take an easy walk tomorrow."
        case (.old, _): Self.earlierNight
        }
        #expect(CatalogText.shared.words(line, .english) == expected)
        #expect(!CatalogText.shared.words(line, .chinese).contains("今天"), "not one of them asks for anything today")
    }

    @Test("Home's hour for bed is every look's", arguments: days.filter { $0.reason != .unwell }, [
        DayCall.bed(by: SceneAnswerTests.at(22, 45)), .bedNow(after: SceneAnswerTests.at(22, 45)), .bedEarlier(minutes: 40),
    ])
    func bedtimes(_ day: Day, call: DayCall) {
        #expect(FigureAgeAdvice.make(FigureAgeReadout(level: day.level, reason: day.reason), call: call, isEvening: true) == call.sentence)
    }

    /// Home and the page never ask for opposite things: on an easy day a good night is not for the harder things, and the sentence knows
    /// that the night was good.
    @Test("A good night on a day Home keeps easy", arguments: [
        (DayCall.easy(.hardNight), "But your body still needs rest, so take it easy today.", "不过身体还需要休息，今天轻松点。"),
        (.easy(.lowRecovery), "One good night after a hard week. Take it easy today.", "昨晚歇得好，但这一周都累，今天还是轻松点。"),
        (.easy(.hardDays), "But you had two hard days in a row, so take it easy today.", "不过连着累了两天，今天轻松点。"),
    ])
    func aGoodNightOnAnEasyDay(call: DayCall, english: String, chinese: String) {
        let line: CatalogLine = FigureAgeAdvice.make(FigureAgeReadout(level: .child, reason: .sleepLength), call: call, isEvening: false)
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
