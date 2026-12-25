import AgeEngine
import Foundation

/// An early body age: the number while the engine still calibrates (A10, D-UI-10 item 4). Pure, and nothing is estimated here:
/// AgeEngine works out the difference every week (`BaselineAgeEstimate.delta`); while it calibrates it only has no whole number
/// to show (`displayedDelta == nil`), so the difference is rounded here, half away from zero.
///
/// - Only while it calibrates: a settled estimate is `BodyAgeFigures.make(estimate:actualAge:)`'s. None either when no signal
///   counted (all grayed out: a difference of 0 that says nothing).
/// - It stands where a settled number stands and in the same size, with "Early" beside it (D-UI-25, 25 December 2026; until then
///   "Early estimate" and its range).
/// - With body age turned off the port gives no weekly estimate (`InsightsPort.latestAgeWeekly()` is nil), and the caller holds
///   it back once more.
public struct EarlyBodyAgeEstimate: Sendable, Equatable {

    /// The number, in the shape of a settled one.
    public let figures: BodyAgeFigures

    public init(figures: BodyAgeFigures) {
        self.figures = figures
    }

    public static func make(estimate: BaselineAgeEstimate, actualAge: Int?) -> EarlyBodyAgeEstimate? {
        guard estimate.isCalibrating, estimate.contributions.contains(where: { !$0.isGreyed }) else { return nil }
        return EarlyBodyAgeEstimate(figures: BodyAgeFigures(
            actualAge: actualAge, delta: BodyAgeFigures.rounded(estimate.delta), weekIndex: estimate.weekIndex
        ))
    }
}
