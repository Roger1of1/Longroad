import Foundation
import Storage
import VitalsCore

/// The `engineRun` events of a reader's window, asked by the window's rows rather than by recording time alone
/// (29 October 2026).
///
/// The acute notifications, the actions and the age inputs want each recent row's latest `engineRun` and took every event
/// recorded since the window start. A full replay (engine version, holiday table, a back-dated hardware change, a
/// birthday) stamps every day's event with its own time, so for a whole window's length afterwards each of them decoded the
/// entire history (N events of about 10 KB) at every settlement. These read the events of the rows that start at or after
/// the window start less `rowMargin` (real cycles and the placeholder rows between them, `FeatureRowLocator`), recorded since
/// the window start: in normal operation the same events as before, and the same latest event per row. Left out are only
/// rows that started earlier and were recorded again by a later run.
public enum EngineRunWindow {
    /// How far before the window rows still count: a row's `engineRun` is recorded on its own morning and again on the next
    /// (the previous cycle closes then), so rows that start up to about a day and a half before the window have events in it.
    public static let rowMargin: TimeInterval = 2 * 86_400

    /// The window's events, from the store's cycles.
    public static func events(in store: VitalsStore, since from: Date) async throws -> [EventLogSnapshot] {
        let rowsFrom = from.addingTimeInterval(-rowMargin)
        var cycles = try await store.cycles(from: rowsFrom, to: .distantFuture)
        if let reference = try await store.latestCycle(before: rowsFrom) {
            cycles.insert(reference, at: 0)
        }
        return try await events(in: store, cycles: cycles, since: from)
    }

    /// The window's events from cycles the caller holds already; they must include the last cycle that starts before
    /// `from − rowMargin` (the row containing it). In recording order, as `VitalsStore.events(kind:from:to:)`.
    public static func events(in store: VitalsStore, cycles: [CycleRecord], since from: Date) async throws -> [EventLogSnapshot] {
        let ids = FeatureRowLocator(cycles: cycles).rowCycleIDs(from: from.addingTimeInterval(-rowMargin))
        return try await store.events(kind: EngineService.engineRunEventKind, cycleIDs: ids, recordedSince: from)
    }
}
