import Foundation
import Ingestion
import os
import Storage

/// Prunes the superseded `engineRun` and `dailyReport` rows once a week (the data review's D3; Roger, 9 November 2026:
/// "清理旧记录加索引"; `SupersededEventPruner`, rule in `SupersededEvents`). It runs where the other store maintenance runs, the
/// weekly jobs after a successful settlement: in the pipeline's pass, so inside its background-task assertion
/// (`PipelineBackgroundAssertions`), on the store's actor off the main thread, after that pass's replay and report rebuild, and
/// last, after every weekly job that reads the event log. The launch compaction is no place for it: that runs before the container
/// opens, on a plain SQLite connection with a half-second budget, and the decisions need SwiftData and the report decoders.
///
/// Each run examines only the cycles with a row recorded since the last completed run's `examinedBefore`
/// (`AppCoreConstants.WeeklyJobs.eventPruneExaminedBeforeKey`, App Group defaults): a cycle without one cannot have gained a
/// superseded row. Without the key (the first run, after Delete All Data, after a backup import, which clears it with this job's
/// week: `BackupImport`) every cycle is examined. Idempotent: a second run removes nothing. A failure or a cancellation is thrown,
/// so the runner leaves the week unrecorded, the key stays where it was, and the next settlement runs it again.
public struct SupersededEventPruneJob: WeeklyJob {
    public static let jobID = "supersededEventPrune"

    public var id: String { Self.jobID }
    public var everyWeeks: Int { 1 }

    private let store: VitalsStore
    private let defaults: SharedDefaults
    private let now: @Sendable () -> Date
    private static let logger = Logger(subsystem: "com.longroad.app", category: "store")

    public init(store: VitalsStore, defaults: SharedDefaults, now: @escaping @Sendable () -> Date) {
        self.store = store
        self.defaults = defaults
        self.now = now
    }

    public func run(weekIndex: Int) async throws {
        let key = AppCoreConstants.WeeklyJobs.eventPruneExaminedBeforeKey
        let since = (defaults.defaults.object(forKey: key) as? Double).map { Date(timeIntervalSince1970: $0) }
        let outcome = try await SupersededEventPruner.prune(store: store, now: now(), since: since)
        defaults.defaults.set(outcome.examinedBefore.timeIntervalSince1970, forKey: key)
        Self.logger.info(
            "Week \(weekIndex, privacy: .public): \(outcome.engineRunsRemoved, privacy: .public) engineRun and \(outcome.reportsRemoved, privacy: .public) dailyReport rows pruned"
        )
    }
}
