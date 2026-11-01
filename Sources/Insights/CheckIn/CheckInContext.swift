import Foundation

/// What the person had just been doing when they answered a check-in (research EV-2, 1 November 2026): context for scoring the
/// energy forecasts fairly later (LP3, LP6). Activity in the minutes before an answer shifts sleepiness by one to two points on
/// the Karolinska scale (Åkerstedt et al. 2014), so a forecast should not be judged as if it ignored a walk just taken. Recorded
/// with the check-in, never shown, and read only from what HealthKit already gives the app. The local hour is not stored: it
/// follows from `FeelCheckIn.recordedAt` and `timezoneOffset`.
public struct CheckInContext: Sendable, Equatable, Codable, Hashable {
    /// Steps in the `InsightsConstants.CheckIn.contextStepsWindow` before the check-in, rounded; nil = not read (no access, the
    /// phone locked, an error, or the read ran past its limit). HealthKit cannot tell zero steps from no samples; over a window
    /// this short, no sample is recorded as 0.
    public let stepsBefore: Int?
    /// Whole minutes since the latest workout that ended in the `InsightsConstants.CheckIn.contextWorkoutWindow` before the
    /// check-in; nil = none ended then, or the workouts were not read (`workoutsRead`).
    public let minutesSinceWorkoutEnd: Int?
    /// Whether the workouts were read; false = whether one had just ended is unknown.
    public let workoutsRead: Bool

    public init(stepsBefore: Int?, minutesSinceWorkoutEnd: Int?, workoutsRead: Bool) {
        self.stepsBefore = stepsBefore
        self.minutesSinceWorkoutEnd = workoutsRead ? minutesSinceWorkoutEnd : nil
        self.workoutsRead = workoutsRead
    }
}
