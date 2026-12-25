import ActionEngine
import AppCore
import Insights
import VitalsCore

/// Why the day's walk is as long as it is (D-UI-25, 25 December 2026; the plan's 3.6 and 3.13 b): the person's typical day beside the goal,
/// and whether the walk brings the one to the other. The Steps page says it under the day's advice. Pure.
public struct WalkReason: Sendable, Equatable {
    public let minutes: Int
    public let steps: WalkSteps
    /// The typical day with the walk in it reaches the goal. The walk is never longer than 45 minutes, so after a very quiet month it only
    /// comes closer.
    public let reachesGoal: Bool

    public init(minutes: Int, steps: WalkSteps, reachesGoal: Bool) {
        self.minutes = minutes
        self.steps = steps
        self.reachesGoal = reachesGoal
    }

    /// `action`: today's report's line of advice. nil where it is not a walk, or where these steps are not what gave the walk its length
    /// (`TypicalSteps.behindWalk`): in the first months it is the same for everyone, and then nothing is claimed.
    public static func make(action: ActionLineFact?, typicalSteps: Double?, ageYears: Int?) -> WalkReason? {
        guard let action, ActionID(rawValue: action.actionKey) == .walk, let parameter = action.parameter, parameter.isFinite,
              parameter > 0, parameter < 1_000 else { return nil }
        let minutes = Int(parameter)
        guard let steps = TypicalSteps.behindWalk(minutes: minutes, typical: typicalSteps, ageYears: ageYears.map(Double.init)) else { return nil }
        let withWalk: Double = Double(steps.typical) + Double(minutes) * ActionConstants.Parameters.walkStepsPerMinute
        return WalkReason(minutes: minutes, steps: steps, reachesGoal: withWalk >= Double(steps.goal))
    }
}
