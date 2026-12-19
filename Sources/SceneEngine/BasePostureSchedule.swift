import Foundation
import VitalsCore

/// The base posture's own changes over time (SceneEngine 3.9.0, 30 October 2026, `docs/research/2026-10-30-update-latency.md`).
///
/// The figure's pose follows the recognized state (spec 10.4), but while the user sits three rules of `PostureMapper` change it
/// with time alone: standing until 10 minutes of sitting, then reading; resting once E(t) > 0.1 (after exercise), the morning is
/// Recover, or habitual bedtime − 30 minutes has passed. A snapshot used to carry only the pose at `generatedAt`, so with the app
/// closed these changes waited for the next HealthKit delivery (up to an hour). This computes, at snapshot time, the instants at
/// which they happen while the recognized state holds and no session runs, as `SceneSnapshot.basePostureTimeline`; the widget's
/// timeline and the app's schedule then change the pose on time (`SceneTimelineBuilder`).
///
/// Pure and deterministic. The pose is `PostureMapper.posture` at each instant with the inputs `SceneComposer` gives it
/// (`stateSince`, E(t), the effective tier, the habitual bedtime). The only instants where it can change: `stateSince` + 10
/// minutes, bedtime − 30 minutes, and the first whole minute after `from` at which E(t) is at or below the threshold (E decays
/// monotonically after a workout, so it crosses once). New data may change the state before then; the next refresh writes a new
/// snapshot, as it always did.
public enum BasePostureSchedule {

    /// The base posture's intervals over `(from, until)`: contiguous from the first change to `until`, `positionDelta` 0; nil when
    /// the posture holds over the whole window (any state but sitting, a session, no change before `until`).
    /// - `exerciseRecovery`: E(t) of the two-process forecast (10.3) for the snapshot's last workout; 0 without one.
    public static func intervals(
        activity: ActivityRecognizerState,
        statusTier: StatusTier?,
        habitualBedtime: Date?,
        session: SessionOverride?,
        exerciseRecovery: (Date) -> Double,
        from: Date,
        until: Date
    ) -> [PostureInterval]? {
        guard session == nil, activity.current == .sedentary, until > from else { return nil }
        let rule = SceneConstants.Activity.PostureRule.self
        func posture(at time: Date) -> Posture {
            PostureMapper.posture(
                activity: .sedentary,
                stateDuration: activity.stateSince.map { Swift.max(0, time.timeIntervalSince($0)) } ?? 0,
                exerciseRecovery: exerciseRecovery(time),
                statusTier: statusTier,
                now: time,
                habitualBedtime: habitualBedtime,
                session: nil
            )
        }

        var instants: [Date] = []
        if let since = activity.stateSince {
            instants.append(since.addingTimeInterval(rule.standingBelowSedentary))
        }
        if let bedtime = habitualBedtime {
            instants.append(bedtime.addingTimeInterval(-rule.restingBeforeBedtime))
        }
        if let end = recoveryEnd(exerciseRecovery: exerciseRecovery, from: from, until: until) {
            instants.append(end)
        }

        var current = posture(at: from)
        var changes: [(at: Date, posture: Posture)] = []
        for instant in Set(instants).filter({ $0 > from && $0 < until }).sorted() {
            let next = posture(at: instant)
            guard next != current else { continue }
            changes.append((instant, next))
            current = next
        }
        guard !changes.isEmpty else { return nil }
        return changes.indices.map { index in
            PostureInterval(
                start: changes[index].at,
                end: index + 1 < changes.count ? changes[index + 1].at : until,
                posture: changes[index].posture,
                positionDelta: 0
            )
        }
    }

    /// The first whole step of the reference clock (`SceneConstants.Activity.PostureRule.recoveryScanStep`, a minute) after `from`
    /// and before `until` at which E(t) is at or below the resting threshold, when it is above it at `from`; nil otherwise (no
    /// recovery under way, or it lasts past `until`). On whole steps of the reference clock, not of `from`: refreshes seconds apart
    /// find the same instant, so the widget's timeline does not change (and reload) for nothing. E decays monotonically after a
    /// workout, so it crosses once. The base posture's reading-again instant (3.9.0) and `SceneSnapshot.recoveringUntil` (3.13.0).
    public static func recoveryEnd(exerciseRecovery: (Date) -> Double, from: Date, until: Date) -> Date? {
        let rule = SceneConstants.Activity.PostureRule.self
        guard exerciseRecovery(from) > rule.restingRecoveryThreshold else { return nil }
        let step = rule.recoveryScanStep
        var time = Date(timeIntervalSinceReferenceDate: (from.timeIntervalSinceReferenceDate / step).rounded(.down) * step)
        while time < until {
            time = time.addingTimeInterval(step)
            if exerciseRecovery(time) <= rule.restingRecoveryThreshold { return time }
        }
        return nil
    }
}
