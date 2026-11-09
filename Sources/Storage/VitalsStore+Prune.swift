import Foundation
import SwiftData

/// Removing superseded event rows (the data review's D3; Roger, 9 November 2026: "清理旧记录加索引"). The event log is otherwise
/// append-only: these rows go because a newer row of the same cycle replaced them for every reader, which the caller decides
/// (Ingestion's `SupersededEvents`, applied by `SupersededEventPruner`). Storage only reads, hands over and deletes.
extension VitalsStore {

    /// Reads the rows of `kind` for `cycleIDs` (one batch: at most a few hundred cycles), lets `decide` name the ones to remove for
    /// each cycle that has more than one, deletes them and saves once: all or nothing. Returns how many rows went.
    ///
    /// `decide` gets the cycle, its rows' recording times in recording order (ties in the store's order, as every reader gets
    /// them), a reader of a row's detail by position, and the cycle's events of `contextKinds` by kind (in recording order); it
    /// returns positions. The read fetches only the cycles and times (`propertiesToFetch`), so a detail is loaded only when
    /// `decide` asks for it: the older copies of a replayed `engineRun` (about 10 KB each) are never read. Everything runs on this
    /// actor with no suspension point, so no write can come between the read and the deletion, and a row appended by a later
    /// call is never removed by this one. A failed save rolls the deletions back and throws.
    ///
    /// The memos that follow the event log (`latestDegradationReason`, `nightSourceTimeline`) are cleared when `kind` is theirs;
    /// the prune itself never names those kinds.
    @discardableResult
    public func removeEvents(
        kind: String, cycleIDs: [String], reading contextKinds: [String] = [],
        decide: @Sendable (
            _ cycleID: String, _ recordedAt: [Date], _ detail: (Int) -> Data, _ context: [String: [EventLogSnapshot]]
        ) throws -> [Int]
    ) throws -> Int {
        guard !cycleIDs.isEmpty else { return 0 }
        let ids = cycleIDs
        var descriptor = FetchDescriptor<EventLogRecord>(
            predicate: #Predicate { $0.kind == kind && ids.contains($0.cycleID) }, sortBy: [SortDescriptor(\.recordedAt)]
        )
        descriptor.propertiesToFetch = [\.cycleID, \.recordedAt]
        var rowsByCycle: [String: [EventLogRecord]] = [:]
        for row in try modelContext.fetch(descriptor) {
            rowsByCycle[row.cycleID, default: []].append(row)
        }
        let candidates = Set(rowsByCycle.filter { $0.value.count > 1 }.keys)
        guard !candidates.isEmpty else { return 0 }
        var context: [String: [String: [EventLogSnapshot]]] = [:]
        for contextKind in contextKinds {
            for event in try events(kind: contextKind, cycleIDs: candidates) {
                context[event.cycleID, default: [:]][contextKind, default: []].append(event)
            }
        }
        var removed = 0
        for cycleID in candidates.sorted() {
            guard let rows = rowsByCycle[cycleID] else { continue }
            let positions = try decide(cycleID, rows.map(\.recordedAt), { rows[$0].detail }, context[cycleID] ?? [:])
            for position in Set(positions) where rows.indices.contains(position) {
                modelContext.delete(rows[position])
                removed += 1
            }
        }
        guard removed > 0 else { return 0 }
        if kind == EventLogEntry.degradedKind {
            forgetDegradationReasons()
            try forgetWhoopReauthorizationState(in: modelContext)
        }
        if kind == EventLogEntry.nightSourceSwitchKind {
            forgetNightSourceTimeline()
        }
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            throw error
        }
        return removed
    }
}
