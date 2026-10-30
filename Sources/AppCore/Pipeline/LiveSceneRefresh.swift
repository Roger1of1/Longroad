import Foundation
import VitalsCore

/// When the live refresh runs while the app is in the foreground (30 October 2026, `TriggerHub` type doc "Live refresh while the
/// app is open", `docs/research/2026-10-30-update-latency.md`): once per 5-minute bucket, `AppCoreConstants.Live.delayAfterBucket`
/// after the bucket ends, so the recognizer takes the bucket that just completed. Pure.
///
/// Bucket ends are multiples of `HealthBuckets.length` since the reference date: every time zone in use is offset from UTC by a
/// multiple of 15 minutes, so this is the same grid as the local-day one the scene reads (`SceneService.bucketGridStart`), with no
/// calendar needed.
public enum LiveSceneRefresh {

    /// The latest due time at or before `now`: the latest bucket end plus the delay.
    public static func latestDue(atOrBefore now: Date) -> Date {
        let length = HealthBuckets.length
        let delay = AppCoreConstants.Live.delayAfterBucket
        let grid = ((now.timeIntervalSinceReferenceDate - delay) / length).rounded(.down) * length
        return Date(timeIntervalSinceReferenceDate: grid + delay)
    }

    /// The first due time strictly after `now`: when the composition root's loop calls `TriggerHub.liveRefresh()` next.
    public static func nextDue(after now: Date) -> Date {
        latestDue(atOrBefore: now).addingTimeInterval(HealthBuckets.length)
    }

    /// Due when no scene refresh started since the latest due time (an observer delivery or the foreground trigger may have run
    /// one meanwhile; it read the same buckets).
    public static func isDue(lastRefreshAt: Date?, now: Date) -> Bool {
        guard let lastRefreshAt else { return true }
        return lastRefreshAt < latestDue(atOrBefore: now)
    }
}
