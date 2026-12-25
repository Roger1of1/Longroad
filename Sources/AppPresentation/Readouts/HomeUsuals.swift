import AppCore
import Foundation
import Insights
import VitalsCore

/// The person's usual night and typical day, read once a day (`HomeReadoutsModel.loadUsuals()`): what last night's sleep and
/// today's walk are set beside in the facts under Home's answers (D-UI-25, the plan's 3.10 b), in Details and on the page You today.
public struct HomeUsuals: Sendable, Equatable {
    /// The usual night in hours asleep, as the week's tab draws it (`NotebookWeek.usual(_:)`); nil: the engine has none yet.
    public let sleepHours: Double?
    /// A typical day's steps (`TypicalSteps`); nil with too few days.
    public let steps: Double?

    public init(sleepHours: Double?, steps: Double?) {
        self.sleepHours = sleepHours
        self.steps = steps
    }

    /// `sleep` over `NotebookWeek.sleepRange(today:)`, `steps` over `NotebookWeek.stepsRange(today:)`.
    public static func make(today: LocalDay, sleep: MetricSeries?, steps: MetricSeries?) -> HomeUsuals {
        HomeUsuals(sleepHours: NotebookWeek.usual(sleep), steps: TypicalSteps.of(steps, today: today))
    }
}
