import Foundation
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import Ingestion

extension EngineFixtures {
    /// A hand-placed snapshot as the service stores it over `store`'s records (`StoredEngineSnapshot`, 30 October 2026): with the
    /// digest of the unlabeled rows up to its `lastDayIndex`, built as the service builds them with its default holidays and no
    /// hardware changes. Without the digest the service checks the snapshot from the checkpoints before it advances
    /// (`EngineReplayReason.processedRowsChanged`).
    static func storedSnapshotPayload(_ snapshot: EngineSnapshot, over store: VitalsStore) async throws -> Data {
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        let dailies = try await store.appleDailies(from: .distantPast, to: .distantFuture)
        let rows = FeatureRowBuilder.rows(
            cycles: cycles, sleeps: try await store.sleeps(from: .distantPast, to: .distantFuture),
            recoveries: try await store.recoveries(forCycles: cycles.map(\.cycleID)),
            appleDailies: Dictionary(dailies.map { ($0.cycleID, $0) }, uniquingKeysWith: { _, newer in newer }), labels: [:]
        )
        let digest = try #require(EngineService.observationsDigest(of: rows, through: snapshot.lastDayIndex))
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(StoredEngineSnapshot(snapshot: snapshot, observationsDigest: digest))
    }

    /// Whether a stored `_snapshot` payload is `reference` byte for byte, plus the service's digest key: the payload decodes with a
    /// digest, and encoding `reference` with that digest gives the payload's bytes (`.sortedKeys`, as the service writes it).
    static func storedPayload(_ payload: Data, isByteForByte reference: EngineSnapshot) throws -> Bool {
        let stored = try JSONDecoder().decode(StoredEngineSnapshot.self, from: payload)
        guard let digest = stored.observationsDigest else { return false }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(StoredEngineSnapshot(snapshot: reference, observationsDigest: digest)) == payload
    }
}
