import ActionEngine
import Foundation
import Insights
import VitalsCore

/// What the day asks for where it stands against what a page would say by itself, decided once for all of them.
///
/// Each page knows what its own reading is good for: a good week is "a good day for something demanding", high energy is for the hardest
/// thing. Home may ask for an easy day at the same time, for a reason that page does not see: one bad night or two hard days in a week that
/// is still good, or a mark the person set. Home's advice wins, so no box contradicts Home's headline.
public enum DayCall: Sendable, Hashable {
    /// Nothing stands against the pages' own advice.
    case open
    /// Take it easy today, and why.
    case easy(Reason)
    /// It is evening, and Home says by when to be in bed, or how much earlier than usual.
    case bed(by: Date)
    case bedEarlier(minutes: Int)

    public enum Reason: Sendable, Hashable, CaseIterable {
        /// The person's own mark.
        case unwell
        /// The heart has run high at night this week.
        case hardNights
        /// Last night alone was bad (`TriggerSource.hrvDailyDrop`).
        case hardNight
        /// Two hard days in a row (`TriggerSource.consecutiveHardDays`).
        case hardDays
        /// The week's recovery is low.
        case lowRecovery
    }

    /// `advice`: what Home's sentence asks for at `now` (`SceneParameters.advice`); `action`: the report's line it came from, which knows
    /// why; `person` and `slope`: the two readings that ask for an easy day by themselves, also on a morning without a line.
    public static func make(
        advice: DayAdvice?, action: ActionLineFact?, person: FigureAgeReadout.State, slope: SlopeReadout.State, at now: Date, calendar: Calendar
    ) -> DayCall {
        if case .reading(let today) = person {
            if today.shownReason == .unwell { return .easy(.unwell) }
            if today.shownReason == .strain { return .easy(.hardNights) }
        }
        if advice == .easyDay { return .easy(reason(action)) }
        if isEvening(now, calendar: calendar), let call = bedtime(advice, at: now, calendar: calendar) { return call }
        if case .reading(let reading) = slope, reading.tier == .care || reading.tier == .recover { return .easy(.lowRecovery) }
        return .open
    }

    /// The hours in which the day's plan is over and Home's line is about the night (`ActionConstants.Subtitle`).
    public static func isEvening(_ now: Date, calendar: Calendar) -> Bool {
        let hour: Int = calendar.component(.hour, from: now)
        return hour >= ActionConstants.Subtitle.eveningHour || hour < ActionConstants.Subtitle.overnightClearHour
    }

    private static func reason(_ action: ActionLineFact?) -> Reason {
        switch action?.sourceKey.flatMap(TriggerSource.init) {
        case .hrvDailyDrop: .hardNight
        case .consecutiveHardDays: .hardDays
        default: .lowRecovery
        }
    }

    private static func bedtime(_ advice: DayAdvice?, at now: Date, calendar: Calendar) -> DayCall? {
        switch advice {
        case .bedtime(let minute):
            calendar.date(bySettingHour: minute / 60 % 24, minute: minute % 60, second: 0, of: now).map(DayCall.bed)
        case .earlierNight(let minutes): .bedEarlier(minutes: minutes)
        default: nil
        }
    }

    /// The box in place of the page's own advice; nil: the page's own stands. A sentence for an easy day opens with "But" and its reason:
    /// it stands under a good or a normal answer, where a bare "Take it easy today" read as a mistake (25 December 2026).
    public var sentence: CatalogLine? {
        switch self {
        case .open: nil
        case .easy(.unwell): CatalogLine("detail.advice.unwell")
        case .easy(.hardNights): CatalogLine("detail.advice.hardNights")
        case .easy(.hardNight): CatalogLine("detail.advice.hardNight")
        case .easy(.hardDays): CatalogLine("detail.advice.hardDays")
        case .easy(.lowRecovery): CatalogLine("detail.slope.action.care")
        case .bed(let time): CatalogLine("detail.advice.bed \(CatalogLine.text)", .time(time))
        case .bedEarlier(let minutes): CatalogLine("detail.advice.bedEarlier \(CatalogLine.number)", .count(minutes))
        }
    }
}
