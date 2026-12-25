import Foundation
import Insights
import SceneEngine
import VitalsCore

/// The line under last night's hours on their card in Details (D-UI-25, 25 December 2026; the plan's 3.10 g and 3.12 h): the hours
/// beside the usual, where the day is about them, else the reason the morning's record gives. The card says neither "old" nor "kid":
/// its seven heads show that, and only body age, two cards below, speaks of age. Pure.
public enum NightCardLine: Sendable, Equatable {
    /// "Less than your usual 7 h 36", "More than ...", "About ...".
    case less(DurationParts)
    case more(DurationParts)
    case about(DurationParts)
    /// The record's own sentence ("You went to bed later than usual.").
    case reason(FigureAgeReadout)

    /// Nil: nothing to say (the hours without a usual, before the morning's record).
    public static func make(person: FigureAgeReadout.State, sleep: SleepAgainstUsual?) -> NightCardLine? {
        guard case .reading(let today) = person else { return sleep.map(beside) }
        switch (today.level, today.shownReason) {
        case (.child, .sleepLength):
            // The record judges a night against its own baseline; where the four-week usual says otherwise, or calls the night as usual,
            // the sentence stands alone, as Home's answer and the widget's line do.
            if let sleep, sleep.difference > NightHours.mostMinutesAsUsual { return .more(sleep.usual) }
        case (.old, .sleepLength):
            if let sleep, sleep.difference < -NightHours.mostMinutesAsUsual { return .less(sleep.usual) }
        case (.middle, .usual):
            if let sleep { return beside(sleep) }
        default:
            break
        }
        return .reason(today)
    }

    private static func beside(_ sleep: SleepAgainstUsual) -> NightCardLine {
        if abs(sleep.difference) <= NightHours.mostMinutesAsUsual { return .about(sleep.usual) }
        return sleep.difference < 0 ? .less(sleep.usual) : .more(sleep.usual)
    }
}
