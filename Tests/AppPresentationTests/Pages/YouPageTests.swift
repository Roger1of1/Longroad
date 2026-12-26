import AppPresentation
import Foundation
import Insights
import SceneEngine
import Testing
import VitalsCore

/// The page behind the person, state by state (`docs/plans/2026-12-25-coast-and-pages.md`, 4.2). Since the evening of 25 December 2026 the heart
/// and the steps are said in words, and only hours asleep and the clock stand as numbers before "See the numbers".
struct YouPageTests {

    private static func at(_ hour: Int, _ minute: Int = 0) -> Date { SceneAnswerTests.at(hour, minute) }

    /// The page of a person who looked like `level` for `reason`, after 5 h 50 of sleep or 8 h 20, in bed at 1:40 AM.
    private static func answer(_ level: FigureAgeLevel, _ reason: DailyFigureAge.Reason, short: Bool, call: DayCall = .open) -> PageAnswer {
        YouPage.answer(
            person: .reading(FigureAgeReadout(level: level, reason: reason)),
            sleep: SleepAgainstUsual.make(sleptHours: short ? 5 + 50.0 / 60 : 8 + 20.0 / 60, usualHours: 7.6),
            bedtime: BedtimeAgainstUsual.make(bedtime: at(1, 40), usual: at(23, 30), calendar: SceneAnswerTests.calendar), call: call
        )
    }

    struct Day: Sendable, CustomTestStringConvertible {
        let level: FigureAgeLevel
        let reason: DailyFigureAge.Reason
        let words: PageWords

        init(_ level: FigureAgeLevel, _ reason: DailyFigureAge.Reason, _ headline: String, _ line: String?, _ advice: String) {
            self.level = level
            self.reason = reason
            words = PageWords(headline, line, advice)
        }

        var testDescription: String { "\(level), \(reason)" }
    }

    private static let earlier = "Go to bed earlier tonight."
    private static let harder = "A good day for the harder things."

    static let days: [Day] = [
        Day(.old, .sleepLength, "You slept less. You may feel old today", "5 h 50 asleep, usually 7 h 36", earlier),
        Day(.old, .nightHeart, "You rested poorly. You may feel old today", "Your heart was less calm than usual while you slept", earlier),
        Day(.old, .lateBedtime, "You went to bed late. You may feel old today", "In bed at 1:40 AM, usually 11:30 PM", earlier),
        Day(
            .old, .movement, "You moved less yesterday. You may feel old today", "You walked less than usual yesterday",
            "Take an easy walk today."
        ),
        Day(.old, .usual, "A bit worse than usual. You may feel old today", "Your heart, sleep and steps taken together", earlier),
        Day(
            .old, .strain, "A few hard nights. You may feel old today", "A hard night can show for up to a week",
            "Take it easy today, and go to bed earlier tonight."
        ),
        Day(
            .old, .unwell, "You're not feeling well. Rest today", nil,
            "Rest today. When you're better, take the mark off under “How do you feel?”."
        ),
        Day(.child, .sleepLength, "You slept longer. You may feel like a kid today", "8 h 20 asleep, usually 7 h 36", harder),
        Day(.child, .nightHeart, "You rested well. You may feel like a kid today", "Your heart was calmer than usual while you slept", harder),
        Day(.child, .movement, "You moved more yesterday. You may feel like a kid today", "You walked more than usual yesterday", harder),
        Day(.child, .usual, "A bit better than usual. You may feel like a kid today", "Your heart, sleep and steps taken together", harder),
        Day(
            .middle, .travel, "You're traveling, so today isn't compared", nil, "Nothing to do. It starts again once you've settled in."
        ),
    ]

    @Test("The reason and the look, the number behind it, and what to do", arguments: days)
    func words(_ day: Day) {
        let answer: PageAnswer = Self.answer(day.level, day.reason, short: day.level == .old)
        #expect(PageWords(answer, .english) == day.words)
        #expect(PageWords.isWholeInChinese(answer))
    }

    @Test("An ordinary day: \"as usual\" is said of a night that was, and of no other")
    func ordinaryDays() {
        let person: FigureAgeReadout.State = .reading(FigureAgeReadout(level: .middle, reason: .usual))
        func words(_ slept: Double?) -> PageWords {
            let sleep: SleepAgainstUsual? = SleepAgainstUsual.make(sleptHours: slept, usualHours: 7.6)
            return PageWords(YouPage.answer(person: person, sleep: sleep, bedtime: nil, call: .open), .english)
        }
        let kid = "Sleep a little longer tonight, and tomorrow you could be the kid."
        #expect(words(7.5) == PageWords("You slept as usual. You're your usual self", "7 h 30 asleep, usually 7 h 36", kid))
        #expect(words(6.9) == PageWords("You're your usual self today", "6 h 54 asleep, usually 7 h 36", kid))
        #expect(words(nil) == PageWords("You're your usual self today", nil, kid))
    }

    /// Recovery says it with the same headline: it is the same night both wait for.
    @Test("No look yet: last night is awaited, and he follows it")
    func waiting() {
        let answer = YouPage.answer(person: .waiting, sleep: nil, bedtime: nil, call: .open)
        #expect(PageWords(answer, .english) == PageWords(
            "Last night isn't in yet", "How you look follows last night.",
            "Nothing to do. It fills in by itself once last night's sleep is here."
        ))
        #expect(PageWords.isWholeInChinese(answer))
        for language in CatalogText.Language.allCases {
            let recovery: PageAnswer = RecoveryPage.answer(slope: .waiting(.lastNight), percent: nil, call: .open)
            #expect(CatalogText.shared.words(answer.headline, language) == CatalogText.shared.words(recovery.headline, language))
        }
    }

    /// The record weighs a night against 56 days; the usual beside it is the last weeks' mean. On the rare morning they disagree the hours
    /// stay away, and so does a clock that is not late.
    @Test("No number that says the opposite of the headline")
    func numbersThatDisagree() {
        #expect(Self.answer(.old, .sleepLength, short: false).line == nil && Self.answer(.child, .sleepLength, short: true).line == nil)
        let person: FigureAgeReadout.State = .reading(FigureAgeReadout(level: .old, reason: .lateBedtime))
        #expect(YouPage.answer(person: person, sleep: nil, bedtime: nil, call: .open).line == nil)
    }

    @Test("On a day Home keeps easy a good night does not ask for the harder things")
    func homeWins() {
        #expect(PageWords(Self.answer(.child, .sleepLength, short: false, call: .easy(.hardDays)), .english).advice
            == "Two hard days in a row. Take it easy today.")
        #expect(PageWords(Self.answer(.child, .sleepLength, short: false, call: .easy(.lowRecovery)), .english).advice
            == "Last night was good, but your week is still low. Take it easy today.")
    }

    @Test("The two clocks of a late night, across midnight, and none where the night was not late")
    func bedtimes() {
        func make(_ bedtime: Date?, _ usual: Date?) -> BedtimeAgainstUsual? {
            BedtimeAgainstUsual.make(bedtime: bedtime, usual: usual, calendar: SceneAnswerTests.calendar)
        }
        #expect(make(Self.at(0, 40), Self.at(23, 30)) != nil && make(Self.at(23, 50), Self.at(22, 30)) != nil)
        #expect(make(Self.at(23, 50), Self.at(23, 30)) == nil, "twenty minutes are as usual")
        #expect(make(Self.at(23, 10), Self.at(0, 30)) == nil, "earlier than usual")
        #expect(make(nil, Self.at(23, 30)) == nil && make(Self.at(1), nil) == nil)
    }

    // MARK: The week's bars

    /// The evening `back` nights before last night's.
    private static func evening(_ back: Int) -> LocalDay { ReadoutFixtures.today.adding(days: -1 - back) }

    private static func week(_ levels: [FigureAgeLevel?], reason: DailyFigureAge.Reason = .sleepLength) -> [FigureAgePage.Day] {
        levels.indices.map { index in
            let recorded: FigureAgeReadout? = levels[index].map { FigureAgeReadout(level: $0, reason: $0 == .middle ? .usual : reason) }
            return FigureAgePage.Day(day: evening(levels.count - 1 - index), recorded: recorded, isToday: index == levels.count - 1)
        }
    }

    private static func sleep(_ hours: [Double?], usual: Double? = 7.6) -> MetricSeries {
        let points: [SeriesPoint] = hours.indices.map { index in
            SeriesPoint(
                day: evening(hours.count - 1 - index), value: hours[index], rolling7: nil, lnValue: nil, band: nil, uncertainty: nil, outlier: nil,
                excludedFromBaseline: false, source: nil, deviceEpoch: 0, annotationIDs: []
            )
        }
        return MetricSeries(
            metric: .sleepDuration, style: MetricStyleCatalog.style(for: .sleepDuration), days: evening(34)...evening(0), points: points, annotations: [],
            summary: SeriesSummary(
                latestWeekMean: nil, previousFourWeekMean: usual, change: nil, verdict: .insufficientData, validDays: hours.count, coverage: 1
            )
        )
    }

    @Test("Seven bars at one scale, counted from four hours up, each under the person of that morning")
    func bars() {
        let hours: [Double?] = [7.6, 8.4, 5.5, 7.2, 7.8, 7.5, 5 + 50.0 / 60]
        let days: [FigureAgePage.Day] = Self.week([.middle, .child, .old, .middle, .middle, .middle, .old])
        let bars = NightBars.make(week: days, sleep: Self.sleep([9.9, 9.9] + hours))
        #expect(bars.nights.map(\.day) == days)
        #expect(bars.nights.map { $0.height.map { ($0 * 10).rounded() / 10 } } == [45, 55, 18.8, 40, 47.5, 43.8, 22.9])
        #expect(bars.usual == DurationParts(hours: 7, minutes: 36) && bars.usualHeight.map { ($0 * 10).rounded() / 10 } == 45)
    }

    @Test("What a bar says when it is touched: its hours beside the usual, or its hours and what else made the day")
    func tellings() {
        let hours: [Double?] = [7.6, 8.4, 5.5, 6.9, 7.8]
        let bars = NightBars.make(week: Self.week([.middle, .child, .old, .middle, .old]), sleep: Self.sleep(hours))
        #expect(bars.nights.map(\.telling) == [
            .asUsual(DurationParts(hours: 7, minutes: 36)), .more(DurationParts(hours: 8, minutes: 24)), .less(DurationParts(hours: 5, minutes: 30)),
            // An ordinary day after a night 42 minutes short: his usual self, and the hours stand beside it.
            .reason(DurationParts(hours: 6, minutes: 54)),
            // The record says "slept less" and the hours do not: only the hours are said, never "less".
            .reason(DurationParts(hours: 7, minutes: 48)),
        ])
        let heart = NightBars.make(week: Self.week([.old, .child], reason: .nightHeart), sleep: Self.sleep([5.5, 8.5]))
        #expect(heart.nights.map(\.telling) == [.reason(DurationParts(hours: 5, minutes: 30)), .reason(DurationParts(hours: 8, minutes: 30))])
    }

    @Test("A night without a record has no bar, and the person stands there only where the morning has a look")
    func missingNights() {
        let days: [FigureAgePage.Day] = Self.week([.middle, nil, .old, nil, .middle, .middle, .middle])
        let bars = NightBars.make(week: days, sleep: Self.sleep([7.6, nil, nil, 7.2, 7.8, 7.5, 7.4]))
        #expect(bars.nights.map { $0.height == nil } == [false, true, true, false, false, false, false])
        #expect(bars.nights[1].telling == .nothing && bars.nights[2].telling == .reason(nil))
        #expect(bars.nights[3].telling == .hours(DurationParts(hours: 7, minutes: 12)) && bars.nights[3].day.level == nil)
    }

    @Test("A very short night keeps a stub; in the first weeks there is no dashed line; without hours no bar at all")
    func edges() {
        #expect([0.5, 4, 4.4, 4.5, 9].map(NightBars.height(hours:)) == [6, 6, 6, 6.25, 62.5])
        let noUsual = NightBars.make(week: Self.week([.old]), sleep: Self.sleep([7], usual: nil))
        #expect(noUsual.usual == nil && noUsual.usualHeight == nil && noUsual.nights.first?.telling == .reason(DurationParts(hours: 7, minutes: 0)))
        for sleep in [nil, Self.sleep([nil, nil])] {
            let bars = NightBars.make(week: Self.week([.old]), sleep: sleep)
            #expect(bars.nights.map(\.height) == [nil] && bars.usual == nil && bars.nights.first?.telling == .reason(nil))
        }
    }
}
