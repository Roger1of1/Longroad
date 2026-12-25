import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// LP4 (design `docs/plans/2026-10-22-lp4-scene-axes-design.md` §8 test 1): the default spirit policy must compose bit-identically
/// before and after the current-energy axis is added. `recordedBeforeLP4Hash` was computed on `42d4441` (SceneEngine 3.8.0), before
/// any LP4 type or `SceneInputs` field existed, over the named grid below: FNV-1a 64 of the `SceneSnapshotCodec` bytes of every
/// composed snapshot, in grid order. `goldenHash` is the same grid under SceneEngine 3.15.0 (the figure is never faded);
/// `goldenHashWithFade` under 3.10.0 (the figure-color decision) to 3.14.0.
///
/// The grid stays off libm: the body state is set directly instead of being smoothed (`BodyShapeSmoother.update` calls `pow`), and
/// the composer itself only adds, multiplies, divides and compares. The bytes are therefore the same on Linux and macOS, unlike the
/// forecast fingerprints (`ForecastVersionParityTests`), which hash `exp` and `cos` results.
@Suite("LP4: the morning-tier composition is pinned")
struct MorningTierGoldenTests {

    /// Recorded on `42d4441` (before LP4, SceneEngine 3.8.0). SceneEngine 3.10.0 (9 November 2026, Roger: the figure is in color
    /// whenever there is data of today) drops `figureSketch` from the grid's 15 calibrating cases and changes nothing else, which
    /// `goldenHashUnchanged` checks by putting the flag back and hashing again (`legacyCalibrationSketch`).
    static let recordedBeforeLP4Hash: UInt64 = 0x17f1_5e35_4c30_9944
    /// The same grid under SceneEngine 3.10.0 to 3.14.0, computed on Linux on 9 November 2026 from this source and confirmed by the
    /// Mac rounds since. SceneEngine 3.15.0 (25 December 2026, D-UI-25) draws the grid's 15 calibrating cases (half-width 2.25) at
    /// full strength instead of 0.85 and changes nothing else, which `goldenHashUnchanged` checks by putting the fade back
    /// (`legacyFade`).
    static let goldenHashWithFade: UInt64 = 0x4310_ccbc_4c3a_bea7
    /// The same grid under SceneEngine 3.15.0, computed on Linux on 25 December 2026 from this source. The grid stays off libm (see
    /// the type doc), so the bytes are the same on macOS; the Mac round confirms it.
    static let goldenHash: UInt64 = 0xf3f3_79cb_8d17_0ba9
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

    /// The version the golden was recorded under. Every composition carries `SceneEngine.version` (`SceneParameters.sceneVersion`),
    /// so a bump for an unrelated change (3.9.0, the pose's time changes on the snapshot timeline) would move the hash without any
    /// change in the picture: the bytes are taken with the version string pinned, and the composition itself is what is compared.
    static let recordedVersion = "3.8.0"

    /// The snapshot bytes the app would write for this composition (no timelines; generated at `now`), under `recordedVersion`.
    /// `addingSketch`: flags put back before encoding (the 3.9.0 calibration sketch, `hash(_:legacyCalibrationSketch:legacyFade:)`),
    /// and `opacity` the figure's opacity instead of the composition's (the fade before 3.15.0). The spirit reading is kept (nil
    /// under `.morningTier`, so those bytes are the recorded ones).
    static func bytes(
        _ parameters: SceneParameters, at now: Date, addingSketch: SketchFlags = [], opacity: Double? = nil
    ) throws -> Data {
        let pinned = SceneParameters(
            slopeTier: parameters.slopeTier, position: parameters.position, projectedPosition: parameters.projectedPosition,
            weather: parameters.weather, body: parameters.body, spirit: parameters.spirit, posture: parameters.posture,
            keyframePhase: parameters.keyframePhase, sketch: parameters.sketch.union(addingSketch),
            figureOpacity: opacity ?? parameters.figureOpacity,
            subtitle: parameters.subtitle, ageLine: parameters.ageLine, sceneVersion: recordedVersion,
            spiritReading: parameters.spiritReading, figureAge: parameters.figureAge, figureAgeCause: parameters.figureAgeCause
        )
        return try SceneSnapshotCodec.encode(SceneSnapshot(
            base: pinned, generatedAt: now, weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil,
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

    /// The figure's opacity as SceneEngine 3.0.0 to 3.14.0 composed it: full up to a body-age half-width of 1.5 years, 0.7 from 3,
    /// a straight line between; full with body age off.
    static func fade(_ facts: SettlementFacts) -> Double {
        guard !facts.bodyAgeOptOut, facts.ageHalfWidth.isFinite else { return 1 }
        let alpha: Double = 1 - 0.3 * (facts.ageHalfWidth - 1.5) / (3.0 - 1.5)
        return min(1, max(0.7, alpha))
    }

    /// `legacyCalibrationSketch`: put `figureSketch` back on every calibrating case (body age not turned off), as SceneEngine 3.9.0
    /// and earlier composed it. `legacyFade`: put the figure's fade back (`fade(_:)`), as 3.14.0 and earlier composed it.
    static func hash(
        _ cases: [(name: String, inputs: SceneInputs)], legacyCalibrationSketch: Bool = false, legacyFade: Bool = false
    ) throws -> UInt64 {
        try fnv1a(cases.map { item in
            let facts = item.inputs.facts
            let legacy: SketchFlags = legacyCalibrationSketch && facts.isAgeCalibrating && !facts.bodyAgeOptOut ? .figureSketch : []
            return try bytes(
                SceneComposer.compose(item.inputs), at: item.inputs.now, addingSketch: legacy,
                opacity: legacyFade ? fade(facts) : nil
            )
        })
    }

    @Test("The grid composes to the bytes recorded before LP4, but for 3.10.0's calibrating figure in color and 3.15.0's without a fade")
    func goldenHashUnchanged() throws {
        let cases = Self.grid()
        #expect(cases.count == Self.goldenCount)
        let current = try Self.hash(cases)
        #expect(current == Self.goldenHash, "0x\(String(current, radix: 16))")
        #expect(cases.allSatisfy { SceneComposer.compose($0.inputs).figureOpacity == 1 })
        // Nothing but the fade changed in 3.15.0, and nothing but the calibration sketch in 3.10.0.
        #expect(try Self.hash(cases, legacyFade: true) == Self.goldenHashWithFade)
        #expect(try Self.hash(cases, legacyCalibrationSketch: true, legacyFade: true) == Self.recordedBeforeLP4Hash)
        let calibrating = cases.filter { $0.inputs.facts.isAgeCalibrating }
        #expect(calibrating.count == 15)
        #expect(calibrating.allSatisfy { !SceneComposer.compose($0.inputs).sketch.contains(.figureSketch) })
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

    // MARK: - LP4 Steps A–B: populated current-energy inputs change nothing under the default policy

    /// The same case with every LP4 input populated (a fresh answer that would read drained, a recorded nap, the horizon and a
    /// predicted timeline) and the policy left at its default.
    static func withCurrentEnergy(_ inputs: SceneInputs, policy: SpiritPolicy = .morningTier) -> SceneInputs {
        let now = inputs.now
        return SceneInputs(
            facts: inputs.facts, ladder: inputs.ladder, stepsNow: inputs.stepsNow, stepRatePerMinute120: inputs.stepRatePerMinute120,
            activity: inputs.activity, exerciseRecovery: inputs.exerciseRecovery, weather: inputs.weather, body: inputs.body,
            session: inputs.session, subtitle: inputs.subtitle, now: now, habitualBedtime: inputs.habitualBedtime,
            spiritPolicy: policy,
            currentEnergy: [
                CurrentEnergyReport(
                    value: 1, observedAt: now.addingTimeInterval(-600), availableAt: now.addingTimeInterval(-600), surface: "app",
                    questionVersion: 1, recordID: "feel.golden"
                ),
            ],
            knownSleepStarts: [now.addingTimeInterval(-7_200)],
            spiritHorizon: now.addingTimeInterval(18 * 3_600),
            predictedSpirit: [
                SpiritTransition(at: now.addingTimeInterval(-3 * 3_600), band: .high),
                SpiritTransition(at: now.addingTimeInterval(-3_600), band: .low),
            ]
        )
    }

    @Test("Default policy with every LP4 input populated: the same bytes as without them (snapshot byte-identical, golden hash)")
    func populatedInputsUnchanged() throws {
        let cases = Self.grid().map { ($0.name, Self.withCurrentEnergy($0.inputs)) }
        #expect(cases.allSatisfy { $0.1.spiritPolicy == .morningTier && !$0.1.currentEnergy.isEmpty })
        #expect(try Self.hash(cases) == Self.goldenHash)
        // Case by case as well, so a failure names the case.
        for (name, inputs) in Self.grid() {
            let legacy = try Self.bytes(SceneComposer.compose(inputs), at: inputs.now)
            let populated = try Self.bytes(SceneComposer.compose(Self.withCurrentEnergy(inputs)), at: inputs.now)
            #expect(legacy == populated, "\(name)")
        }
    }

    @Test("Under .currentEnergy the same grid draws the answer (drained) and keeps every other field")
    func currentEnergyChangesOnlySpirit() {
        for (name, inputs) in Self.grid() {
            let legacy = SceneComposer.compose(inputs)
            let switched = SceneComposer.compose(Self.withCurrentEnergy(inputs, policy: .currentEnergy))
            #expect(switched.spirit == SceneConstants.Scene.SpiritByTier.recover, "\(name)")
            #expect(switched.slopeTier == legacy.slopeTier && switched.sketch == legacy.sketch, "\(name)")
            #expect(switched.posture == legacy.posture && switched.weather == legacy.weather, "\(name)")
            #expect(switched.body == legacy.body && switched.position == legacy.position, "\(name)")
            #expect(switched.figureOpacity == legacy.figureOpacity && switched.ageLine == legacy.ageLine, "\(name)")
            #expect(switched.sceneVersion == legacy.sceneVersion, "\(name)")
        }
    }

    // MARK: - LP4 Step C (SceneEngine 3.11.0): the .currentEnergy fingerprint next to the legacy one

    /// The grid under `.currentEnergy` with every LP4 input populated (`withCurrentEnergy`), FNV-1a 64 of the same snapshot bytes
    /// (version pinned as above, the spirit reading included). Computed on Linux on 25 December 2026 from this source (SceneEngine
    /// 3.15.0); the grid stays off libm (the prediction is given as transitions), so the bytes are the same on macOS; the Mac round
    /// confirms it. `currentEnergyHashWithFade`: the same under 3.11.0 to 3.14.0, reproduced with the fade put back.
    static let currentEnergyHash: UInt64 = 0x248e_2897_f8a6_d582
    static let currentEnergyHashWithFade: UInt64 = 0x78c6_9e49_69b0_6a02

    @Test("Step C: the grid under .currentEnergy composes to its recorded bytes; the .morningTier rollback still gives the legacy hash")
    func currentEnergyGolden() throws {
        let switched = Self.grid().map { ($0.name, Self.withCurrentEnergy($0.inputs, policy: .currentEnergy)) }
        let hash = try Self.hash(switched)
        #expect(hash == Self.currentEnergyHash, "0x\(String(hash, radix: 16))")
        #expect(try Self.hash(switched, legacyFade: true) == Self.currentEnergyHashWithFade)
        #expect(hash != Self.goldenHash)
        let rollback = Self.grid().map { ($0.name, Self.withCurrentEnergy($0.inputs, policy: .morningTier)) }
        #expect(try Self.hash(rollback) == Self.goldenHash)
        // Every switched case draws the answer's reading (drained, valid for another 2 h 50 min) and carries it.
        for (name, inputs) in switched {
            let composed = SceneComposer.compose(inputs)
            #expect(composed.spiritReading?.source == .reported && composed.spiritReading?.band == .drained, "\(name)")
        }
    }

    @Test("SceneInputs encoding: defaults add no keys (old encodings decode with the defaults); populated fields round-trip")
    func inputsCodecIsAdditive() throws {
        let plain = SceneFixtures.inputs()
        let plainBytes = try CanonicalJSON.encode(plain)
        let text = String(decoding: plainBytes, as: UTF8.self)
        for key in ["spiritPolicy", "currentEnergy", "knownSleepStarts", "spiritHorizon", "predictedSpirit"] {
            #expect(!text.contains("\"\(key)\""), "\(key)")
        }
        let decoded = try CanonicalJSON.decode(SceneInputs.self, from: plainBytes)
        #expect(decoded == plain)
        #expect(decoded.spiritPolicy == .morningTier && decoded.currentEnergy.isEmpty && decoded.spiritHorizon == nil)
        let populated = Self.withCurrentEnergy(plain, policy: .currentEnergy)
        #expect(try CanonicalJSON.decode(SceneInputs.self, from: CanonicalJSON.encode(populated)) == populated)
    }
}
