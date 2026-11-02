import Foundation
import HealthKitSource
import Insights

/// Reads a check-in's context from HealthKit (research EV-2, `Insights.CheckInContext`): the steps of the 10 minutes before it
/// and the latest workout that ended in the 90 minutes before it. Each read stands alone: a failed step read leaves the workouts,
/// and the other way round. The composition root hands `context(at:)` to `FeelCheckInService`, which bounds it in time.
public struct CheckInContextReader: Sendable {
    private let health: HealthKitSource

    public init(health: HealthKitSource) {
        self.health = health
    }

    public func context(at time: Date) async -> CheckInContext {
        let steps: Int?
        do {
            let total = try await health.total(
                .stepCount, from: time.addingTimeInterval(-InsightsConstants.CheckIn.contextStepsWindow), to: time
            )
            steps = Int((total ?? 0).rounded())
        } catch {
            steps = nil
        }
        do {
            let ended = try await health.workoutsEndedAfter(
                time.addingTimeInterval(-InsightsConstants.CheckIn.contextWorkoutWindow), until: time
            )
            return CheckInContext(stepsBefore: steps, minutesSinceWorkoutEnd: Self.minutes(since: ended.last?.end, at: time), workoutsRead: true)
        } catch {
            return CheckInContext(stepsBefore: steps, minutesSinceWorkoutEnd: nil, workoutsRead: false)
        }
    }

    /// Whole minutes from `end` to `time`; nil without an end.
    static func minutes(since end: Date?, at time: Date) -> Int? {
        end.map { Int((time.timeIntervalSince($0) / 60).rounded(.down)) }
    }
}
