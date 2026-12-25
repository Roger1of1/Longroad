import Foundation

extension BackfillPlanner {

    // MARK: - Health allowed late (D-UI-25, 25 December 2026)

    /// How far back the look goes where the finished read did find nights, none of which counts (`lateAccessWindow(after:now:)`): every
    /// night costs its own HealthKit queries again, and one that counts by now is enough to read the whole history once more. The length
    /// of the settlement's own look back (`AppleNightlyReader.recentWindow`).
    public static let lateAccessLookback: TimeInterval = 72 * 3_600

    /// Whether a finished read is not the last word (`BackfillService` type doc, "Health allowed late"): it found no night that counts.
    /// HealthKit answers a refusal like an empty record, so Health may have been refused then, or sleep allowed without the heart rate
    /// that scores a night, and both can be allowed since. Not for a backfill that was never needed (`.notNeeded`: the history came with
    /// a backup), and not once a single night counted.
    ///
    /// A row from before scored nights were counted (`BackfillResourceProgress.scored` nil) goes by its nights alone.
    public static func looksAgain(after progress: BackfillProgress) -> Bool {
        guard progress.phase == .completed else { return false }
        let nights: BackfillResourceProgress = progress.recoveries
        return (nights.scored ?? nights.records) == 0
    }

    /// The window of that look, which ends now; nil where none is taken. The backfill's whole window where the read found no night (with
    /// nothing in Health that is a query or three), the last `lateAccessLookback` where it found nights that do not count.
    public static func lateAccessWindow(after progress: BackfillProgress, now: Date) -> Range<Date>? {
        guard looksAgain(after: progress) else { return nil }
        guard progress.recoveries.records > 0 else {
            return catchUpWindowStart(floor: progress.catchUpFloor, now: now)..<now
        }
        return now.addingTimeInterval(-lateAccessLookback)..<now
    }

    /// The progress of a backfill that starts over because a night counts now. Where the read had found nights, the daytime figures of
    /// their cycles are in the store as they were read then, perhaps without access: they are marked to be read again, by the re-read
    /// that exists for them (`appleSourceRevision`), at the run after the backfill's end.
    public static func lateAccessRestart(after finished: BackfillProgress, now: Date) -> BackfillProgress {
        var restarted: BackfillProgress = startedOver(after: finished, now: now)
        if finished.recoveries.records > 0 {
            restarted.appleSourceRevision = nil
            restarted.appleSourceCursor = nil
        }
        return restarted
    }

    /// A backfill that starts over, for nights read from HealthKit (no requests to pay for; what is stored comes back `.unchanged`): the
    /// window ends now and keeps the unlock catch-up's floor, and what `carryRevisions(from:)` names stays done. Also the restart after
    /// a limited history was opened (`BackfillService.reopenForWidenedHistory`).
    static func startedOver(after previous: BackfillProgress, now: Date) -> BackfillProgress {
        var progress = BackfillProgress(
            window: catchUpWindowStart(floor: previous.catchUpFloor, now: now)..<now, startedAt: now
        )
        progress.catchUpFloor = previous.catchUpFloor
        progress.carryRevisions(from: previous)
        return progress
    }
}
