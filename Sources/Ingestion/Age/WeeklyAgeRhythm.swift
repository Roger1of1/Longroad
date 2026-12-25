import AgeEngine

/// When a settlement works the body age out again, and what it leaves behind (spec 6.4; AgeEngine 3.7.1, the plan of 24 December 2026,
/// 4.3). The decisions of `AgeService` that need neither the store nor HealthKit; lr-inspect replays with the same ones.
///
/// A number changes once a week. Someone without one is waiting for the thing that is missing, a seventh night or a first cardio fitness
/// reading, and it can come on any day: until there is a number, every settlement asks again. That is one a day, and a second one when
/// the day's first settlement was provisional and the night was scored after it.
public enum WeeklyAgeRhythm {

    /// Whether the stored estimate stands for this settlement as it is. Without an engine output (`hasOutput` false) it always does.
    public static func reuses(_ stored: BaselineAgeEstimate, weekIndex: Int, hasOutput: Bool) -> Bool {
        guard hasOutput, stored.weekIndex <= weekIndex else { return true }
        return stored.weekIndex == weekIndex && stored.missing == nil
    }

    /// Whether a new estimate goes into the event log. `ageWeekly` events are never deleted and the page reads the latest, so the
    /// daily asking leaves one only when the answer changed: a new week, something else missing or nothing any more, or another set of
    /// counted signals. `stored` is nil when there was no estimate of this engine version yet.
    public static func isNews(_ estimate: BaselineAgeEstimate, after stored: BaselineAgeEstimate?) -> Bool {
        guard let stored, stored.weekIndex == estimate.weekIndex else { return true }
        return stored.missing != estimate.missing || counted(stored) != counted(estimate)
    }

    private static func counted(_ estimate: BaselineAgeEstimate) -> [AgeMetric] {
        estimate.contributions.filter { !$0.isGreyed }.map(\.metric)
    }
}
