import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// The figure's daily age in the picture (SceneEngine 3.12.0, phase 2; design note `docs/plans/2026-11-10-figure-daily-age-design.md`
/// §10): `SettlementFacts.figureAge` → `SceneParameters.figureAge` → the stored snapshot, unchanged through the day's expansion.
@Suite("The figure's daily age in the scene (3.12.0)")
struct FigureAgeSceneTests {

    static func withLevel(_ inputs: SceneInputs, _ level: FigureAgeLevel?, optOut: Bool? = nil) -> SceneInputs {
        let f = inputs.facts
        let facts = SettlementFacts(
            statusTier: f.statusTier, isProvisional: f.isProvisional, isScored: f.isScored, hasSleepRecord: f.hasSleepRecord,
            watchWornYesterday: f.watchWornYesterday, isAgeCalibrating: f.isAgeCalibrating, ageDisplayDelta: f.ageDisplayDelta,
            ageHalfWidth: f.ageHalfWidth, ageLine: f.ageLine, isTravel: f.isTravel, bodyAgeOptOut: optOut ?? f.bodyAgeOptOut,
            isAcuteStrain: f.isAcuteStrain, figureAge: level
        )
        return SceneInputs(
            facts: facts, ladder: inputs.ladder, stepsNow: inputs.stepsNow, stepRatePerMinute120: inputs.stepRatePerMinute120,
            activity: inputs.activity, exerciseRecovery: inputs.exerciseRecovery, weather: inputs.weather, body: inputs.body,
            session: inputs.session, subtitle: inputs.subtitle, now: inputs.now, habitualBedtime: inputs.habitualBedtime,
            spiritPolicy: inputs.spiritPolicy, currentEnergy: inputs.currentEnergy, knownSleepStarts: inputs.knownSleepStarts,
            spiritHorizon: inputs.spiritHorizon, predictedSpirit: inputs.predictedSpirit
        )
    }

    /// Every field but the age.
    static func withoutAge(_ p: SceneParameters) -> SceneParameters {
        SceneParameters(
            slopeTier: p.slopeTier, position: p.position, projectedPosition: p.projectedPosition, weather: p.weather, body: p.body,
            spirit: p.spirit, posture: p.posture, keyframePhase: p.keyframePhase, sketch: p.sketch, figureOpacity: p.figureOpacity,
            subtitle: p.subtitle, ageLine: p.ageLine, sceneVersion: p.sceneVersion, spiritReading: p.spiritReading
        )
    }

    @Test("No level: the grid's bytes are 3.11.0's (the golden hash), and nothing composes a level")
    func nilIsBitIdentical() throws {
        let cases = MorningTierGoldenTests.grid().map { (name: $0.name, inputs: Self.withLevel($0.inputs, nil)) }
        #expect(try MorningTierGoldenTests.hash(cases) == MorningTierGoldenTests.goldenHash)
        #expect(cases.allSatisfy { SceneComposer.compose($0.inputs).figureAge == nil })
    }

    @Test("A level changes the age alone: every other field as without it, the spirit included, under both policies")
    func levelChangesOnlyTheAge() {
        for policy in [SpiritPolicy.morningTier, .currentEnergy] {
            for (name, plain) in MorningTierGoldenTests.grid() {
                let inputs = MorningTierGoldenTests.withCurrentEnergy(plain, policy: policy)
                let none = SceneComposer.compose(inputs)
                for level in FigureAgeLevel.allCases {
                    let composed = SceneComposer.compose(Self.withLevel(inputs, level))
                    #expect(composed.figureAge == level, "\(name) \(level)")
                    #expect(Self.withoutAge(composed) == none, "\(name) \(level)")
                    #expect(composed.spirit == none.spirit && composed.spiritReading == none.spiritReading, "\(name) \(level)")
                }
            }
        }
    }

    @Test("Body age off: a grown-up's day whatever the record says; no record stays none")
    func bodyAgeOffIsGrownUp() {
        let inputs = SceneFixtures.inputs()
        for level in FigureAgeLevel.allCases {
            #expect(SceneComposer.compose(Self.withLevel(inputs, level, optOut: true)).figureAge == .middle)
        }
        #expect(SceneComposer.compose(Self.withLevel(inputs, nil, optOut: true)).figureAge == nil)
    }

    @Test("The no-data sketch keeps the reference figure: no level while the figure is sketched")
    func sketchHasNoLevel() {
        let facts = SceneFixtures.facts(statusTier: nil, isProvisional: true, isScored: false, hasSleepRecord: false, figureAge: .old)
        let inputs = SceneFixtures.inputs(facts: facts, stepsNow: nil)
        let composed = SceneComposer.compose(inputs)
        #expect(composed.sketch.contains(.figureSketch))
        #expect(composed.figureAge == nil)
        #expect(SceneComposer.figureAge(facts: facts, sketch: []) == .old)
    }

    @Test("Set once each morning: the expansion keeps the base's level at every later moment")
    func expansionKeepsTheLevel() {
        let inputs = MorningTierGoldenTests.withCurrentEnergy(Self.withLevel(SceneFixtures.inputs(), .child), policy: .currentEnergy)
        let base = SceneComposer.compose(inputs)
        let snapshot = SceneSnapshot(
            base: base, generatedAt: inputs.now, weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil,
            eveningSubtitle: nil, currentEnergyInputs: CurrentEnergyInputs(inputs)
        )
        for hours in [0.0, 1, 3, 6, 12] {
            let later = inputs.now.addingTimeInterval(hours * 3_600)
            #expect(SceneTimelineBuilder.parameters(at: later, snapshot: snapshot).figureAge == .child)
        }
    }

    @Test("Encoding is additive: nil adds no key, a level is its name, older payloads decode nil")
    func encodingIsAdditive() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let plain = SceneFixtures.facts()
        let plainJSON = try #require(String(data: try encoder.encode(plain), encoding: .utf8))
        #expect(!plainJSON.contains("figureAge"))
        let aged = SceneFixtures.facts(figureAge: .old)
        let agedJSON = try #require(String(data: try encoder.encode(aged), encoding: .utf8))
        #expect(agedJSON.contains("\"figureAge\":\"old\""))
        #expect(try JSONDecoder().decode(SettlementFacts.self, from: Data(agedJSON.utf8)) == aged)
        #expect(try JSONDecoder().decode(SettlementFacts.self, from: Data(plainJSON.utf8)).figureAge == nil)

        let composed = SceneComposer.compose(Self.withLevel(SceneFixtures.inputs(), .old))
        let none = SceneComposer.compose(SceneFixtures.inputs())
        func snapshot(_ base: SceneParameters) -> SceneSnapshot {
            SceneSnapshot(
                base: base, generatedAt: SceneFixtures.now, weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil,
                ageLineUntil: nil, eveningSubtitle: nil
            )
        }
        let noneBytes = try SceneSnapshotCodec.encode(snapshot(none))
        #expect(!(String(data: noneBytes, encoding: .utf8) ?? "").contains("figureAge"))
        let agedBytes = try SceneSnapshotCodec.encode(snapshot(composed))
        #expect(try SceneSnapshotCodec.decode(agedBytes).base.figureAge == .old)
        #expect(try SceneSnapshotCodec.decode(noneBytes).base == none)
    }
}
