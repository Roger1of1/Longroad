import Foundation
import Testing
@testable import FigureRig

@Suite("WalkParameters")
struct WalkParametersTests {

    static func decode(_ json: String) throws -> WalkParameters {
        try JSONDecoder().decode(WalkParameters.self, from: Data(json.utf8))
    }

    @Test("the defaults are the lab's version-5 normal walk: level body, Steady, curve bending 0.8, round-2 arms, 5°")
    func defaults() throws {
        let p = WalkParameters()
        #expect(p == WalkParameters(labBody: 2, labSpirit: 1, slopeDegrees: 5))
        #expect((p.spineCurvature, p.strideScale) == (0.15, 1.0))
        #expect((p.headPitchDegrees, p.footLift, p.cadenceScale) == (3, 0.85, 1.0))
        #expect((p.stride, p.flex, p.arms, p.secondary, p.slopeDegrees) == (1.9, 0.8, .round2, true, 5))
        #expect(p.loopSeconds == nil)
        #expect(abs(p.cycleDuration - 1.18) < 1e-12)
        #expect(try Self.decode("{}") == p)
    }

    @Test("lab keys decode directly; row indices fill a row, explicit keys win, unknown keys are ignored")
    func labKeys() throws {
        let young = try Self.decode(#"{"body": 0, "spirit": 0, "slope": 2, "stride": 2.1, "flex": 1, "arms": "v3", "secondary": false, "view": "anim"}"#)
        #expect((young.spineCurvature, young.strideScale) == (0, 1.15))
        #expect((young.headPitchDegrees, young.footLift, young.cadenceScale) == (8, 1.0, 1.10))
        #expect((young.slopeDegrees, young.stride, young.flex, young.arms, young.secondary) == (11, 2.1, 1, .round3, false))

        let mixed = try Self.decode(#"{"body": 4, "k": 0.2, "spirit": 3, "lift": 0.5, "slope": 3, "slopeDegrees": 7, "loopT": 1}"#)
        #expect((mixed.spineCurvature, mixed.strideScale) == (0.2, 0.70))
        #expect((mixed.headPitchDegrees, mixed.footLift, mixed.cadenceScale) == (-8, 0.5, 0.80))
        #expect(mixed.slopeDegrees == 7)
        #expect(mixed.loopSeconds == 1 && mixed.cycleDuration == 1)

        let sets = try JSONDecoder().decode([String: WalkParameters].self, from: Data(#"{"A": {"stride": 1.9}, "B": {"stride": 2.2, "lift": 1}}"#.utf8))
        #expect(sets["B"]?.stride == 2.2 && sets["B"]?.footLift == 1 && sets["A"] == WalkParameters())
    }

    @Test("encoding writes the lab's names and round-trips")
    func roundTrip() throws {
        let p = WalkParameters(spineCurvature: 0.05, strideScale: 1.05, headPitchDegrees: -3, footLift: 0.6, cadenceScale: 0.9,
                               stride: 1.7, flex: 0.5, arms: .round3, secondary: false, slopeDegrees: 18, loopSeconds: 1)
        let data = try JSONEncoder().encode(p)
        let keys = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any]).keys
        #expect(Set(keys) == ["k", "s", "pitch", "lift", "cad", "stride", "flex", "arms", "secondary", "slopeDegrees", "loopT"])
        #expect(try JSONDecoder().decode(WalkParameters.self, from: data) == p)
    }
}
