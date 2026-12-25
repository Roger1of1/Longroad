import Foundation

/// The day's numbers beside the person's own usual ones, as the picture carries them (25 December 2026, D-UI-25,
/// `docs/plans/2026-12-24-clear-first-minute.md`, section 3.13 (e)): for the Home Screen widget, which has no store to read them from
/// and says one of them after a touch.
///
/// Every number is the one Home prints, by the same rule in one place (`NightHours`, `Insights.UsualNight`,
/// `ReadinessSummary.percentOffUsual`, `AppCore.TypicalSteps`); each is left out where it is not known. The type is here because the widget
/// process links none of the engines that make them.
public struct DayReadout: Sendable, Hashable, Codable {
    /// Last night's time asleep beside the usual night.
    public let night: NightHours?
    /// How far the week's recovery stands from the person's usual, in whole per cent: -12 is 12% below. nil too where it is as usual
    /// (`ReadinessSummary.leastPercentOffUsual`), where no surface prints a number.
    public let recoveryPercent: Int?
    /// The typical day's steps beside the goal, where they are what gave today's walk its length.
    public let walkSteps: WalkSteps?
    /// true: the person had this day's age on the morning before too, for the same reason (the daily-age record's `repeatsTheMorningBefore`).
    /// nil otherwise, so that an ordinary day's picture holds nothing about it.
    public let isAgeRepeated: Bool?

    /// nil where there is nothing to carry.
    public init?(night: NightHours? = nil, recoveryPercent: Int? = nil, walkSteps: WalkSteps? = nil, isAgeRepeated: Bool = false) {
        guard night != nil || recoveryPercent != nil || walkSteps != nil || isAgeRepeated else { return nil }
        self.night = night
        self.recoveryPercent = recoveryPercent
        self.walkSteps = walkSteps
        self.isAgeRepeated = isAgeRepeated ? true : nil
    }
}
