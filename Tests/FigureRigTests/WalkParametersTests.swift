import Foundation
import Testing
@testable import FigureRig

@Suite("WalkParameters")
struct WalkParametersTests {

    static func decode(_ json: String) throws -> WalkParameters {
        try JSONDecoder().decode(WalkParameters.self, from: Data(json.utf8))
    }

    @Test("the defaults are the normal walk: young body, Steady, 5°, set C, curve bending 0.8, round-2 arms")
    func defaults() throws {
        let p = WalkParameters()
        #expect(p == WalkParameters(labBody: 0, labSpirit: 1, gait: .c, slopeDegrees: 5))
        #expect((p.spineCurvature, p.strideScale) == (0, 1.15))
        #expect((p.headPitchDegrees, p.footLift, p.cadenceScale) == (3, 0.85, 1.0))
        #expect((p.flex, p.arms, p.secondary, p.slopeDegrees) == (0.8, .round2, true, 5))
        #expect(p.loopSeconds == nil)
        #expect(abs(p.cycleDuration - 1.08) < 1e-12)
        let decoded = try Self.decode("{}")
        #expect(decoded == p)
    }

    @Test("walk-variants.json's sets decode as they are; their label and caption are ignored")
    func walkVariants() throws {
        // The shape of examples/character-parts-lab/walk-variants.json on claude/walk-lab (set B, and a partial set).
        let file = #"""
        {"normalWalk": {"body": 0, "spirit": 1, "slopeDegrees": 5}, "recommended": "B", "variants": {
          "B": {"label": "B", "caption": "B：大一点（建议）", "cycle": 1.18, "stepLen": 0.62, "stride": 2.185, "beta": 0.6,
                "bias": -0.294, "biasSlope": 1.95, "lift": 0.22, "liftBase": 0.03, "rollIn": 0.14, "heelRise": 0.45, "strike": 18,
                "push": -60, "bobAmp": 0.05, "bobPhase": 0.085, "hipReach": 1.033, "footReach": 0.996, "hipSoft": 0.038,
                "hipTrack": true, "ikSoft": 0.997, "lean": 2, "leanSway": 0.8, "armAmp": 23, "elbow": 14, "elbowSwing": 8},
          "D": {"stride": 2.3, "hipTrack": false}}}
        """#
        struct File: Decodable {
            let normalWalk: WalkParameters
            let variants: [String: WalkGait]
        }
        let decoded = try JSONDecoder().decode(File.self, from: Data(file.utf8))
        #expect(decoded.variants["B"] == WalkGait.b)
        var partial = WalkParameters.defaultGait
        partial.stride = 2.3
        partial.hipTrack = false
        #expect(decoded.variants["D"] == partial)
        #expect(decoded.normalWalk == WalkParameters())
        // A whole walk: the normal walk's state with a set's keys beside it.
        let walk = try Self.decode(#"{"body": 2, "spirit": 0, "slope": 3, "walk": "A", "armAmp": 21, "flex": 1, "arms": "v3", "secondary": false, "loopT": 1}"#)
        var expected = WalkGait.a
        expected.armAmp = 21
        #expect(walk.gait == expected)
        #expect((walk.spineCurvature, walk.strideScale) == (0.15, 1.0))
        #expect((walk.headPitchDegrees, walk.footLift, walk.cadenceScale) == (8, 1.0, 1.10))
        #expect((walk.slopeDegrees, walk.flex, walk.arms, walk.secondary) == (18, 1, .round3, false))
        #expect(walk.loopSeconds == 1 && walk.cycleDuration == 1)
    }

    @Test("the presets are walk-variants.json's sets, the walks by age among them, and byAge names them")
    func labPresets() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = root.appendingPathComponent("examples/character-parts-lab/walk-variants.json")
        struct File: Decodable {
            let chosen: String
            let variants: [String: WalkGait]
            let byAge: [String: String]
        }
        let file = try JSONDecoder().decode(File.self, from: Data(contentsOf: url))
        #expect(Set(file.variants.keys) == ["A", "B", "C", "middle", "older", "childDay", "child"])
        for (name, gait) in file.variants {
            #expect(WalkGait.preset(named: name) == gait, "\(name)")
            #expect(gait.isWalkable, "\(name)")
        }
        #expect(WalkGait.preset(named: file.chosen) == WalkParameters.defaultGait)
        for (age, name) in file.byAge {
            #expect(WalkGait.preset(forAge: age) == WalkGait.preset(named: name), "\(age)")
        }
        #expect(WalkGait.preset(named: "c") == .c && WalkGait.preset(named: "Middle") == nil && WalkGait.preset(forAge: "teen") == nil)
        // Each walks: a few cycles from rest stay finite and travel forward.
        for gait in [WalkGait.middle, .older, .childDay, .child] {
            var rig = FigureRig(parameters: WalkParameters(gait: gait))
            rig.advance(to: 3 * gait.cycle)
            #expect(rig.distanceWalked > 0 && rig.joints().head.y.isFinite)
        }
    }

    @Test("the child day's walk lies between C and the child's in every key, with the beat the pruning note names")
    func childDayBetweenCAndChild() {
        let (c, d, k) = (WalkGait.c, WalkGait.childDay, WalkGait.child)
        #expect(WalkGait.preset(named: "childDay") == d && WalkGait.preset(forAge: "child") == k && WalkGait.preset(forAge: "young") == c)
        // A 1.00 s beat (C 1.08, the child 0.84), the stride and the stance as C's; the swing, the arms and the bob livelier.
        #expect(d.cycle == 1.0 && d.stride == c.stride && d.stepLen == c.stepLen && d.bias == c.bias)
        let between: [(String, Double, Double, Double)] = [
            ("cycle", c.cycle, d.cycle, k.cycle), ("beta", c.beta, d.beta, k.beta), ("lift", c.lift, d.lift, k.lift),
            ("strike", c.strike, d.strike, k.strike), ("push", c.push, d.push, k.push), ("lean", c.lean, d.lean, k.lean),
            ("leanSway", c.leanSway, d.leanSway, k.leanSway), ("armAmp", c.armAmp, d.armAmp, k.armAmp), ("elbow", c.elbow, d.elbow, k.elbow),
        ]
        for (key, a, x, b) in between { #expect(min(a, b) <= x && x <= max(a, b), "\(key): \(x) not between \(a) and \(b)") }
        // The bob a touch above both (the livelier step), and a walk that travels faster than C's and slower than the child's.
        #expect(d.bobAmp > c.bobAmp && d.bobAmp > k.bobAmp)
        #expect(c.stride / c.cycle < d.stride / d.cycle && d.stride / d.cycle < k.stride / k.cycle)
        var rig = FigureRig(parameters: WalkParameters(gait: d))
        rig.advance(to: 3 * d.cycle)
        #expect(d.isWalkable && rig.distanceWalked > 0)
    }

    @Test("explicit values win over the lab's rows; unknown keys are ignored")
    func explicitValues() throws {
        let p = try Self.decode(#"{"body": 4, "spineCurvature": 0.2, "spirit": 3, "footLift": 0.5, "slope": 3, "slopeDegrees": 7, "view": "anim"}"#)
        #expect((p.spineCurvature, p.strideScale) == (0.2, 0.70))
        #expect((p.headPitchDegrees, p.footLift, p.cadenceScale) == (-8, 0.5, 0.80))
        #expect(p.slopeDegrees == 7)
        #expect(abs(p.cycleDuration - 1.08 / 0.8) < 1e-12)
    }

    @Test("a set the walk would divide by zero with is refused when decoded, and walks with the default's values when built in code")
    func divisors() throws {
        #expect(WalkGait.a.isWalkable && WalkGait.b.isWalkable && WalkGait.c.isWalkable)
        for json in [#"{"hipSoft": 0}"#, #"{"cycle": 0}"#, #"{"rollIn": -0.1}"#, #"{"beta": 1}"#, #"{"beta": 0}"#, #"{"ikSoft": 1}"#,
                     #"{"walk": "A", "cycle": -1.18}"#] {
            #expect(throws: DecodingError.self, "\(json)") { try Self.decode(json) }
            #expect(throws: DecodingError.self, "\(json)") { try JSONDecoder().decode(WalkGait.self, from: Data(json.utf8)) }
        }
        var broken = WalkGait.c
        broken.hipSoft = 0
        broken.cycle = 0
        broken.rollIn = 0
        #expect(!broken.isWalkable)
        #expect(broken.walkable == .c)
        #expect(WalkParameters(gait: broken).cycleDuration == WalkParameters().cycleDuration)
        var rig = FigureRig(parameters: WalkParameters(gait: broken))
        var normal = FigureRig(parameters: WalkParameters())
        rig.advance(to: 2.5)
        normal.advance(to: 2.5)
        #expect(rig.pose() == normal.pose())
    }

    @Test("encoding writes the lab's names and round-trips")
    func roundTrip() throws {
        let p = WalkParameters(spineCurvature: 0.05, strideScale: 1.05, headPitchDegrees: -3, footLift: 0.6, cadenceScale: 0.9,
                               gait: .b, flex: 0.5, arms: .round3, secondary: false, slopeDegrees: 18, loopSeconds: 1)
        let data = try JSONEncoder().encode(p)
        let keys = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any]).keys
        #expect(keys.contains("hipTrack") && keys.contains("biasSlope") && keys.contains("loopT") && keys.contains("spineCurvature"))
        #expect(try JSONDecoder().decode(WalkParameters.self, from: data) == p)
    }

    @Test("the hip travels two steps a cycle, and the rig's distance follows it")
    func distance() {
        let p = WalkParameters()
        #expect(abs(p.distancePerCycle - 2 * 0.62 * 2.47 * 1.15 * cos(5 * Double.pi / 180) * 240) < 1e-9)
        var rig = FigureRig(parameters: p)
        rig.advance(to: 3 * p.cycleDuration)
        let start = rig.distanceWalked
        rig.advance(to: 5 * p.cycleDuration)
        #expect(abs(rig.distanceWalked - start - 2 * p.distancePerCycle) < 1e-6)
    }
}
