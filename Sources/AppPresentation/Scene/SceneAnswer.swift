import Foundation
import Insights
import SceneEngine
import VitalsCore

/// What a part of the scene Home's picture says by itself, in one sentence: the picture's word and what it means in one breath ("Uphill:
/// your body needs more rest"; D-UI-25, 25 December 2026, in the words of `docs/plans/2026-12-25-coast-and-pages.md`, 4.2). On a day without
/// a sentence of its own one of the three is Home's headline (`speaker`). The pages behind the picture begin with the same words: You today
/// with the person's sentence (`YouPage`), Recovery with the end of the hill's (`RecoveryPage.headline`).
///
/// Until later that day a touch on the picture was answered with it, and with a fact under it (D-UI-29); the pages say both now.
///
/// Pure: from the readouts Home already has, so a sentence can never say something else than the picture shows. A part that still
/// waits for last night says so; it never gives yesterday's reading.
public struct SceneAnswer: Sendable, Equatable {
    public let sentence: CatalogLine
}

// MARK: - The sky

extension SceneAnswer {

    /// The sky: how much energy, and until about when (to the quarter hour, `ApproximateClock`).
    public static func sky(_ sky: WeatherReadout.State, at now: Date, calendar: Calendar) -> SceneAnswer {
        guard case .forecast(let forecast) = sky else { return SceneAnswer(sentence: CatalogLine("scene.answer.sky.waiting")) }
        switch forecast.title {
        case .restOfDay(let weather):
            return SceneAnswer(sentence: restOfDay(EnergyWord(weather)))
        case .until(let weather, let end):
            return SceneAnswer(sentence: until(EnergyWord(weather), ApproximateClock.quarterHour(end, after: now, calendar: calendar)))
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
}

// MARK: - The hill

extension SceneAnswer {

    /// The hill: how the last week's nights recovered the person.
    public static func hill(_ slope: SlopeReadout.State) -> SceneAnswer {
        let key: String = switch slope {
        case .reading(let reading):
            switch reading.tier {
            case .go: "scene.answer.hill.good"
            case .steady: "scene.answer.hill.normal"
            case .care: "scene.answer.hill.low"
            case .recover: "scene.answer.hill.veryLow"
            }
        case .waiting(let wait):
            switch wait.kind {
            case .waiting: "scene.answer.hill.waiting"
            case .learning: "scene.answer.hill.learning"
            case .noReading: "scene.answer.hill.none"
            }
        }
        return SceneAnswer(sentence: CatalogLine(key))
    }
}

// MARK: - The person

extension SceneAnswer {

    /// The person: today against the person's own usual, with the reason the morning's record gives.
    public static func you(_ age: FigureAgeReadout.State, sleep: SleepAgainstUsual?) -> SceneAnswer {
        guard case .reading(let today) = age else {
            return SceneAnswer(sentence: CatalogLine("scene.answer.you.waiting"))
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
        return SceneAnswer(sentence: CatalogLine(key))
    }

    /// "5h 50m asleep, usually 7h 36m", the line under the person's sentence on the page You today, where it bears the sentence out. The
    /// record judges a night against its own baseline and the usual here is the last weeks' mean; on the rare morning the two disagree,
    /// "you slept less" does not stand over a night that is longer, or as long as usual in the words of every other morning
    /// (`NightHours.mostMinutesAsUsual`, the widget's rule too).
    static func slept(_ today: FigureAgeReadout, _ sleep: SleepAgainstUsual?) -> CatalogLine? {
        guard let sleep else { return nil }
        let bearsOut: Bool = switch (today.level, today.shownReason) {
        case (.child, .sleepLength): sleep.difference > NightHours.mostMinutesAsUsual
        case (.old, .sleepLength): sleep.difference < -NightHours.mostMinutesAsUsual
        case (.middle, .usual): true
        default: false
        }
        guard bearsOut else { return nil }
        return CatalogLine("scene.answer.fact.slept \(CatalogLine.text) \(CatalogLine.text)", .length(sleep.slept), .length(sleep.usual))
    }
}

// MARK: - A day without a sentence of its own

extension SceneAnswer {

    /// The part that speaks for a day without a sentence of its own: its own sentence is the scene Home's headline. The person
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
    /// A length of time as every page says it: "5h 50m", "7h 5m", "8h", "45 min"; "5 小时 50 分", "8 小时", "45 分钟". The spaces inside are the
    /// catalogue's no-break spaces, so that no line ends in the middle of one.
    public static func duration(_ parts: DurationParts) -> CatalogLine {
        if parts.hours == 0 { return CatalogLine("scene.answer.duration.minutes \(number)", .count(parts.minutes)) }
        if parts.minutes == 0 { return CatalogLine("scene.answer.duration.hours \(number)", .count(parts.hours)) }
        return CatalogLine("scene.answer.duration \(number) \(number)", .count(parts.hours), .count(parts.minutes))
    }
}
