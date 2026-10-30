import Foundation
import Testing
@testable import FigureRig

/// The clip format (`examples/character-parts-lab/clips/FORMAT.md`) as `FigureClip` reads it, and the player's kinematics:
/// the lab's `tools/test_player.js` cases that do not need the player running.
@Suite("FigureClip and the clip kinematics")
struct ClipFormatTests {
    /// The smallest clip, with the keys of `extra` (JSON members) set over it.
    static func clip(_ extra: String = "") throws -> FigureClip {
        var object: [String: Any] = ["format": "longroad-clip", "version": 1, "name": "x", "duration": 1]
        let members = try JSONSerialization.jsonObject(with: Data("{ \(extra) }".utf8)) as! [String: Any]
        object.merge(members) { _, new in new }
        return try FigureClip(json: try JSONSerialization.data(withJSONObject: object))
    }

    @Test("the lab's clips read as the lab reads them, defaults filled in")
    func labClips() throws {
        let clips = try ClipFixture.labClips()
        #expect(clips.keys.sorted() == ["scratch_head", "sit_down", "sit_idle", "stand_up", "stretch"])
        let sit = try #require(clips["sit_down"]), idle = try #require(clips["sit_idle"]), scratch = try #require(clips["scratch_head"])
        #expect(sit.next == "sit_idle" && idle.next == "stand_up" && clips["stand_up"]?.next == nil)
        #expect(sit.duration == 1.4 && sit.fps == 30 && sit.fadeIn == 0.2 && sit.fadeOut == 0.3 && sit.entry == .stand)
        #expect(sit.stageSeat == ClipSeat(x: -0.45, height: 0.75, depth: 1) && sit.usesSeat)
        #expect(idle.loop == FigureClip.Loop(start: 0, end: 3.2))
        #expect(scratch.track == .gesture && scratch.mode == .override && scratch.interruptTimes == [1.7333])
        #expect(scratch.targets[ClipEffector.hand0.rawValue]?.space == .head)
        #expect(scratch.swaps[.handNear]?.first == ClipStepKey(time: 0.5333, value: "scratch"))
        #expect(scratch.order.map(\.value) == ["nearHandFront", nil])
        // The mask is what the file lists; keyed bones outside it are not sampled.
        #expect(sit.mask[ClipBone.thigh0.rawValue] == 0 && sit.mask[ClipBone.hip.rawValue] == 1)
        let defaults = try Self.clip()
        #expect(defaults.fps == 30 && defaults.loop == nil && defaults.track == .body && defaults.mode == .override)
        #expect(defaults.fadeIn == 0.3 && defaults.fadeOut == 0.3 && defaults.entry == .stand && defaults.next == nil && defaults.stageSlope == 0)
        // Without a mask, every bone with keys is owned at 1.
        let keyed = try Self.clip(#""bones": { "uarm0": { "rot": [ { "t": 0, "v": 4 } ] } }"#)
        #expect(keyed.mask[ClipBone.uarm0.rawValue] == 1 && keyed.maskListed[ClipBone.uarm0.rawValue] && !keyed.maskListed[ClipBone.head.rawValue])
    }

    @Test("refuses what the format forbids, and numbers that are not finite or too large", arguments: [
        #""version": 2"#, #""name": "Bad""#, #""extra": 1"#, #""bones": { "tail": { "rot": [ { "t": 0, "v": 0 } ] } }"#,
        #""bones": { "uarm0": { "rot": [ { "t": 0.5, "v": 0 }, { "t": 0.2, "v": 1 } ] } }"#, #""ik": { "hand0": { "space": "seat" } }"#,
        #""ik": { "foot0": { "space": "head", "weight": [ { "t": 0, "v": 1 } ] } }"#, #""order": [ { "t": 0, "v": "sideways" } ]"#,
        #""loop": { "start": 0.5, "end": 2 }"#, #""format": "other""#, #""fps": 0"#, #""fade": { "in": -1 }"#,
        #""bones": { "uarm0": { "rot": [ { "t": 0, "v": 1e7 } ] } }"#, #""bones": { "uarm0": { "rot": [ { "t": 2, "v": 0 } ] } }"#,
        #""bones": { "uarm0": { "rot": [] } }"#, #""bones": { "uarm0": { "rot": [ { "t": 0, "v": 0, "ease": [1.5, 0, 0.5, 1] } ] } }"#,
        #""bones": { "uarm0": { "rot": [ { "t": 0, "v": 0, "ease": "bounce" } ] } }"#, #""bones": { "uarm0": { "x": [ { "t": 0, "v": 0 } ] } }"#,
        #""bones": { "uarm0": { "rot": [ { "t": 0, "v": 0, "w": 1 } ] } }"#, #""bones": { "hip": {} }"#,
        #""layer": { "mask": { "uarm0": 2 } }"#, #""layer": { "mask": { "elbow": 1 } }"#, #""layer": { "track": "face" }"#,
        #""ik": { "hand0": { "space": "head", "weight": [ { "t": 0, "v": 1.5 } ] } }"#,
        #""ik": { "hip": { "space": "seat", "roll": [ { "t": 0, "v": 0 } ], "weight": [ { "t": 0, "v": 1 } ] } }"#,
        #""swaps": { "tail": [ { "t": 0, "v": "none" } ] }"#, #""swaps": { "hair": [ { "t": 0, "v": 3 } ] }"#,
        #""events": [ { "t": 0, "name": "jump" } ]"#, #""events": [ { "t": 0.5, "name": "contact" }, { "t": 0.2, "name": "contact" } ]"#,
        #""events": [ { "t": 0, "name": "xSound", "data": 3 } ]"#, #""stage": { "seat": { "x": 0, "height": 0.7, "depth": 0 } }"#,
        #""stage": { "slope": 95 }"#, #""entry": { "locomotion": "run" }"#, #""exit": { "next": "Stand Up" }"#, #""duration": 1e300"#,
        #""title": 3"#,
    ])
    func refuses(_ extra: String) {
        #expect(throws: (any Error).self, "\(extra)") { try Self.clip(extra) }
    }

    @Test("refuses JSON that is not a clip, and lists every problem it finds")
    func problems() throws {
        for text in ["[]", "3", #"{ "format": "longroad-clip", "version": 1, "name": "x", "duration": 1e999 }"#, "{"] {
            #expect(throws: (any Error).self, "\(text)") { try FigureClip(json: Data(text.utf8)) }
        }
        do {
            _ = try Self.clip(#""fps": -1, "fade": { "out": -2 }, "events": [ { "t": 9, "name": "contact" } ]"#)
            Issue.record("accepted a broken clip")
        } catch let error as FigureClipError {
            #expect(error.clip == "x" && error.problems.count == 3, "\(error)")
        }
        // Custom events: x, a capital, letters and digits.
        _ = try Self.clip(#""events": [ { "t": 0, "name": "xSound2", "data": { "cue": "a" } } ]"#)
        #expect(throws: (any Error).self) { try Self.clip(#""events": [ { "t": 0, "name": "xsound" } ]"#) }
    }

    @Test("mulberry32 gives the lab's values")
    func random() {
        var r = Mulberry32(seed: 1)
        let first = (0..<3).map { _ in (r.next() * 1e9).rounded() / 1e9 }
        #expect(first == [0.627073941, 0.002735721, 0.52744704])
        var a = Mulberry32(seed: 3 ^ 0x9E37_79B9), b = Mulberry32(seed: 3 ^ 0x9E37_79B9)
        #expect((0..<100).map { _ in a.next() } == (0..<100).map { _ in b.next() })
    }

    static func keys(_ list: [(Double, Double, ClipEase)]) -> ClipKeys { ClipKeys(list.map { ClipKey(time: $0.0, value: $0.1, ease: $0.2) }) }

    @Test("easing: keys, smooth tangents without overshoot, Béziers, hold, linear")
    func easing() {
        let k = Self.keys([(0, 0, .smooth), (1, 10, .smooth), (2, 10.5, .smooth), (3, 0, .smooth)])
        #expect(k.sample(-1) == 0 && k.sample(9) == 0 && abs(k.sample(1) - 10) < 1e-12)
        for i in 0...300 {
            let v = k.sample(Double(i) / 100)
            #expect(v >= -1e-9 && v <= 10.5 + 1e-9, "overshoot at \(Double(i) / 100): \(v)")
        }
        let rising = Self.keys([(0, 0, .smooth), (1, 5, .smooth), (2, 10, .smooth)])
        #expect(rising.sample(1.01) - rising.sample(0.99) > 0.05, "stops at a breakdown")
        #expect(abs(ClipKeys.bezier(0.42, 0, 0.58, 1, 0.5) - 0.5) < 1e-6)
        #expect(abs(ClipKeys.bezier(0.42, 0, 0.58, 1, 0)) < 1e-9 && abs(ClipKeys.bezier(0.42, 0, 0.58, 1, 1) - 1) < 1e-9)
        #expect(ClipKeys.bezier(0.34, 1.56, 0.64, 1, 0.6) > 1, "backOut overshoots")
        #expect(Self.keys([(0, 1, .hold), (1, 2, .smooth)]).sample(0.99) == 1)
        #expect(abs(Self.keys([(0, 1, .linear), (1, 2, .smooth)]).sample(0.25) - 1.25) < 1e-12)
        // A weight's activation: from the last zero key (after a held zero, from the next key) up to t.
        let w = Self.keys([(0, 0, .smooth), (0.5, 0, .hold), (0.7, 0.8, .smooth), (1.4, 0.8, .smooth), (1.6, 0, .smooth)])
        #expect(w.activationStart(0.3) == nil && w.activationStart(1) == 0.7 && w.activationStart(1.7) == nil)
        let stepKeys = [ClipStepKey(time: 0.2, value: "open"), ClipStepKey(time: 0.6, value: nil)]
        #expect(stepKeys.sample(0.1) == nil && stepKeys.sample(0.2) == "open" && stepKeys.sample(0.7) == nil)
    }

    static func points(_ j: LabJoints) -> [Vec2] {
        [j.hip, j.spineMid, j.neck, j.headBase, j.head] + [j.legs.near, j.legs.far].flatMap { [$0.knee, $0.ankle] }
            + [j.arms.near, j.arms.far].flatMap { [$0.shoulder, $0.elbow, $0.wrist, $0.hand] }
    }

    @Test("channels decompose and rebuild the walk and the stand exactly")
    func roundTrip() {
        for standing in [false, true] {
            for slope in [0.0, 5, 11] {
                let p = WalkParameters(labBody: 0, labSpirit: 1, gait: .c, slopeDegrees: slope)
                let k = ClipKinematics(slope: slope)
                var s = WalkState(slopeDegrees: slope)
                for _ in 0..<120 {
                    var j = standing ? StandSolver.step(&s, parameters: p, front: 0, dt: 1 / 240) : WalkSolver.step(&s, parameters: p, dt: 1 / 240, breathing: false)
                    for _ in 0..<3 { j = standing ? StandSolver.step(&s, parameters: p, front: 0, dt: 1 / 240) : WalkSolver.step(&s, parameters: p, dt: 1 / 240, breathing: false) }
                    let back = k.joints(k.channels(j, rootX: s.hipX))
                    for (a, b) in zip(Self.points(j), Self.points(back)) { #expect((a - b).length < 1e-9, "\(standing) \(slope)°") }
                    #expect(abs(j.legs.near.pitch - back.legs.near.pitch) < 1e-9 && abs(j.legs.far.pitch - back.legs.far.pitch) < 1e-9)
                }
            }
        }
    }

    @Test("foot contacts round-trip through the stance model")
    func contacts() {
        for th in [0.0, 5, 18] {
            for roll in [-50.0, -10, 0, 12, 25] {
                let f = ClipKinematics.foot(FootContact(x: 0.3, y: 0.1, roll: roll), support: th)
                let leg = LabJoints.Leg(knee: .zero, ankle: f.ankle, pitch: f.pitch, toe: f.toe, miss: 0)
                let c = ClipKinematics.contact(leg, support: th)
                #expect(abs(c.x - 0.3) < 1e-12 && abs(c.y - 0.1) < 1e-12 && abs(c.roll - roll) < 1e-12)
            }
        }
    }

    @Test("draw-order arrangements move parts to just after the hair")
    func arrangements() {
        let order = FigureSkin.drawOrder
        let front = ClipArrangement.nearArmFront.apply(to: order)
        #expect(front.count == 20 && Set(front) == Set(order))
        let hair = front.firstIndex(of: .hair)!
        #expect(Array(front[hair...hair + 3]) == [.hair, .upperArmNear, .forearmNear, .handNear])
        let hand = ClipArrangement.nearHandFront.apply(to: order)
        #expect(hand[hand.firstIndex(of: .hair)! + 1] == .handNear && hand.firstIndex(of: .upperArmNear)! < hand.firstIndex(of: .face)!)
    }
}
