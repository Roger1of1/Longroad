import Foundation
import ModelEngine

/// The payload of the `_snapshot` row (30 October 2026): the engine's snapshot, its keys at the top level as before, plus one key
/// of the service's own, `_observationsDigest`, the digest of the rows the snapshot was computed from (`EngineService` type doc,
/// "The snapshot's digest of the processed rows").
///
/// The change is additive both ways. A payload written before has no such key and decodes with `observationsDigest == nil`; every
/// reader that decodes `EngineSnapshot` from the payload (relabels, the first scored day, the weekly experiment analysis,
/// lr-inspect) ignores the key. The key starts with an underscore, so it cannot meet an engine property name, and a payload with no
/// digest encodes to the same bytes as the snapshot alone.
struct StoredEngineSnapshot: Sendable, Equatable, Codable {
    var snapshot: EngineSnapshot
    /// `FeatureRowDigest` of the unlabeled rows `rows[0...snapshot.lastDayIndex]` (`EngineService.observationsDigest`); nil in a
    /// payload written before 30 October 2026.
    var observationsDigest: String?

    private enum CodingKeys: String, CodingKey {
        case observationsDigest = "_observationsDigest"
    }

    init(snapshot: EngineSnapshot, observationsDigest: String?) {
        self.snapshot = snapshot
        self.observationsDigest = observationsDigest
    }

    /// The snapshot's own keys and the digest share one JSON object: both decode from the same decoder.
    init(from decoder: any Decoder) throws {
        snapshot = try EngineSnapshot(from: decoder)
        observationsDigest = try decoder.container(keyedBy: CodingKeys.self).decodeIfPresent(String.self, forKey: .observationsDigest)
    }

    /// Writes the snapshot's keys, then the digest into the same keyed container (a second request for a keyed container at one
    /// level returns the one already there).
    func encode(to encoder: any Encoder) throws {
        try snapshot.encode(to: encoder)
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(observationsDigest, forKey: .observationsDigest)
    }
}
