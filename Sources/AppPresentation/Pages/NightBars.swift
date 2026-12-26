import Foundation
import Insights
import VitalsCore

/// "How long you slept": the last seven nights as bars, that day's person standing on each (`docs/plans/2026-12-25-coast-and-pages.md`, 4.2, You
/// today). It is the page's rule drawn: sleep more than usual and you're a kid, sleep less and you're old. No number stands on it; a bar that
/// is touched says its hours (`Telling`).
///
/// A bar is a picture of the night, not a chart: it is counted from four hours up, so that an hour less than usual is seen at once, and the
/// app lets its lower end fade out, so that it does not claim to stand on zero.
///
/// The days are the page's own week (`FigureAgePage.week`), so a bar and the person on it are always the same morning's. A night without a
/// record has no bar and never a guessed one; the person stands there only where that morning has a look. Pure.
public struct NightBars: Sendable, Equatable {

    public struct Night: Sendable, Equatable {
        public let day: FigureAgePage.Day
        /// The bar's height in points (`height(hours:)`); nil: no record of that night's sleep.
        public let height: Double?
        public let telling: Telling

        public init(day: FigureAgePage.Day, height: Double?, telling: Telling) {
            self.day = day
            self.height = height
            self.telling = telling
        }
    }

    /// What is said of a day when its bar is touched, and by VoiceOver without a touch: "Thursday: 5 h 40 asleep, less than usual".
    public enum Telling: Sendable, Equatable {
        /// The hours explain the look: fewer than usual, more, or as many.
        case less(DurationParts)
        case more(DurationParts)
        case asUsual(DurationParts)
        /// Something else does ("you rested poorly"), and the hours stand after it; nil: no record of that night's sleep.
        case reason(DurationParts?)
        /// Hours, but no look that morning.
        case hours(DurationParts)
        /// Neither.
        case nothing
    }

    /// How tall an hour of sleep is, in points, and the hour the bars are counted from.
    public static let pointsAnHour: Double = 12.5
    public static let firstHour: Double = 4
    /// The stub a night keeps that is shorter than half an hour past it, in points.
    public static let shortest: Double = 6

    public static func height(hours: Double) -> Double {
        max((hours - firstHour) * pointsAnHour, shortest)
    }

    /// Oldest first.
    public let nights: [Night]
    /// The person's usual night, and how high its dashed line lies, on the bars' scale; nil until there is a usual.
    public let usual: DurationParts?
    public let usualHeight: Double?

    /// `week`: the page's days, each keyed by the evening its night began; `sleep`: the nights' hours (`MetricID.sleepDuration`), keyed alike.
    /// A week without a single length still has its seven days: the people stand on the ground, and there is no usual line.
    public static func make(week: [FigureAgePage.Day], sleep: MetricSeries?) -> NightBars {
        var hours: [LocalDay: Double] = [:]
        for point in sleep?.points ?? [] {
            if let value = point.value, value.isFinite, value > 0 { hours[point.day] = value }
        }
        let slept: [Double?] = week.map { hours[$0.day] }
        let hasLengths: Bool = slept.contains { $0 != nil }
        let usual: Double? = hasLengths ? NotebookWeek.usual(sleep).flatMap { $0 > 0 ? $0 : nil } : nil
        let nights: [Night] = zip(week, slept).map { day, value in
            Night(
                day: day, height: value.map(height(hours:)),
                telling: telling(day, sleep: SleepAgainstUsual.make(sleptHours: value, usualHours: usual), hours: value)
            )
        }
        return NightBars(nights: nights, usual: usual.flatMap(DurationParts.make(hours:)), usualHeight: usual.map(height(hours:)))
    }

    /// The hours are the reason where the record says so and they bear it out, and on an ordinary day after a night of the usual length.
    private static func telling(_ day: FigureAgePage.Day, sleep: SleepAgainstUsual?, hours: Double?) -> Telling {
        let parts: DurationParts? = hours.flatMap(DurationParts.make(hours:))
        guard let recorded = day.recorded else { return parts.map(Telling.hours) ?? .nothing }
        guard let sleep else { return .reason(parts) }
        switch (recorded.level, recorded.shownReason) {
        case (.old, .sleepLength) where sleep.difference < 0 && !sleep.isAsUsual: return .less(sleep.slept)
        case (.child, .sleepLength) where sleep.difference > 0 && !sleep.isAsUsual: return .more(sleep.slept)
        case (.middle, .usual) where sleep.isAsUsual: return .asUsual(sleep.slept)
        default: return .reason(sleep.slept)
        }
    }
}
