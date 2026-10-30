import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// The `_snapshot` payload with the service's digest of the processed rows (30 October 2026, `StoredEngineSnapshot`): additive in
/// both directions. Runs on Linux (pure file); the service's use of it is in `EngineCheckpointTests` and `SettlementCoordinatorTests`.
@Suite("Stored engine snapshot: the digest key is additive")
struct StoredEngineSnapshotTests {

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    /// A real snapshot after 20 days (a small calibration budget), so every part of it has content.
    private static func snapshot() -> EngineSnapshot {
        let set = EngineFixtures.consecutiveDays(20)
        let rows = FeatureRowBuilder.rows(
            cycles: set.cycles, sleeps: set.sleeps, recoveries: set.recoveries, appleDailies: [:], labels: [:]
        )
        let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        return EngineRunner.replay(rows: rows, profile: profile, seed: 20_261_030, calibrationSimulations: 50, anchor: nil).snapshot
    }

    @Test("Without a digest the payload is the snapshot's own bytes")
    func noDigestKeepsTheBytes() throws {
        let snapshot = Self.snapshot()
        let payload = try Self.encoder.encode(StoredEngineSnapshot(snapshot: snapshot, observationsDigest: nil))
        #expect(payload == (try Self.encoder.encode(snapshot)))
    }

    @Test("With a digest: one more top-level key; the payload round-trips and still decodes as the engine's snapshot")
    func digestIsOneMoreKey() throws {
        let snapshot = Self.snapshot()
        let stored = StoredEngineSnapshot(snapshot: snapshot, observationsDigest: String(repeating: "ab", count: 32))
        let payload = try Self.encoder.encode(stored)
        #expect(try JSONDecoder().decode(StoredEngineSnapshot.self, from: payload) == stored)
        #expect(try JSONDecoder().decode(EngineSnapshot.self, from: payload) == snapshot, "readers of EngineSnapshot ignore the key")

        let keys = try #require(try JSONSerialization.jsonObject(with: payload) as? [String: Any]).keys
        let engineKeys = try #require(try JSONSerialization.jsonObject(with: try Self.encoder.encode(snapshot)) as? [String: Any]).keys
        #expect(Set(keys) == Set(engineKeys).union(["_observationsDigest"]))
        #expect(!engineKeys.contains("_observationsDigest"))
    }

    @Test("A payload written before 30 October 2026 (the snapshot alone) decodes with no digest")
    func olderPayloadHasNoDigest() throws {
        let snapshot = Self.snapshot()
        let decoded = try JSONDecoder().decode(StoredEngineSnapshot.self, from: try JSONEncoder().encode(snapshot))
        #expect(decoded.snapshot == snapshot)
        #expect(decoded.observationsDigest == nil)
    }
}
