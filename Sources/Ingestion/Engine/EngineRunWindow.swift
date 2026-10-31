import Foundation
import Storage
import VitalsCore

/// The `engineRun` events of a reader's window without the rows that start before it (29 October 2026).
///
/// The acute notifications, the actions and the age inputs want each recent row's latest `engineRun` and took every event
/// recorded since the window start. A full replay (engine version, holiday table, a back-dated hardware change, a
/// birthday) stamps every day's event with its own time, so for a whole window's length afterwards each of them decoded the
/// entire history (N events of about 10 KB) at every settlement. These take the same events, recorded since the window
/// start, except those of rows that start before the window start less `rowMargin` (real cycles and the placeholder rows
/// between them, `FeatureRowLocator`): first the cycle IDs alone (no `detail` loaded), then the events of the IDs that
/// remain. In normal operation nothing is left out (a row is recorded on its own morning and the next); after a full
/// replay the older rows are. An event whose cycle the store does not have (a night deleted in Apple Health, a test's bare
/// event) is kept, as before.
public enum EngineRunWindow {
    /// How far before the window rows still count: a row's `engineRun` is recorded on its own morning and again on the next
    /// (the previous cycle closes then), so rows that start up to about a day and a half before the window have events in it.
    public static let rowMargin: TimeInterval = 2 * 86_400

    /// The window's events, from the store's cycles.
    public static func events(in store: VitalsStore, since from: Date) async throws -> [EventLogSnapshot] {
        try await events(in: store, cycles: try await store.cycles(from: .distantPast, to: .distantFuture), since: from)
    }

    /// The same with every cycle of the store already in hand (`VitalsStore.cycles(from: .distantPast, to: .distantFuture)`).
    /// In recording order, as `VitalsStore.events(kind:from:to:)`.
    public static func events(in store: VitalsStore, cycles: [CycleRecord], since from: Date) async throws -> [EventLogSnapshot] {
        let kind = EngineService.engineRunEventKind
        let locator = FeatureRowLocator(cycles: cycles)
        let earlierRows = locator.rowCycleIDs(from: .distantPast)
            .subtracting(locator.rowCycleIDs(from: from.addingTimeInterval(-rowMargin)))
        let recorded = try await store.cycleIDs(withEventKind: kind, recordedSince: from)
        guard !recorded.isDisjoint(with: earlierRows) else {
            return try await store.events(kind: kind, from: from, to: .distantFuture)
        }
        return try await store.events(kind: kind, cycleIDs: recorded.subtracting(earlierRows), recordedSince: from)
    }
}
