import Foundation

/// The steps a walk's length comes from: the person's typical day beside the goal (25 December 2026, D-UI-25,
/// `docs/plans/2026-12-24-clear-first-minute.md`, section 3.13 (b)): "5,800 steps a day, goal 8,000".
///
/// Whole hundreds, as every sum of steps on Home and the Steps page ("That brings today to about 8,300 steps"), so the two never
/// disagree, and a median that moves by a few steps makes no new picture. The rule for both numbers is `AppCore.TypicalSteps`; the type
/// is here because the widget process, which links none of the engines, prints them.
public struct WalkSteps: Sendable, Hashable, Codable {
    /// The steps of a typical day, to the hundred.
    public let typical: Int
    /// The day's steps the walk is meant to reach.
    public let goal: Int

    /// nil unless the typical day, as it is printed, is under the goal.
    public init?(typical: Double, goal: Double) {
        guard typical.isFinite, goal.isFinite, typical > 0, goal < 1_000_000 else { return nil }
        let hundreds: Double = (typical / 100).rounded() * 100
        guard hundreds > 0, hundreds < goal else { return nil }
        self.typical = Int(hundreds)
        self.goal = Int(goal.rounded())
    }
}
