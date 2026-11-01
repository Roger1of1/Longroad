import Foundation
import os
import Storage

/// Prunes SwiftData's change history once a week (research ST-3 follow-up, 1 November 2026). The store logs every write (which
/// row of which model changed, and when; no health value), about 13 transactions a morning, and nothing in the app reads the
/// log, so without pruning it grows for as long as the app is used (about 1.1 MB after two years). The job deletes the
/// transactions older than `AppCoreConstants.WeeklyJobs.historyRetention` (`VitalsStore.pruneChangeHistory(before:)`).
///
/// A week is kept, not nothing: a process that reads history (none today; the widget opens the store read-only and keeps no
/// history token) would then never lose a transaction it has not read yet. Idempotent: a second run the same week deletes only
/// what aged past the cutoff since. A failure is thrown, so the runner leaves the week unrecorded and the next settlement retries.
public struct StoreHistoryPruneJob: WeeklyJob {
    public static let jobID = "storeHistoryPrune"

    public var id: String { Self.jobID }
    public var everyWeeks: Int { 1 }

    private let store: VitalsStore
    private let now: @Sendable () -> Date
    private static let logger = Logger(subsystem: "com.longroad.app", category: "store")

    public init(store: VitalsStore, now: @escaping @Sendable () -> Date) {
        self.store = store
        self.now = now
    }

    public func run(weekIndex: Int) async throws {
        let cutoff = now().addingTimeInterval(-AppCoreConstants.WeeklyJobs.historyRetention)
        try await store.pruneChangeHistory(before: cutoff)
        Self.logger.info("Change history before \(cutoff.formatted(.iso8601), privacy: .public) pruned (week \(weekIndex, privacy: .public))")
    }
}
