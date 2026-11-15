import Foundation
import Testing
@testable import FigureRig

/// The action pruning's six new clips (14 November 2026, docs/research/2026-11-14-action-pruning.md sections 5 and 10; the lab's
/// clips/LIBRARY.md): bundled as made; the two seated ones over the ground seat, resting and reading, on every slope tier and on the
/// three painted bodies, held to the seated picks' measures (`GroundSitTests.seatedPicks`, `HomeLivelyTests.picksOverTheSeat`); the
/// standing ones within the calm-hands limit on their own; and the older man's cane planted through his pause on it and through
/// the clips his pack may give him.
@Suite("The action pruning's clips")
struct StateClipsTests {
    static let names = ["hand_on_back", "shoulder_roll", "cane_rest", "bounce_toes", "seat_yawn", "seat_doze"]
    static let seated = ["seat_yawn", "seat_doze"]
    static let slopes = GroundSitTests.slopes
    /// 1 pt on Home, in PSD px.
    static let point = HomeLivelyTests.point

    @Test("the six clips are bundled with the layering the packs rely on")
    func bundled() throws {
        let library = try FigureClipLibrary.loadBundled()
        for name in Self.names { #expect(library[name] != nil, "\(name) is bundled") }
        let hand = try #require(library["hand_on_back"]), roll = try #require(library["shoulder_roll"])
        let cane = try #require(library["cane_rest"]), bounce = try #require(library["bounce_toes"])
        let yawn = try #require(library["seat_yawn"]), doze = try #require(library["seat_doze"])
        // Gestures of the upper body (no hip, no legs), so they never move the feet: over the stand, and over a seat.
        for clip in [hand, roll, yawn] {
            #expect(clip.track == .gesture && clip.mode == .override && clip.entry == .any, "\(clip.name)")
            #expect(clip.mask[.hip] == nil && clip.mask[.pelvis] == nil, "\(clip.name): no hip")
        }
        #expect(hand.mask[.uarm0] == 1 && hand.mask[.uarm1] == nil && hand.ik[.hand0]?.space == .pelvis)
        #expect(roll.mask[.shoulder0] == 1 && roll.mask[.shoulder1] == 1 && roll.ik.isEmpty)
        // The seat's yawn: the near hand to the mouth (a target in the head's space, the elbow folded forward), the far arm left to
        // the seat (its knee, or the book).
        #expect(yawn.ik[.hand0]?.space == .head && yawn.ik[.hand0]?.fold == .forward && yawn.ik[.hand1] == nil && yawn.mask[.uarm1] == nil)
        // The doze adds to the seat's chest, neck and head alone.
        #expect(doze.track == .gesture && doze.mode == .additive && Set(doze.mask.keys) == [.chest, .neck, .head])
        // The standing ones start from and end in the stand; the bounce's feet stay where they stand (rolls only).
        for clip in [cane, bounce] {
            #expect(clip.track == .body && clip.entry == .stand && clip.entryPosture == .stand && clip.exitPosture == .stand, "\(clip.name)")
        }
        #expect(cane.ik[.hand1]?.space == .root && cane.ik[.hand0] == nil)
        for foot in [FigureClip.Effector.foot0, .foot1] {
            let target = try #require(bounce.ik[foot])
            #expect(target.space == .ground && target.x == nil && target.y == nil && (target.roll?.map(\.v).min() ?? 0) < -10)
        }
    }

    /// What a gesture does over a seat on `body`: the hips' and the feet's largest moves, the head's and the near hand's largest
    /// step in one 30 fps frame, the far hand's, the elbows' range (negative: folded forward) and the largest kick (a joint's step
    /// changing from one frame to the next), from where the seat had settled.
    struct Seated {
        var hips = 0.0, feet = 0.0, head = 0.0, nearHand = 0.0, farHand = 0.0, kick = 0.0
        var elbows: (low: Double, high: Double) = (.infinity, -.infinity)
    }

    static func seated(_ name: String, over clips: FigurePostures.Clips, slope: Double, settled: Double, body: FigureBody) -> Seated {
        var stage = FigureActionStage(program: .posture(clips, triggers: nil), parameters: WalkParameters(slopeDegrees: slope), time: 0,
                                      body: body)
        GroundSitTests.advance(&stage, to: settled)
        let hip = GroundSitTests.hipHeight(stage.engineNow().joints(), slope: slope), feet = GroundSitTests.ankles(stage)
        stage.player.play(clip: name)
        var out = Seated()
        var frames: [[FigureJoints.Point]] = []
        GroundSitTests.advance(&stage, to: settled + FigureClipLibrary.bundled[name]!.duration * body.tempo + 1.5) { _, s in
            let j = s.engineNow().joints()
            out.hips = max(out.hips, abs(GroundSitTests.hipHeight(j, slope: slope) - hip))
            out.feet = max(out.feet, GroundSitTests.apart(GroundSitTests.ankles(s), feet))
            for arm in j.arms {
                let e = GroundSitTests.elbow(arm)
                out.elbows = (min(out.elbows.low, e), max(out.elbows.high, e))
            }
            var points: [FigureJoints.Point] = [j.hip, j.spineMid, j.neck, j.headBase, j.head]
            for arm in j.arms { points += [arm.shoulder, arm.elbow, arm.wrist, arm.hand] }
            for leg in j.legs { points += [leg.knee, leg.ankle] }
            frames.append(points)
        }
        func step(_ k: Int, _ i: Int) -> Double { hypot(frames[k][i].x - frames[k - 1][i].x, frames[k][i].y - frames[k - 1][i].y) }
        for k in 1..<frames.count {
            out.head = max(out.head, step(k, 4), step(k, 3))
            out.nearHand = max(out.nearHand, step(k, 8))
            out.farHand = max(out.farHand, step(k, 12))
            guard k + 1 < frames.count else { continue }
            for i in frames[k].indices {
                let a = frames[k - 1][i], b = frames[k][i], c = frames[k + 1][i]
                out.kick = max(out.kick, hypot(c.x - 2 * b.x + a.x, c.y - 2 * b.y + a.y))
            }
        }
        return out
    }

    /// The ground seat's postures and when each has settled (resting: sat down; reading: the book up).
    static let seats: [(clips: FigurePostures.Clips, name: String, at: Double)] = [
        (GroundSitTests.rest, "resting", 9), (GroundSitTests.read, "reading", 12),
    ]

    /// The grown-up's resting seat turns his elbows over by itself on every tier but the flat one, with or without a pick (the hold
    /// alone, `sit_ground_idle` on his body: his arms fold right up at the knees, and the far elbow crosses over, the far hand jumping
    /// about 22 PSD px in a frame on 5°, 160 on 11° and 230 on 18°; lane A's measurements, 14 November 2026): a fault of the seat on
    /// that body, not of these clips, so those cells are measured for the clips' own share only (the hips, the feet, the head) until
    /// the seat is fixed. His reading seat is clean on every tier.
    static func seatTurnsOver(body: String, seat: String, slope: Double) -> Bool {
        body == "middle" && seat == "resting" && slope >= 5
    }

    @Test("seat_yawn and seat_doze over the ground seat on every slope tier and painted body: the hips and the feet stay, no elbow turns over, no pop",
          arguments: ["young", "middle", "old"])
    func seatedClips(_ id: String) throws {
        let body = id == "young" ? FigureBody.reference : try CharacterFixture.body(id)
        for name in Self.seated {
            for (clips, seat, at) in Self.seats {
                for slope in Self.slopes {
                    let m = Self.seated(name, over: clips, slope: slope, settled: at, body: body)
                    let label = "\(name) over \(seat) on \(slope)° (\(id))"
                    #expect(m.hips < 0.6 && m.feet < 0.5, "\(label): the hips move \(m.hips) px, the feet \(m.feet) px")
                    #expect(m.head <= 20, "\(label): the head \(m.head) px in one frame")
                    guard !Self.seatTurnsOver(body: id, seat: seat, slope: slope) else { continue }
                    #expect(m.nearHand <= 20, "\(label): the near hand \(m.nearHand) px in one frame")
                    // The far hand stays where the seat holds it (its knee, or the book: no more than the book may move).
                    #expect(m.farHand <= 8, "\(label): the far hand \(m.farHand) px in one frame")
                    #expect(m.elbows.high < -20, "\(label): an elbow at \(m.elbows.high)° (negative: folded forward)")
                    #expect(m.kick <= 2 * Self.point, "\(label): a joint's step changes by \(m.kick) px in one frame")
                }
            }
        }
    }

    @Test("the standing clips on their own keep within the calm-hands limit and end with the feet where they stood")
    func calmHands() {
        for name in ["hand_on_back", "shoulder_roll", "bounce_toes", "cane_rest"] {
            let clip = FigureClipLibrary.bundled[name]!
            var own = FigureActionStage(program: .clip(name), time: HomeLivelyTests.t0)
            let frames = HomeLivelyTests.frames(&own, seconds: clip.duration + 0.5)
            let kick = HomeLivelyTests.largestKick(frames)
            #expect(kick.px <= 2 * Self.point, "\(name): \(kick.px) px at \(kick.t) s on its own")
            for ankle in [14, 16] {
                let before = frames[0].points[ankle], after = frames[frames.count - 1].points[ankle]
                #expect(hypot(after.x - before.x, after.y - before.y) < 2, "\(name): an ankle moved")
            }
        }
    }

    @Test("the older man's cane stays planted through his pause on it and the clips his pack may play, the far hand on the shaft in cane_rest",
          arguments: ["cane_rest", "yawn", "deep_breath", "stretch"])
    func cane(_ name: String) throws {
        let body = try CharacterFixture.body("old")
        let skeleton = body.skeleton
        let hold = try #require(skeleton.hold)
        for slope in Self.slopes {
            var stage = FigureActionStage(program: .posture(ActionStageTests.breathing, triggers: nil),
                                          parameters: WalkParameters(slopeDegrees: slope), time: 0, body: body)
            GroundSitTests.advance(&stage, to: 2)
            func tipAndGrip(_ s: FigureActionStage) -> (tip: Vec2, gap: Double, grip: Vec2, far: Vec2) {
                let j = s.engineNow().interpolated().joints
                let m = FigureSkin(joints: j, flex: 0, skeleton: skeleton).bones[BoneID.cane.rawValue]
                let tip = m.apply(hold.tip), ground = j.groundY + j.tangent * (tip.x - j.originX)
                return (tip, (tip.y - ground) * 240, j.arms.near.wrist, j.arms.far.hand)
            }
            let start = tipAndGrip(stage)
            stage.player.play(clip: name)
            var gap = 0.0, slide = 0.0, onShaft = Double.infinity
            GroundSitTests.advance(&stage, to: 2 + FigureClipLibrary.bundled[name]!.duration * body.tempo + 1.5) { _, s in
                let now = tipAndGrip(s)
                gap = max(gap, abs(now.gap))
                slide = max(slide, abs(now.tip.x - start.tip.x) * 240)
                // The far hand's distance from the cane's shaft (grip to tip), PSD px.
                let d = Vec2(x: now.tip.x - now.grip.x, y: now.tip.y - now.grip.y)
                let u = max(0, min(1, ((now.far.x - now.grip.x) * d.x + (now.far.y - now.grip.y) * d.y) / (d.x * d.x + d.y * d.y)))
                onShaft = min(onShaft, hypot(now.far.x - now.grip.x - u * d.x, now.far.y - now.grip.y - u * d.y) * 240)
            }
            #expect(gap < 1 && slide < 1, "\(name) on \(slope)°: the tip \(gap) px off the ground, slid \(slide) px")
            if name == "cane_rest" { #expect(onShaft < 3, "\(name) on \(slope)°: the far hand \(onShaft) px from the shaft at its nearest") }
        }
    }
}
