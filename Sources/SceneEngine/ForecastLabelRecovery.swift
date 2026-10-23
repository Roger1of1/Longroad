import Foundation

/// Recovers the meaning of forecast labels stored before SceneEngine 3.7.0 (research handoff LP2). Pure and deterministic.
///
/// Before 3.7.0 a label had no `outcome`, so it decodes as `.legacyUnknown`. Its meaning is recovered from retained source records
/// where that is certain, and otherwise stays `.legacyUnknown` — it is never relabelled as energy by guessing:
///
/// - **Session kind** (`forecastLabel`): only focus-session and reading-stretch self-ratings were ever written under it →
///   `.sessionRating`.
/// - **Check-in kind** (`forecastCheckInLabel`): the old value was `energy ?? feel`, and the stored `feelCheckIn` event keeps both
///   answers. The check-ins recorded at exactly the label's reference time (the write path used the same instant for both) decide:
///   a check-in with an energy answer equal to the rating → `.energy`; one without energy whose feel equals the rating → `.feeling`.
///   No matching check-in, a rating that matches neither rule, or several matches that disagree → `.legacyUnknown`.
///
/// Labels that already declare an outcome are returned unchanged. That includes `.unrecognized`: a payload whose outcome value this
/// build does not know (written by a newer build) is not a pre-3.7.0 payload, so it is never recovered.
public enum ForecastLabelRecovery {

    /// The two answers of one stored check-in (`feelCheckIn` event), as needed to recover a legacy check-in label.
    /// SceneEngine does not depend on Insights, so callers map `FeelCheckIn` to this.
    public struct CheckInAnswers: Sendable, Equatable {
        public let recordedAt: Date
        public let feel: Int
        public let energy: Int?

        public init(recordedAt: Date, feel: Int, energy: Int?) {
            self.recordedAt = recordedAt
            self.feel = feel
            self.energy = energy
        }
    }

    /// A label read from a `forecastLabel` (session) event.
    public static func sessionLabel(_ label: ForecastLabel) -> ForecastLabel {
        label.outcome == .legacyUnknown ? label.with(outcome: .sessionRating) : label
    }

    /// A label read from a `forecastCheckInLabel` event; `checkIns` are the stored check-ins (any order, any superset).
    public static func checkInLabel(_ label: ForecastLabel, checkIns: [CheckInAnswers]) -> ForecastLabel {
        guard label.outcome == .legacyUnknown else { return label }
        let outcomes = Set(checkIns.filter { $0.recordedAt == label.referenceTime }.map { legacyOutcome(rating: label.rating, answers: $0) })
        guard outcomes.count == 1, let outcome = outcomes.first else { return label }
        return label.with(outcome: outcome)
    }

    /// What the pre-3.7.0 rule `energy ?? feel` meant for one check-in, or `.legacyUnknown` when the rating does not match it.
    static func legacyOutcome(rating: Int, answers: CheckInAnswers) -> ForecastLabelOutcome {
        if let energy = answers.energy { return energy == rating ? .energy : .legacyUnknown }
        return answers.feel == rating ? .feeling : .legacyUnknown
    }
}
