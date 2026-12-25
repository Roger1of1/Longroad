import Foundation

/// Last night's time asleep beside the person's usual night, in whole minutes (25 December 2026, D-UI-25,
/// `docs/plans/2026-12-24-clear-first-minute.md`, section 3.13 (e)): the two numbers Home prints ("Slept 5 h 50, usually 7 h 36").
///
/// They travel with the picture (`DayReadout.night`, since SceneEngine 3.15.0), because the Home Screen widget reads no store and
/// has to say the same two. Always both: hours asleep alone make everyone ask "less than what?". Whole minutes, rounded as Home rounds
/// them (`AppPresentation.DurationParts`), so the two surfaces never print two values of one night, and a mean that moves by a few
/// seconds makes no new picture.
public struct NightHours: Sendable, Hashable, Codable {
    /// The time asleep last night: the day's report's own (`NightCoverage.asleepHours`).
    public let asleepMinutes: Int
    /// The person's usual night: the sleep series' own (`Insights.UsualNight`).
    public let usualMinutes: Int

    /// How far a night may be from the usual one and still be "as usual" in words, in minutes: the widget's morning line, Home's answer
    /// about the person and the card "Last night" in Details go by this one rule (section 3.13 (a)).
    public static let mostMinutesAsUsual = 30

    /// nil unless both are there, and more than nothing.
    public init?(asleepHours: Double?, usualHours: Double?) {
        guard let asleep = Self.minutes(asleepHours), let usual = Self.minutes(usualHours) else { return nil }
        asleepMinutes = asleep
        usualMinutes = usual
    }

    private static func minutes(_ hours: Double?) -> Int? {
        guard let hours, hours > 0, hours <= 24 else { return nil }
        let minutes = Int((hours * 3_600 / 60).rounded())
        return minutes > 0 ? minutes : nil
    }
}
