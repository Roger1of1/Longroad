import Foundation
import Insights
import SceneEngine
import VitalsCore

/// What the scene Home says when a part of its picture, or that part's cell in the key row, is touched (D-UI-25, 25 December 2026;
/// `docs/plans/2026-12-24-clear-first-minute.md`, sections 3.4 and 3.10 b; the words of `docs/plans/2026-12-25-coast-and-pages.md`, 4.2). The
/// answer stands in the headline's place and says what is drawn and what it means in one breath ("Uphill: your body needs more rest");
/// under it, in pen, the fact behind it, which opens the page. The page begins with the same words and the same fact (`RecoveryPage`,
/// `EnergyPage`, `YouPage`).
///
/// Pure: from the readouts Home already has, so an answer can never say something else than the picture shows. A part that still
/// waits for last night says so; it never gives yesterday's reading.
public struct SceneAnswer: Sendable, Equatable {
    /// The part that answers.
    public let part: ScenePart
    /// The answer, in the headline's place.
    public let sentence: CatalogLine
    /// What the person said about their energy, where that is another word than the sky's, or the sky has none; nil otherwise. Smaller,
    /// under the answer.
    public let said: CatalogLine?
    /// The fact behind the answer; nil where none is at hand. Whole or not at all.
    public let fact: CatalogLine?

    public init(part: ScenePart, sentence: CatalogLine, said: CatalogLine? = nil, fact: CatalogLine? = nil) {
        self.part = part
        self.sentence = sentence
        self.said = said
        self.fact = fact
    }

    /// The pen line under the answer, which opens the page: the fact, or "See why" where there is none.
    public var link: CatalogLine {
        fact ?? CatalogLine("scene.answer.why")
    }
}

// MARK: - The sky

extension SceneAnswer {

    /// The sky: how much energy, and until about when (to the quarter hour, `ApproximateClock`); its fact is what comes next.
    /// `spirit` is where the person's own answer is kept, while it lives: the only reading there is on a morning without a forecast.
    public static func sky(_ sky: WeatherReadout.State, spirit: SpiritReadout.State, at now: Date, calendar: Calendar) -> SceneAnswer {
        guard case .forecast(let forecast) = sky else {
            return SceneAnswer(part: .sky, sentence: CatalogLine("scene.answer.sky.waiting"), said: said(spirit, sky: nil))
        }
        let said: CatalogLine? = said(spirit, sky: EnergyWord(forecast.current))
        switch forecast.title {
        case .restOfDay(let weather):
            return SceneAnswer(part: .sky, sentence: restOfDay(EnergyWord(weather)), said: said)
        case .until(let weather, let end):
            let shown: Date = ApproximateClock.quarterHour(end, after: now, calendar: calendar)
            let next: CatalogLine? = forecast.next.first.map { span in
                // After the first time, never at it: two changes within one quarter hour would read as none.
                let nextEnd: Date? = span.end.map { ApproximateClock.quarterHour($0, after: shown, calendar: calendar) }
                return then(EnergyWord(span.weather), until: nextEnd)
            }
            return SceneAnswer(part: .sky, sentence: until(EnergyWord(weather), shown), said: said, fact: next)
        }
    }

    private static func until(_ energy: EnergyWord, _ end: Date) -> CatalogLine {
        let key: String = switch energy {
        case .high: "scene.answer.sky.until.high \(CatalogLine.text)"
        case .medium: "scene.answer.sky.until.medium \(CatalogLine.text)"
        case .low: "scene.answer.sky.until.low \(CatalogLine.text)"
        }
        return CatalogLine(key, .time(end))
    }

    private static func restOfDay(_ energy: EnergyWord) -> CatalogLine {
        let key: String = switch energy {
        case .high: "scene.answer.sky.rest.high"
        case .medium: "scene.answer.sky.rest.medium"
        case .low: "scene.answer.sky.rest.low"
        }
        return CatalogLine(key)
    }

    /// What the sky turns to next, until `end`, or for the rest of the day (nil).
    private static func then(_ energy: EnergyWord, until end: Date?) -> CatalogLine {
        guard let end else {
            let key: String = switch energy {
            case .high: "scene.answer.then.rest.high"
            case .medium: "scene.answer.then.rest.medium"
            case .low: "scene.answer.then.rest.low"
            }
            return CatalogLine(key)
        }
        let key: String = switch energy {
        case .high: "scene.answer.then.until.high \(CatalogLine.text)"
        case .medium: "scene.answer.then.until.medium \(CatalogLine.text)"
        case .low: "scene.answer.then.until.low \(CatalogLine.text)"
        }
        return CatalogLine(key, .time(end))
    }

    /// The person's own answer, where it is alive and says another word than the sky (nil: the sky has none): the word they chose,
    /// not the one a day of strain draws him at.
    private static func said(_ spirit: SpiritReadout.State, sky: EnergyWord?) -> CatalogLine? {
        guard case .reading(let reading) = spirit, case .reported(let value?, let observedAt?) = reading.source,
              let own = SpiritBand(energy: value).map(EnergyWord.init), own != sky else { return nil }
        let key: String = switch own {
        case .high: "scene.answer.said.high \(CatalogLine.text)"
        case .medium: "scene.answer.said.medium \(CatalogLine.text)"
        case .low: "scene.answer.said.low \(CatalogLine.text)"
        }
        return CatalogLine(key, .time(observedAt))
    }
}

// MARK: - The hill

extension SceneAnswer {

    /// How many nights the slope averages (`ReadinessSummary.rolling7LnRMSSD`).
    static let hillNights: Int = InsightsConstants.Series.rolling7Days

    /// The hill: how the last week's nights recovered the person; its fact is how far those nights stand from the person's usual
    /// (`percent`: `ReadinessSummary.percentOffUsual`, -12 is 12% below it; nil where it is not known).
    public static func hill(_ slope: SlopeReadout.State, percent: Int?) -> SceneAnswer {
        switch slope {
        case .reading(let reading):
            let key: String = switch reading.tier {
            case .go: "scene.answer.hill.good"
            case .steady: "scene.answer.hill.normal"
            case .care: "scene.answer.hill.low"
            case .recover: "scene.answer.hill.veryLow"
            }
            return SceneAnswer(part: .hill, sentence: CatalogLine(key), fact: week(reading, percent: percent) ?? heartbeat)
        case .waiting(let wait):
            let key: String = switch wait.kind {
            case .waiting: "scene.answer.hill.waiting"
            case .learning: "scene.answer.hill.learning"
            case .noReading: "scene.answer.hill.none"
            }
            return SceneAnswer(part: .hill, sentence: CatalogLine(key))
        }
    }

    /// What the hill reads, where its number would say something else than the hill.
    static let heartbeat = CatalogLine("scene.answer.fact.heart \(CatalogLine.number)", .count(hillNights))

    /// "Recovery 12% below your usual, last 7 nights", where the number says what the hill says; nil where it does not. A hill can be held
    /// for some days, or be steep because of one bad night, while the week is back at its usual. On a flat road a number inside the usual
    /// range still says "normal", and stands.
    static func week(_ reading: SlopeReadout, percent: Int?) -> CatalogLine? {
        guard let percent else { return nil }
        let nights: CatalogLine.Value = .count(hillNights)
        let leastPercent: Int = ReadinessSummary.leastPercentOffUsual
        let isUsual: Bool = abs(percent) < leastPercent
        let bearsOut: Bool = switch reading.tier {
        case .go: percent >= leastPercent
        case .steady: isUsual || reading.bandWord == .within
        case .care, .recover: percent <= -leastPercent
        }
        guard bearsOut else { return nil }
        if isUsual { return CatalogLine("scene.answer.fact.week.usual \(CatalogLine.number)", nights) }
        let key: String = percent < 0
            ? "scene.answer.fact.week.below \(CatalogLine.number) \(CatalogLine.number)"
            : "scene.answer.fact.week.above \(CatalogLine.number) \(CatalogLine.number)"
        return CatalogLine(key, .count(abs(percent)), nights)
    }
}

// MARK: - The person

extension SceneAnswer {

    /// The person: today against the person's own usual, with the reason the morning's record gives. Its fact is last night's
    /// sleep beside the usual, on the days that are about sleep, or about nothing in particular.
    public static func you(_ age: FigureAgeReadout.State, sleep: SleepAgainstUsual?) -> SceneAnswer {
        guard case .reading(let today) = age else {
            return SceneAnswer(part: .you, sentence: CatalogLine("scene.answer.you.waiting"))
        }
        let key: String = switch (today.level, today.shownReason) {
        case (.child, .sleepLength): "scene.answer.you.child.sleptMore"
        case (.child, .nightHeart): "scene.answer.you.child.nightHeart"
        case (.child, .movement): "scene.answer.you.child.movedMore"
        case (.child, _): "scene.answer.you.child"
        case (.middle, .travel): "scene.answer.you.travelling"
        // "As usual" is said of the night only where its length was: the look comes from the heart and the steps too.
        case (.middle, _) where sleep?.isAsUsual == true: "scene.answer.you.usual.slept"
        case (.middle, _): "scene.answer.you.usual"
        case (.old, .sleepLength): "scene.answer.you.old.sleptLess"
        case (.old, .nightHeart): "scene.answer.you.old.nightHeart"
        case (.old, .lateBedtime): "scene.answer.you.old.lateToBed"
        case (.old, .movement): "scene.answer.you.old.movedLess"
        case (.old, .strain): "scene.answer.you.old.hardNights"
        case (.old, .unwell): "scene.answer.you.old.unwell"
        case (.old, _): "scene.answer.you.old"
        }
        return SceneAnswer(part: .you, sentence: CatalogLine(key), fact: slept(today, sleep))
    }

    /// "5 h 50 asleep, usually 7 h 36", where it bears the answer out. The record judges a night against its own baseline and the
    /// usual here is the last weeks' mean; on the rare morning the two disagree, "you slept less" does not stand over a night that is
    /// longer, or as long as usual in the words of every other morning (`NightHours.mostMinutesAsUsual`, the widget's rule too).
    static func slept(_ today: FigureAgeReadout, _ sleep: SleepAgainstUsual?) -> CatalogLine? {
        guard let sleep else { return nil }
        let bearsOut: Bool = switch (today.level, today.shownReason) {
        case (.child, .sleepLength): sleep.difference > NightHours.mostMinutesAsUsual
        case (.old, .sleepLength): sleep.difference < -NightHours.mostMinutesAsUsual
        case (.middle, .usual): true
        default: false
        }
        guard bearsOut else { return nil }
        return CatalogLine(
            "scene.answer.fact.slept \(CatalogLine.text) \(CatalogLine.text)", .line(.duration(sleep.slept)), .line(.duration(sleep.usual))
        )
    }
}

// MARK: - A day without a sentence of its own

extension SceneAnswer {

    /// The part that speaks for a day without a sentence of its own: what it would answer is the scene Home's headline. The person
    /// where there is a reading of them, else the sky where it has a forecast, else the hill, which always says how it stands; nil
    /// where no part answers. `parts`: the ones that do (the person is not among them while body age is off).
    ///
    /// For somebody new it is the usual day: the walk and the bedtime open 42 days after the first scored night
    /// (`ActionConstants.ColdStart.dailyActionsOpenDay`). Until later on 25 December 2026 the picture stood without a word then.
    public static func speaker(among parts: [ScenePart], person: FigureAgeReadout.State, sky: WeatherReadout.State) -> ScenePart? {
        if parts.contains(.you), case .reading = person { return .you }
        if parts.contains(.sky), case .forecast = sky { return .sky }
        return parts.contains(.hill) ? .hill : nil
    }
}

extension CatalogLine {
    /// A length of time as a sentence says it: "5 h 50", "8 h", "45 min".
    public static func duration(_ parts: DurationParts) -> CatalogLine {
        if parts.hours == 0 { return CatalogLine("scene.answer.duration.minutes \(number)", .count(parts.minutes)) }
        if parts.minutes == 0 { return CatalogLine("scene.answer.duration.hours \(number)", .count(parts.hours)) }
        return CatalogLine("scene.answer.duration \(number) \(text)", .count(parts.hours), .minutes(parts.minutes))
    }
}
