import Foundation
import os
import SwiftData
import VitalsCore

/// Apple nights deleted in Apple Health (29 October 2026).
extension VitalsStore {

    /// Removes Apple nights that Apple Health no longer has, in one save (`AppleNightlyReader` asks after a read whose
    /// coverage shows them gone, `AppleNightRead.Coverage.showsDeleted`):
    /// - each night's `appleNight` row and what the settlement stored from it under its cycle ID: the cycle, its recovery,
    ///   its main sleep and naps (sleep IDs `<cycle ID>-…`, `AppleNightAssembler`), the daytime aggregate keyed by it and
    ///   its settlement row. The event log keeps its entries (append-only); the readers that ask by rows no longer see them.
    /// - the night before each removed one (the latest remaining `appleNight` that starts earlier) is restamped with `at`
    ///   (`AppleNightRecord.restamped`): the removed night closed that night's cycle, so the cycle the reader assembles from
    ///   it now (closed by the next night, or open again) comes out newer than the stored one. The next ingest of it is
    ///   `.replaced`, which is how a settlement replays the engine from there (`SettlementCoordinator`). A stamp already at
    ///   or after `at` is left as it is.
    ///
    /// Only Apple cycle IDs are taken (`AppleNightRecord.isAppleNight`); IDs with no stored night do nothing. Returns the
    /// cycle IDs of the restamped nights.
    @discardableResult
    public func removeAppleNights(_ cycleIDs: Set<CycleID>, restampingPredecessorsAt at: Date) throws -> Set<CycleID> {
        let ids = cycleIDs.filter(AppleNightRecord.isAppleNight).map(\.rawValue).sorted()
        guard !ids.isEmpty else { return [] }
        let nightKind = ObservationKind.appleNight.rawValue
        let nights = try modelContext.fetch(FetchDescriptor<RawObservationRecord>(
            predicate: #Predicate { $0.kind == nightKind && ids.contains($0.externalID) }
        ))
        guard !nights.isEmpty else { return [] }
        noteObservationsChanged()
        let removed = nights.map(\.externalID)
        let onsets = nights.map(\.observedAt)

        let keyedKinds = [ObservationKind.cycle, .recovery, .appleDaily].map(\.rawValue)
        for row in try modelContext.fetch(FetchDescriptor<RawObservationRecord>(
            predicate: #Predicate { keyedKinds.contains($0.kind) && removed.contains($0.externalID) }
        )) {
            modelContext.delete(row)
        }
        let sleepKind = ObservationKind.sleep.rawValue
        for id in removed {
            let prefix = id + "-"
            for row in try modelContext.fetch(FetchDescriptor<RawObservationRecord>(
                predicate: #Predicate { $0.kind == sleepKind && $0.externalID.starts(with: prefix) }
            )) {
                modelContext.delete(row)
            }
        }
        for row in try modelContext.fetch(FetchDescriptor<DailySettlement>(predicate: #Predicate { removed.contains($0.cycleID) })) {
            modelContext.delete(row)
        }
        for night in nights { modelContext.delete(night) }

        var restamped: Set<CycleID> = []
        for onset in onsets {
            var descriptor = FetchDescriptor<RawObservationRecord>(
                predicate: #Predicate { $0.kind == nightKind && $0.observedAt < onset && !removed.contains($0.externalID) },
                sortBy: [SortDescriptor(\.observedAt, order: .reverse)]
            )
            descriptor.fetchLimit = 1
            guard let previous = try modelContext.fetch(descriptor).first, previous.sourceUpdatedAt < at else { continue }
            let record: AppleNightRecord
            do {
                record = try JSONDecoder().decode(AppleNightRecord.self, from: previous.payload)
            } catch {
                // Its cycle stays as stored until the night is read again with new content; the removal itself goes ahead.
                Logger(subsystem: "com.longroad.app", category: "store").error(
                    "appleNight \(previous.externalID, privacy: .private(mask: .hash)) could not be decoded for restamping: \(String(describing: error), privacy: .public)"
                )
                continue
            }
            previous.payload = try JSONEncoder().encode(record.restamped(at: at))
            previous.sourceUpdatedAt = at
            previous.fetchedAt = at
            restamped.insert(record.cycleID)
        }
        try modelContext.save()
        return restamped
    }
}
