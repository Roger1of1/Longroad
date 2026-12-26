import AppPresentation
import Foundation
import Insights
import SceneEngine
import Testing
import VitalsCore

/// The page behind the person, state by state (`docs/plans/2026-12-25-coast-and-pages.md`, 4.2). Since the evening of 25 December 2026 the heart
/// is said in words, and only hours asleep, the clock and steps stand as numbers before "See the numbers".
struct YouPageTests {

    private static func at(_ hour: Int, _ minute: Int = 0) -> Date { SceneAnswerTests.at(hour, minute) }

    /// The page of a person who looked like `level` for `reason`, after 5h 50m of sleep and 4,210 steps the day before, or 8 h 20 and 11,340,
    /// in bed at 1:40 AM.
    private static func answer(
        _ level: FigureAgeLevel, _ reason: DailyFigureAge.Reason, mark: UnwellMark? = .off, short: Bool, call: DayCall = .open,
        isEvening: Bool = false
    ) -> PageAnswer {
        YouPage.answer(
            person: .reading(FigureAgeReadout(level: level, reason: reason)), mark: mark,
            sleep: SleepAgainstUsual.make(sleptHours: short ? 5 + 50.0 / 60 : 8 + 20.0 / 60, usualHours: 7.6),
            bedtime: BedtimeAgainstUsual.make(bedtime: at(1, 40), usual: at(23, 30), calendar: SceneAnswerTests.calendar),
            steps: AgainstUsual(value: short ? 4_210 : 11_340, usual: 7_900), call: call, isEvening: isEvening
        )
    }

    struct Day: Sendable, CustomTestStringConvertible {
        let level: FigureAgeLevel
        let reason: DailyFigureAge.Reason
        let words: PageWords
        /// The line under last night's hours on their card in Details.
        let card: String

        init(_ level: FigureAgeLevel, _ reason: DailyFigureAge.Reason, _ headline: String, _ line: String?, _ advice: String, card: String) {
            self.level = level
            self.reason = reason
            words = PageWords(headline, line, advice)
            self.card = card
        }

        var testDescription: String { "\(level), \(reason)" }
    }

    private static let earlier = "Go to bed earlier tonight."
    private static let good = "A good day for a hard workout or a big task."

    static let days: [Day] = [
        Day(.old, .sleepLength, "You slept less. You may feel old today", "5h\u{00A0}50m asleep, usually 7h\u{00A0}36m", earlier, card: "Less than usual"),
        Day(
            .old, .nightHeart, "You rested poorly. You may feel old today",
            "Your heart rested less than usual last night. Stress or a late meal can do that.", "Take it easy today. Eat early and wind down tonight.",
            card: "You rested poorly"
        ),
        Day(
            .old, .lateBedtime, "You went to bed late. You may feel old today", "In bed at 1:40 AM, usually 11:30 PM", earlier,
            card: "You went to bed late"
        ),
        Day(
            .old, .movement, "You moved less yesterday. You may feel old today", "4,210 steps yesterday, usually 7,900",
            "Take an easy walk today.", card: "You moved less yesterday"
        ),
        Day(
            .old, .usual, "A bit worse than usual. You may feel old today", "Your heart, sleep and steps taken together", earlier,
            card: "A bit worse than usual"
        ),
        Day(
            .old, .strain, "A few hard nights. You may feel old today", "You can feel a hard night for up to a week",
            "Take it easy today, and go to bed earlier tonight.", card: "A few hard nights"
        ),
        Day(
            .old, .unwell, "You said you're not feeling well. Rest today", nil, "When you feel better, say so in “How do you feel?”.",
            card: "You said you're not feeling well"
        ),
        Day(.child, .sleepLength, "You slept longer. You may feel like a kid today", "8h\u{00A0}20m asleep, usually 7h\u{00A0}36m", good, card: "More than usual"),
        Day(
            .child, .nightHeart, "You rested well. You may feel like a kid today", "Your heart was calmer than usual while you slept", good,
            card: "You rested well"
        ),
        Day(
            .child, .movement, "You moved more yesterday. You may feel like a kid today", "11,340 steps yesterday, usually 7,900", good,
            card: "You moved more yesterday"
        ),
        Day(
            .child, .usual, "A bit better than usual. You may feel like a kid today", "Your heart, sleep and steps taken together", good,
            card: "A bit better than usual"
        ),
        Day(
            .middle, .travel, "You changed time zones. You look as usual for now", nil, "Nothing to do. It takes a week at most.",
            card: "You changed time zones"
        ),
    ]

    @Test("The reason and the look, the number behind it, and what to do", arguments: days)
    func words(_ day: Day) {
        let answer: PageAnswer = Self.answer(day.level, day.reason, short: day.level == .old)
        #expect(PageWords(answer, .english) == day.words)
        #expect(PageWords.isWholeInChinese(answer))
    }

    /// The headline is the reason and then the look (`SceneAnswer.you`); the card's name says "Last night" and his head shows the look, so the
    /// reason is what is left to say, in the same words.
    @Test("The card in Details: the hours beside the usual on a day about them, else the reason the headline begins with", arguments: days)
    func card(_ day: Day) throws {
        let sleep: SleepAgainstUsual? = SleepAgainstUsual.make(sleptHours: 7.5, usualHours: 7.6)
        let person: FigureAgeReadout.State = .reading(FigureAgeReadout(level: day.level, reason: day.reason))
        let line: CatalogLine = try #require(YouPage.cardLine(person: person, mark: .off, slept: DurationParts.make(hours: 7.5), sleep: sleep))
        let headline: CatalogLine = Self.answer(day.level, day.reason, short: day.level == .old).headline
        #expect(CatalogText.shared.words(line, .english) == day.card)
        guard day.reason != .sleepLength else { return }
        #expect(CatalogText.shared.words(headline, .english).hasPrefix(day.card))
        // The Chinese headline names the night first ("昨晚歇得好"); on the card its name has.
        let chinese: String = CatalogText.shared.words(line, .chinese)
        #expect(CatalogText.shared.words(headline, .chinese).contains(chinese), "\(chinese)")
    }

    /// "9h 30m asleep, About as usual" stood on the card of somebody whose usual night was not known yet, until the night of 25 December 2026.
    @Test("The card on an ordinary day, and before the morning's record: the hours beside the usual, and nothing under hours without one")
    func cardOfHours() {
        func words(_ person: FigureAgeReadout.State, _ slept: Double?, usual: Double? = 7.6) -> String? {
            YouPage.cardLine(
                person: person, mark: nil, slept: slept.flatMap(DurationParts.make(hours:)),
                sleep: SleepAgainstUsual.make(sleptHours: slept, usualHours: usual)
            ).map { CatalogText.shared.words($0, .english) }
        }
        let ordinary: FigureAgeReadout.State = .reading(FigureAgeReadout(level: .middle, reason: .usual))
        for person in [ordinary, .waiting] {
            #expect(words(person, 7.5) == "About as usual" && words(person, 6.9) == "Less than usual" && words(person, 8.4) == "More than usual")
            #expect(words(person, 9.5, usual: nil) == nil)
        }
        #expect(words(ordinary, nil) == "About as usual" && words(.waiting, nil) == nil)
    }

    @Test("An ordinary day: \"as usual\" is said of a night that was, and of no other")
    func ordinaryDays() {
        let person: FigureAgeReadout.State = .reading(FigureAgeReadout(level: .middle, reason: .usual))
        func words(_ slept: Double?) -> PageWords {
            let sleep: SleepAgainstUsual? = SleepAgainstUsual.make(sleptHours: slept, usualHours: 7.6)
            return PageWords(YouPage.answer(person: person, mark: nil, sleep: sleep, bedtime: nil, steps: nil, call: .open, isEvening: false), .english)
        }
        let kid = "Sleep a little longer tonight, and tomorrow you may feel like a kid."
        #expect(words(7.5) == PageWords("You slept as usual. You're your usual self", "7h\u{00A0}30m asleep, usually 7h\u{00A0}36m", kid))
        #expect(words(6.9) == PageWords("You're your usual self today", "6h\u{00A0}54m asleep, usually 7h\u{00A0}36m", kid))
        #expect(words(nil) == PageWords("You're your usual self today", nil, kid))
    }

    /// Recovery says it with the same headline: it is the same night both wait for.
    @Test("No look yet: last night is awaited, and he follows it")
    func waiting() {
        let answer = YouPage.answer(person: .waiting, mark: .off, sleep: nil, bedtime: nil, steps: nil, call: .open, isEvening: false)
        #expect(PageWords(answer, .english) == PageWords(
            "Waiting for last night's sleep", "The person shows how you slept, once it's here.",
            "If you wore your watch to bed, just wait. If not, wear it tonight."
        ))
        #expect(PageWords.isWholeInChinese(answer))
        for language in CatalogText.Language.allCases {
            let recovery: PageAnswer = RecoveryPage.answer(slope: .waiting(.lastNight), percent: nil, call: .open)
            #expect(CatalogText.shared.words(answer.headline, language) == CatalogText.shared.words(recovery.headline, language))
        }
    }

    /// The record weighs a night against 56 days; the usual beside it is the last weeks' mean. On the rare morning they disagree the hours
    /// stay away, and so does a clock that is not late. Steps that disagree, or are not known, leave the words alone.
    @Test("No number that says the opposite of the headline")
    func numbersThatDisagree() {
        #expect(Self.answer(.old, .sleepLength, short: false).line == nil && Self.answer(.child, .sleepLength, short: true).line == nil)
        let person: FigureAgeReadout.State = .reading(FigureAgeReadout(level: .old, reason: .lateBedtime))
        #expect(YouPage.answer(person: person, mark: .off, sleep: nil, bedtime: nil, steps: nil, call: .open, isEvening: false).line == nil)
        let moved: [(FigureAgeLevel, String)] = [(.old, "You walked less than usual yesterday"), (.child, "You walked more than usual yesterday")]
        for (level, words) in moved {
            let person: FigureAgeReadout.State = .reading(FigureAgeReadout(level: level, reason: .movement))
            let opposite = AgainstUsual(value: level == .old ? 9_000 : 5_000, usual: 7_900)
            for steps in [nil, opposite, AgainstUsual(value: 7_900, usual: 7_900), level == .old ? AgainstUsual(value: 1, usual: 7_900) : nil] {
                let answer = YouPage.answer(person: person, mark: .off, sleep: nil, bedtime: nil, steps: steps, call: .open, isEvening: false)
                #expect(PageWords(answer, .english).line == words)
            }
        }
    }

    @Test("On a day Home keeps easy a good night does not ask for a hard workout")
    func homeWins() {
        #expect(PageWords(Self.answer(.child, .sleepLength, short: false, call: .easy(.hardDays)), .english).advice
            == "But you had two hard days in a row, so take it easy today.")
        #expect(PageWords(Self.answer(.child, .sleepLength, short: false, call: .easy(.lowRecovery)), .english).advice
            == "One good night after a hard week. Take it easy today.")
    }

    // MARK: The person's own mark

    private static func card(_ person: FigureAgeReadout.State, _ mark: UnwellMark?) -> String? {
        YouPage.cardLine(
            person: person, mark: mark, slept: DurationParts.make(hours: 8.4), sleep: SleepAgainstUsual.make(sleptHours: 8.4, usualHours: 7.6)
        )
            .map { CatalogText.shared.words($0, .english) }
    }

    /// The day it is set the look still comes from a night before it, and may be any: until the night of 25 December 2026 the page said "A good
    /// day for a hard workout" to somebody who had just said that they were not feeling well.
    @Test("With the mark on the page says so whatever the look is, or before there is one, and how to take it back")
    func markOn() {
        let unwell = PageWords(
            "You said you're not feeling well. Rest today", nil, "When you feel better, say so in “How do you feel?”."
        )
        for day in Self.days {
            let answer = Self.answer(day.level, day.reason, mark: .on, short: day.level == .old, call: .easy(.unwell))
            #expect(PageWords(answer, .english) == unwell, "\(day)")
            #expect(PageWords.isWholeInChinese(answer))
            #expect(Self.card(.reading(FigureAgeReadout(level: day.level, reason: day.reason)), .on) == "You said you're not feeling well")
        }
        let early = YouPage.answer(person: .waiting, mark: .on, sleep: nil, bedtime: nil, steps: nil, call: .easy(.unwell), isEvening: false)
        #expect(PageWords(early, .english) == unwell && Self.card(.waiting, .on) == "You said you're not feeling well")
    }

    /// Last night belonged to the mark and he still looks it; the page must not tell the person what they have just taken back.
    @Test("On the day they say they feel better: that, what they may still feel, and an easy day")
    func markOver() {
        let person: FigureAgeReadout.State = .reading(FigureAgeReadout(level: .old, reason: .unwell))
        let answer = Self.answer(.old, .unwell, mark: .over, short: true, call: .easy(.offDay))
        #expect(PageWords(answer, .english)
            == PageWords("You feel better. You may still feel old today", nil, "Take it easy today, and go to bed earlier tonight."))
        #expect(PageWords(answer, .chinese) == PageWords("你好些了，今天可能还觉得有点老", nil, "今天轻松点，今晚早点睡。"))
        #expect(Self.card(person, .over) == "You said you feel better")
        let evening = Self.answer(.old, .unwell, mark: .over, short: true, call: .easy(.offDay), isEvening: true)
        #expect(PageWords(evening, .english) == PageWords("You feel better. You may still feel old today", nil, Self.earlier))
        // Any other look is about last night again, and so are its words.
        #expect(Self.answer(.child, .sleepLength, mark: .over, short: false) == Self.answer(.child, .sleepLength, short: false))
        #expect(Self.card(.reading(FigureAgeReadout(level: .old, reason: .nightHeart)), .over) == "You rested poorly")
        #expect(Self.card(.waiting, .over) == "More than usual")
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
