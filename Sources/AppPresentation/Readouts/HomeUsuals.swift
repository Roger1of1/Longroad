import ActionEngine
import Foundation
import Insights
import VitalsCore

/// The person's usual night and typical day, read once a day (`HomeReadoutsModel.loadUsuals()`): what last night's sleep and
/// today's walk are set beside in the facts under Home's answers (D-UI-25, the plan's 3.10 b), in Details and on the page You today.
public struct HomeUsuals: Sendable, Equatable {
    /// The usual night in hours asleep, as the week's tab draws it (`NotebookWeek.usual(_:)`); nil: the engine has none yet.
    public let sleepHours: Double?
    /// A typical day's steps; nil with too few days.
    public let steps: Double?

    public init(sleepHours: Double?, steps: Double?) {
        self.sleepHours = sleepHours
        self.steps = steps
    }

    /// `sleep` over `NotebookWeek.sleepRange(today:)`, `steps` over `NotebookWeek.stepsRange(today:)`.
    public static func make(today: LocalDay, sleep: MetricSeries?, steps: MetricSeries?) -> HomeUsuals {
        HomeUsuals(sleepHours: NotebookWeek.usual(sleep), steps: typicalSteps(steps, today: today))
    }

    /// A typical day as the action engine reckons it for the walk's length (`ActionParameterCalculator`): the median of the four
    /// weeks before today, from two weeks of days up, without the days no baseline counts (travel, days marked unwell).
    static func typicalSteps(_ series: MetricSeries?, today: LocalDay) -> Double? {
        typealias Rule = ActionConstants.Parameters
        let window: ClosedRange<LocalDay> = today.adding(days: -Rule.typicalStepsWindowDays)...today.adding(days: -1)
        let days: [Double] = (series?.points ?? [])
            .filter { window.contains($0.day) && SeriesSummarizer.isComparable($0) }
            .compactMap(\.value)
            .filter(\.isFinite)
        return days.count >= Rule.typicalStepsMinimumDays ? DeterministicStats.median(days) : nil
    }
}
