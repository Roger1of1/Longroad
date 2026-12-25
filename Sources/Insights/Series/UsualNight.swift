import Foundation
import VitalsCore

/// The person's usual night, one rule for everyone who says it (25 December 2026, D-UI-25, `docs/plans/2026-12-24-clear-first-minute.md`,
/// section 3.13 (e)): the fact under Home's answer, the week's tab and the Home Screen widget. The mean of the four weeks before the
/// latest one, as the sleep series summarises them (`SeriesSummary.previousFourWeekMean`): last night, and a bad week, are not part of
/// what they are measured against.
public struct UsualNight: Sendable, Equatable {
    /// Hours asleep; nil: the series has no usual yet (too few nights).
    public let hours: Double?

    public init(hours: Double?) {
        self.hours = hours
    }

    /// `sleep`: the sleep series over `days(today:)`.
    public init(sleep: MetricSeries) {
        self.init(hours: sleep.usual)
    }

    /// The days of series read for a usual: the latest week and the four before it, with a day to spare.
    public static let lookbackDays = 35

    /// The nights read for the usual on `today`. A night is keyed by the evening it began, so the last one is yesterday's.
    public static func days(today: LocalDay) -> ClosedRange<LocalDay> {
        today.adding(days: -lookbackDays - 1)...today.adding(days: -1)
    }
}

extension MetricSeries {
    /// What is usual for the person in this reading: the series' own summary; nil when there is none.
    public var usual: Double? {
        summary.previousFourWeekMean.flatMap { mean in mean.isFinite && mean > 0 ? mean : nil }
    }
}
