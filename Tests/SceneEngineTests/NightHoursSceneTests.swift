import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// Last night's hours in the picture (SceneEngine 3.15.0, D-UI-25): `SettlementFacts.night` → `SceneParameters.night` → the stored
/// snapshot, unchanged through the day's expansion, and nothing else of the picture changes with them.
@Suite("Last night's hours in the scene (3.15.0)")
struct NightHoursSceneTests {

    private func night() throws -> NightHours {
        try #require(NightHours(asleepHours: 5 + 50.0 / 60, usualHours: 7.6))
    }

    /// `parameters` without the hours, for comparison.
    private func withoutNight(_ p: SceneParameters) -> SceneParameters {
        SceneParameters(
            slopeTier: p.slopeTier, position: p.position, projectedPosition: p.projectedPosition, weather: p.weather, body: p.body,
            spirit: p.spirit, posture: p.posture, keyframePhase: p.keyframePhase, sketch: p.sketch, figureOpacity: p.figureOpacity,
            subtitle: p.subtitle, ageLine: p.ageLine, sceneVersion: p.sceneVersion, spiritReading: p.spiritReading,
            figureAge: p.figureAge, figureAgeCause: p.figureAgeCause, recovering: p.recovering, advice: p.advice
        )
    }

    @Test("The hours go through as they are, with body age off too, and change nothing else")
    func theyChangeOnlyThemselves() throws {
        let night = try night()
        for optOut in [false, true] {
            let plain = SceneComposer.compose(SceneFixtures.inputs(facts: SceneFixtures.facts(bodyAgeOptOut: optOut, figureAge: .old)))
            let told = SceneComposer.compose(
                SceneFixtures.inputs(facts: SceneFixtures.facts(bodyAgeOptOut: optOut, figureAge: .old, night: night))
            )
            #expect(plain.night == nil)
            #expect(told.night == night, "body age off: \(optOut)")
            #expect(withoutNight(told) == plain)
        }
    }

    @Test("None without this morning's sleep record, and none while the figure is the no-data sketch")
    func noneWithoutTheNight() throws {
        let night = try night()
        let missing = SceneFixtures.facts(hasSleepRecord: false, night: night)
        #expect(SceneComposer.compose(SceneFixtures.inputs(facts: missing)).night == nil)
        #expect(SceneComposer.night(facts: SceneFixtures.facts(night: night), sketch: [.figureSketch]) == nil)
        #expect(SceneComposer.night(facts: SceneFixtures.facts(night: night), sketch: [.dashedGround]) == night)
    }

    @Test("The expansion keeps them at every later moment, and so do the copies a picture is made into")
    func theyStayWithThePicture() throws {
        let night = try night()
        let inputs = SceneFixtures.inputs(facts: SceneFixtures.facts(night: night))
        let base = SceneComposer.compose(inputs)
        let snapshot = SceneSnapshot(
            base: base, generatedAt: inputs.now,
            weatherTimeline: [WeatherTransition(at: inputs.now.addingTimeInterval(5_400), weather: .rain)], postureTimeline: [],
            eveningEntryAt: nil, ageLineUntil: nil, eveningSubtitle: nil
        )
        for hours in [0.0, 1, 3, 6, 12] {
            #expect(SceneTimelineBuilder.parameters(at: inputs.now.addingTimeInterval(hours * 3_600), snapshot: snapshot).night == night)
        }
        #expect(base.walkingByDay(focusActive: false).night == night)
        #expect(base.withoutProjectedPosition.night == night)
    }

    @Test("Encoding is additive: nil adds no key, the hours read back, an older snapshot has none, half a night is no snapshot of ours")
    func encodingIsAdditive() throws {
        let night = try night()
        func snapshot(_ night: NightHours?) -> SceneSnapshot {
            SceneSnapshot(
                base: SceneComposer.compose(SceneFixtures.inputs(facts: SceneFixtures.facts(night: night))),
                generatedAt: SceneFixtures.now, weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil,
                eveningSubtitle: nil
            )
        }
        let older = try SceneSnapshotCodec.encode(snapshot(nil))
        #expect(!String(decoding: older, as: UTF8.self).contains("\"night\""))
        #expect(try SceneSnapshotCodec.decode(older).base.night == nil)
        let told = try SceneSnapshotCodec.encode(snapshot(night))
        #expect(String(decoding: told, as: UTF8.self).contains(#""night":{"asleepMinutes":350,"usualMinutes":456}"#))
        #expect(try SceneSnapshotCodec.decode(told).base.night == night)

        let facts = SceneFixtures.facts(night: night)
        let encoder = JSONEncoder()
        #expect(try JSONDecoder().decode(SettlementFacts.self, from: encoder.encode(facts)) == facts)
        #expect(!String(decoding: try encoder.encode(SceneFixtures.facts()), as: UTF8.self).contains("night"))
    }
}
