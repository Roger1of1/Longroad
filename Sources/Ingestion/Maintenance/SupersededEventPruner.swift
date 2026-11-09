import Foundation
import Insights
import os
import Storage

/// Removes the superseded `engineRun` and `dailyReport` rows from the store (the data review's D3; Roger, 9 November 2026:
/// "清理旧记录加索引"). Which rows: `SupersededEvents`, whose type doc lists every reader the rule keeps whole. How: one store call
/// per batch of cycles (`VitalsStore.removeEvents`, which reads, decides and deletes with one save, all or nothing), so other
/// store work runs between the batches and an interrupted prune leaves whole batches behind; the next run finishes it. A
/// cancelled task stops at the next batch (`CancellationError`). AppCore runs it weekly after a settlement, in the pipeline's
/// pass and its background-task assertion (`SupersededEventPruneJob`).
public enum SupersededEventPruner {

    private static let logger = Logger(subsystem: "com.longroad.app", category: "store")

    /// Cycles per store call: an `engineRun` batch loads about one detail per cycle (the newest), a report batch every report of
    /// its cycles.
    static let engineRunBatch = 200
    static let reportBatch = 50

    /// What one run removed.
    public struct Outcome: Sendable, Equatable {
        public let engineRunsRemoved: Int
        public let reportsRemoved: Int
        /// Rows recorded before this were examined (now less `SupersededEvents.keepRecent`). A later run may pass it as `since`:
        /// a cycle with no row recorded since cannot have gained a superseded one.
        public let examinedBefore: Date

        public init(engineRunsRemoved: Int, reportsRemoved: Int, examinedBefore: Date) {
            self.engineRunsRemoved = engineRunsRemoved
            self.reportsRemoved = reportsRemoved
            self.examinedBefore = examinedBefore
        }
    }

    /// Prunes the store at `now`. `since`: examine only the cycles with a row of the kind recorded at or after it (an earlier
    /// run's `examinedBefore`); nil examines every cycle (the first run, and after a backup import, which can bring older rows).
    public static func prune(store: VitalsStore, now: Date, since: Date? = nil) async throws -> Outcome {
        let cutoff = now.addingTimeInterval(-SupersededEvents.keepRecent)
        let engineRuns = try await remove(
            kind: EngineService.engineRunEventKind, reading: [], batch: engineRunBatch, since: since, store: store
        ) { cycleID, recordedAt, detail, _ in
            SupersededEvents.engineRunsToRemove(cycleID: cycleID, recordedAt: recordedAt, cutoff: cutoff, detail: detail)
        }
        let reports = try await remove(
            kind: DailyReport.eventKind, reading: [ReportShown.eventKind], batch: reportBatch, since: since, store: store
        ) { _, recordedAt, detail, context in
            let marks = (context[ReportShown.eventKind] ?? []).map { (recordedAt: $0.recordedAt, detail: $0.detail) }
            return SupersededEvents.reportsToRemove(recordedAt: recordedAt, detail: detail, shownMarks: marks, cutoff: cutoff)
        }
        if engineRuns > 0 || reports > 0 {
            logger.notice("Superseded rows pruned: \(engineRuns, privacy: .public) engineRun, \(reports, privacy: .public) dailyReport")
        }
        return Outcome(engineRunsRemoved: engineRuns, reportsRemoved: reports, examinedBefore: cutoff)
    }

    private static func remove(
        kind: String, reading contextKinds: [String], batch: Int, since: Date?, store: VitalsStore,
        decide: @escaping @Sendable (String, [Date], (Int) -> Data, [String: [EventLogSnapshot]]) throws -> [Int]
    ) async throws -> Int {
        let cycles: Set<String>
        if let since {
            cycles = try await store.cycleIDs(withEventKind: kind, recordedSince: since)
        } else {
            cycles = try await store.cycleIDs(withEventKind: kind)
        }
        var removed = 0
        for ids in SupersededEvents.batches(cycles, size: batch) {
            try Task.checkCancellation()
            removed += try await store.removeEvents(kind: kind, cycleIDs: ids, reading: contextKinds, decide: decide)
        }
        return removed
    }
}
