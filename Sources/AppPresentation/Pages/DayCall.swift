import ActionEngine
import Foundation
import Insights
import VitalsCore

/// What the day asks for where it stands against what a page would say by itself, decided once for all of them.
///
/// Each page knows what its own reading is good for: a good week is "a good day for something demanding", high energy is for the hardest
/// thing. The day may ask for an easy one at the same time, for a reason that page does not see: Home's sentence, a look that is an old
/// one, or a mark the person set. That wins, so no box contradicts Home's headline, the person in the picture or the person themselves.
public enum DayCall: Sendable, Hashable {
    /// Nothing stands against the pages' own advice.
    case open
    /// Take it easy today, and why.
    case easy(Reason)
    /// It is evening, and Home says by when to be in bed; that time has gone by; or how much earlier than usual.
    case bed(by: Date)
    case bedNow(after: Date)
    case bedEarlier(minutes: Int)
    /// It is evening, and nothing else is asked for: the day a good reading would be good for is over.
    case evening

    public enum Reason: Sendable, Hashable, CaseIterable {
        /// The person's own mark.
        case unwell
        /// The heart has run high at night this week.
        case hardNights
        /// Last night alone was bad (`TriggerSource.hrvDailyDrop`, or a look that is old for last night's heart).
        case hardNight
        /// Two hard days in a row (`TriggerSource.consecutiveHardDays`).
        case hardDays
        /// The week's recovery is low.
        case lowRecovery
        /// He looks old today for a short or a late night, or all in all; or the person has only just said that they feel better.
        case offDay
    }

    /// `advice`: what Home's sentence asks for at `now` (`SceneParameters.advice`); `action`: the report's line it came from, which knows
    /// why, and that the day is an easy one also in the evening; `person` and `slope`: the two readings that ask for an easy day by
    /// themselves, also on a morning without a line; `mark`: the person's own, nil while it has not been read (the look alone decides then).
    ///
    /// The order is what outweighs what: the person's own word, then in the evening the bed, then Home's easy day, then a look that is old for
    /// the heart, then a low week, then any other old look, and at last the hour. The low week comes before an off day, because it asks for rest
    /// and the other does not: after a short night the Steps page may still ask for the walk to the goal.
    public static func make(
        advice: DayAdvice?, action: ActionLineFact?, person: FigureAgeReadout.State, slope: SlopeReadout.State, mark: UnwellMark?, at now: Date,
        calendar: Calendar
    ) -> DayCall {
        let look: FigureAgeReadout? = if case .reading(let today) = person { today } else { nil }
        if mark == .on || (mark != .over && look?.shownReason == .unwell) { return .easy(.unwell) }
        let isEvening: Bool = Self.isEvening(now, calendar: calendar)
        if isEvening, let call = bed(advice, at: now, calendar: calendar) { return call }
        if advice == .easyDay || action?.actionKey == ActionID.easyDay.rawValue { return .easy(reason(action)) }
        let asked: Reason? = look.flatMap(reason)
        if let asked, asked != .offDay { return .easy(asked) }
        if case .reading(let reading) = slope, reading.tier == .care || reading.tier == .recover { return .easy(.lowRecovery) }
        if asked == .offDay { return .easy(.offDay) }
        return isEvening ? .evening : .open
    }

    /// The hours in which the day's plan is over and Home's line is about the night (`ActionConstants.Subtitle`).
    public static func isEvening(_ now: Date, calendar: Calendar) -> Bool {
        let hour: Int = calendar.component(.hour, from: now)
        return hour >= ActionConstants.Subtitle.eveningHour || hour < ActionConstants.Subtitle.overnightClearHour
    }

    /// Why an old look asks for an easy day; nil: it does not. After a day of few steps a walk is what helps.
    private static func reason(_ look: FigureAgeReadout) -> Reason? {
        guard look.level == .old else { return nil }
        return switch look.shownReason {
        case .strain: .hardNights
        case .nightHeart: .hardNight
        // Unwell comes here only once the person has said that they feel better.
        case .sleepLength, .lateBedtime, .usual, .unwell: .offDay
        case .movement, .travel: nil
        }
    }

    private static func reason(_ action: ActionLineFact?) -> Reason {
        switch action?.sourceKey.flatMap(TriggerSource.init) {
        case .hrvDailyDrop: .hardNight
        case .consecutiveHardDays: .hardDays
        default: .lowRecovery
        }
    }

    private static func bed(_ advice: DayAdvice?, at now: Date, calendar: Calendar) -> DayCall? {
        switch advice {
        case .bedtime(let minuteOfDay):
            let minute: Int = minuteOfDay % minutesOfDay
            guard let time = calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: now) else { return nil }
            // On the clock's circle: at 1 AM a bedtime of 10:45 PM has gone by, at 11 PM one of 12:30 AM has not.
            let clock: Int = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
            let past: Int = (clock - minute + minutesOfDay) % minutesOfDay
            return past > 0 && past < minutesOfDay / 2 ? .bedNow(after: time) : .bed(by: time)
        case .earlierNight(let minutes): return .bedEarlier(minutes: minutes)
        default: return nil
        }
    }

    private static let minutesOfDay = 24 * 60

    /// The box in place of the page's own advice; nil: the page's own stands. A sentence for an easy day opens with "But" and its reason:
    /// it stands under a good or a normal answer, where a bare "Take it easy today" read as a mistake (25 December 2026). A low week has the
    /// words of a few hard nights: a low road keeps its own (`RecoveryPage`), so they only ever stand under a good or a normal one.
    public var sentence: CatalogLine? {
        switch self {
        case .open: nil
        case .easy(.unwell): CatalogLine("detail.advice.unwell")
        case .easy(.hardNights), .easy(.lowRecovery): CatalogLine("detail.advice.hardNights")
        case .easy(.hardNight): CatalogLine("detail.advice.hardNight")
        case .easy(.hardDays): CatalogLine("detail.advice.hardDays")
        case .easy(.offDay): CatalogLine("detail.advice.offDay")
        case .bed(let time): CatalogLine("detail.advice.bed \(CatalogLine.text)", .time(time))
        case .bedNow(let time): CatalogLine("detail.advice.bedNow \(CatalogLine.text)", .time(time))
        case .bedEarlier(let minutes): CatalogLine("detail.advice.bedEarlier \(CatalogLine.number)", .count(minutes))
        case .evening: CatalogLine("detail.advice.evening")
        }
    }

    /// The same where the call is for bed, which holds on every page alike; nil for any other call.
    public var bedSentence: CatalogLine? {
        switch self {
        case .bed, .bedNow, .bedEarlier: sentence
        case .open, .easy, .evening: nil
        }
    }
}
