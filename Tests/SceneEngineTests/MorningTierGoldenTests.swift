import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// LP4 (design `docs/plans/2026-10-22-lp4-scene-axes-design.md` §8 test 1): the default spirit policy must compose bit-identically
/// before and after the current-energy axis is added. `goldenHash` was computed on `42d4441` (SceneEngine 3.8.0), before any LP4
/// type or `SceneInputs` field existed, over the named grid below: FNV-1a 64 of the `SceneSnapshotCodec` bytes of every composed
/// snapshot, in grid order.
///
/// The grid stays off libm: the body state is set directly instead of being smoothed (`BodyShapeSmoother.update` calls `pow`), and
/// the composer itself only adds, multiplies, divides and compares. The bytes are therefore the same on Linux and macOS, unlike the
/// forecast fingerprints (`ForecastVersionParityTests`), which hash `exp` and `cos` results.
@Suite("LP4: the morning-tier composition is pinned")
struct MorningTierGoldenTests {

    /// Recorded on `42d4441` (before LP4).
    static let goldenHash: UInt64 = 0x17f1_5e35_4c30_9944
    static let goldenCount = 90

    /// Smoothed Δ −3 without calling the smoother.
    static func body(delta: Double?) -> BodyShapeState {
        var state = BodyShapeState()
        state.smoothedDelta = delta
        state.lastWeekIndex = delta == nil ? nil : 2
        return state
    }

    /// Tier × settlement state × session/posture. Every case keeps the scene's other inputs fixed except where named.
    static func grid() -> [(name: String, inputs: SceneInputs)] {
        let tiers: [(String, StatusTier?)] = [("go", .go), ("steady", .steady), ("care", .care), ("recover", .recover), ("nil", nil)]
        let states: [(String, (StatusTier?) -> SettlementFacts)] = [
            ("scored", { SceneFixtures.facts(statusTier: $0) }),
            ("provisional", { SceneFixtures.facts(statusTier: $0, isProvisional: true) }),
            ("unscored", { SceneFixtures.facts(statusTier: $0, isScored: false) }),
            ("travel", { SceneFixtures.facts(statusTier: $0, isTravel: true) }),
            ("noSleepRecord", { SceneFixtures.facts(statusTier: $0, hasSleepRecord: false) }),
            ("calibrating", { SceneFixtures.facts(statusTier: $0, isAgeCalibrating: true, ageDisplayDelta: nil, ageHalfWidth: 2.25) }),
        ]
        let contexts: [(String, SessionOverride?, ActivityRecognizerState, Weather?)] = [
            ("seated20", nil, SceneFixtures.sedentaryActivity(sinceMinutesAgo: 20), .clear),
            ("seated5Rain", nil, SceneFixtures.sedentaryActivity(sinceMinutesAgo: 5), .rain),
            ("readingSession", .reading, SceneFixtures.sedentaryActivity(sinceMinutesAgo: 20), .cloudy),
        ]
        var cases: [(String, SceneInputs)] = []
        for (tierName, tier) in tiers {
            for (stateName, facts) in states {
                for (contextName, session, activity, weather) in contexts {
                    let inputs = SceneFixtures.inputs(
                        facts: facts(tier), activity: activity, exerciseRecovery: 0.0625, weather: weather,
                        body: body(delta: stateName == "calibrating" ? nil : -3), session: session, subtitle: "\(tierName)/\(stateName)"
                    )
                    cases.append(("\(tierName).\(stateName).\(contextName)", inputs))
                }
            }
        }
        return cases
    }

    /// The snapshot bytes the app would write for this composition (no timelines; generated at `now`).
    static func bytes(_ parameters: SceneParameters, at now: Date) throws -> Data {
        try SceneSnapshotCodec.encode(SceneSnapshot(
            base: parameters, generatedAt: now, weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil,
            eveningSubtitle: nil
        ))
    }

    static func fnv1a(_ chunks: [Data]) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for chunk in chunks {
            for byte in chunk {
                hash ^= UInt64(byte)
                hash = hash &* 0x0000_0100_0000_01b3
            }
        }
        return hash
    }

    static func hash(_ cases: [(name: String, inputs: SceneInputs)]) throws -> UInt64 {
        try fnv1a(cases.map { try bytes(SceneComposer.compose($0.inputs), at: $0.inputs.now) })
    }

    @Test("The grid composes to the bytes recorded before LP4")
    func goldenHashUnchanged() throws {
        let cases = Self.grid()
        #expect(cases.count == Self.goldenCount)
        #expect(try Self.hash(cases) == Self.goldenHash)
    }

    @Test("On the grid, spirit is the morning tier's vector and the slope's tier (the coupled mapping)")
    func spiritIsTheMorningTier() {
        for (name, inputs) in Self.grid() {
            let composed = SceneComposer.compose(inputs)
            let tier = inputs.facts.effectiveStatusTier
            #expect(composed.spirit == SpiritMapper.spirit(for: tier), "\(name)")
            #expect(composed.slopeTier == SlopeTier(tier: tier), "\(name)")
        }
    }
}
