import Foundation
import SceneEngine
import Storage
import VitalsCore

/// Reads stored issued forecasts whole (31 October 2026; `IssuedForecast+SleepHistory`). A record stored without its sleep episodes
/// is joined with its `IssuedForecast.SleepHistory`, which the recorder keeps on the record's own cycle, so the histories of the
/// records' cycles are read first; a record whose history is not among them (a store assembled some other way) gets one read of
/// every history. A record whose history is missing or damaged stays without inputs: recomputation treats it like a record written
/// before LP6. Undecodable records are skipped, as everywhere else.
enum IssuedForecastLog {

    /// `events` (issued-forecast events, in their order) decoded and made whole.
    static func records(_ events: [EventLogSnapshot], store: VitalsStore) async throws -> [IssuedForecast] {
        let decoded: [IssuedForecast] = events.compactMap { try? CanonicalJSON.decode(IssuedForecast.self, from: $0.detail) }
        guard decoded.contains(where: \.awaitsSleepHistory) else { return decoded }
        let cycles = Set(events.map(\.cycleID))
        let localEvents: [EventLogSnapshot] = try await store.events(kind: IssuedForecast.SleepHistory.eventKind, cycleIDs: cycles)
        let local: [IssuedForecast.SleepHistory] = histories(localEvents)
        let resolved = IssuedForecast.resolvingSleepHistories(decoded, histories: local)
        guard resolved.contains(where: \.awaitsSleepHistory) else { return resolved }
        let every: [IssuedForecast.SleepHistory] = histories(try await store.events(kind: IssuedForecast.SleepHistory.eventKind))
        return IssuedForecast.resolvingSleepHistories(resolved, histories: every)
    }

    /// Every stored issued forecast, made whole, in record order.
    static func all(store: VitalsStore) async throws -> [IssuedForecast] {
        try await records(try await store.events(kind: IssuedForecast.eventKind), store: store)
    }

    /// The decodable histories among `events`.
    static func histories(_ events: [EventLogSnapshot]) -> [IssuedForecast.SleepHistory] {
        events.compactMap { try? CanonicalJSON.decode(IssuedForecast.SleepHistory.self, from: $0.detail) }
    }
}
