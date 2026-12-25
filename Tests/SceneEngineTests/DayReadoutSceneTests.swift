import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// The day's numbers in the picture (SceneEngine 3.15.0, D-UI-25): `SceneInputs.readout` → `SceneParameters.readout` → the stored
/// snapshot, unchanged through the day's expansion, and nothing else of the picture changes with them.
@Suite("The day's numbers in the scene (3.15.0)")
struct DayReadoutSceneTests {

    private func readout() throws -> DayReadout {
        let night = try #require(NightHours(asleepHours: 5 + 50.0 / 60, usualHours: 7.6))
        let steps = try #require(WalkSteps(typical: 5_780, goal: 8_000))
        return try #require(DayReadout(night: night, recoveryPercent: -12, walkSteps: steps, isAgeRepeated: true))
    }

    /// `parameters` without the numbers, for comparison.
    private func withoutReadout(_ p: SceneParameters) -> SceneParameters {
        SceneParameters(
            slopeTier: p.slopeTier, position: p.position, projectedPosition: p.projectedPosition, weather: p.weather, body: p.body,
            spirit: p.spirit, posture: p.posture, keyframePhase: p.keyframePhase, sketch: p.sketch, figureOpacity: p.figureOpacity,
            subtitle: p.subtitle, ageLine: p.ageLine, sceneVersion: p.sceneVersion, spiritReading: p.spiritReading,
            figureAge: p.figureAge, figureAgeCause: p.figureAgeCause, recovering: p.recovering, advice: p.advice
        )
    }

    @Test("The numbers go through as they are, with body age off too, and change nothing else")
    func theyChangeOnlyThemselves() throws {
        let readout = try readout()
        for optOut in [false, true] {
            let facts = SceneFixtures.facts(bodyAgeOptOut: optOut, figureAge: .old)
            let plain = SceneComposer.compose(SceneFixtures.inputs(facts: facts))
            let told = SceneComposer.compose(SceneFixtures.inputs(facts: facts, readout: readout))
            #expect(plain.readout == nil)
            #expect(told.readout == readout, "body age off: \(optOut)")
            #expect(withoutReadout(told) == plain)
        }
    }

    @Test("Without this morning's sleep record, and while the figure is the no-data sketch, only the walk's steps: no night gave those")
    func noneWithoutTheNight() throws {
        let readout = try readout()
        let steps: DayReadout? = DayReadout(walkSteps: readout.walkSteps)
        #expect(steps?.walkSteps?.typical == 5_800 && steps?.night == nil && steps?.recoveryPercent == nil && steps?.isAgeRepeated == nil)
        let missing = SceneFixtures.facts(hasSleepRecord: false)
        #expect(SceneComposer.compose(SceneFixtures.inputs(facts: missing, readout: readout)).readout == steps)
        #expect(SceneComposer.readout(readout, facts: SceneFixtures.facts(), sketch: [.figureSketch]) == steps)
        #expect(SceneComposer.readout(readout, facts: SceneFixtures.facts(), sketch: [.dashedGround]) == readout)
        #expect(SceneComposer.readout(DayReadout(night: readout.night), facts: missing, sketch: []) == nil)
        #expect(SceneComposer.readout(nil, facts: SceneFixtures.facts(), sketch: []) == nil)
    }

    @Test("The expansion keeps them at every later moment, and so do the copies a picture is made into")
    func theyStayWithThePicture() throws {
        let readout = try readout()
        let inputs = SceneFixtures.inputs(readout: readout)
        let base = SceneComposer.compose(inputs)
        let snapshot = SceneSnapshot(
            base: base, generatedAt: inputs.now,
            weatherTimeline: [WeatherTransition(at: inputs.now.addingTimeInterval(5_400), weather: .rain)], postureTimeline: [],
            eveningEntryAt: nil, ageLineUntil: nil, eveningSubtitle: nil
        )
        for hours in [0.0, 1, 3, 6, 12] {
            let later = SceneTimelineBuilder.parameters(at: inputs.now.addingTimeInterval(hours * 3_600), snapshot: snapshot)
            #expect(later.readout == readout)
        }
        #expect(base.walkingByDay(focusActive: false).readout == readout)
        #expect(base.withoutProjectedPosition.readout == readout)
    }

    @Test("Encoding is additive: nil adds no key, the numbers read back, an older snapshot has none")
    func encodingIsAdditive() throws {
        let readout = try readout()
        func snapshot(_ readout: DayReadout?) -> SceneSnapshot {
            SceneSnapshot(
                base: SceneComposer.compose(SceneFixtures.inputs(readout: readout)), generatedAt: SceneFixtures.now, weatherTimeline: [],
                postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil, eveningSubtitle: nil
            )
        }
        let older = try SceneSnapshotCodec.encode(snapshot(nil))
        #expect(!String(decoding: older, as: UTF8.self).contains("\"readout\""))
        #expect(try SceneSnapshotCodec.decode(older).base.readout == nil)
        let told = try SceneSnapshotCodec.encode(snapshot(readout))
        #expect(String(decoding: told, as: UTF8.self).contains(#""readout":{"isAgeRepeated":true,"night":{"asleepMinutes":350,"#))
        #expect(try SceneSnapshotCodec.decode(told).base.readout == readout)

        let inputs = SceneFixtures.inputs(readout: readout)
        let encoder = JSONEncoder()
        #expect(try JSONDecoder().decode(SceneInputs.self, from: encoder.encode(inputs)) == inputs)
        #expect(!String(decoding: try encoder.encode(SceneFixtures.inputs()), as: UTF8.self).contains("readout"))
    }
}
