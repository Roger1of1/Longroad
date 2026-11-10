import Foundation
import Testing
@testable import FigureRig

/// The action player's public API as `main`'s first port of it had it (merged into this player on 31 October 2026,
/// `claude/animation-main`): the clock (`update(by:)` against `advance(to:)`), the stop and the start, inputs a caller could
/// get wrong, stills for widgets, and the hand-over to the walk after the stretch at a focus session's end. The behaviours
/// both ports tested (every clip to its end, the seat, the blinks, the pose, the cost of a frame) are in `ActionPlayerTests`.
@Suite("FigureActionPlayer API")
struct FigureActionPlayerTests {
    static func player(slope: Double = 5, seed: UInt32 = 3, time: Double = 0) -> FigureActionPlayer {
        FigureActionPlayer(parameters: WalkParameters(labBody: 0, labSpirit: 1, gait: .c, slopeDegrees: slope), seed: seed, time: time)
    }

    static func finite(_ pose: FigurePose) -> Bool {
        pose.parts.allSatisfy { part in
            part.strips.allSatisfy { s in [s.transform.a, s.transform.b, s.transform.c, s.transform.d, s.transform.tx, s.transform.ty].allSatisfy(\.isFinite) }
        }
    }

    @Test("update(by:) is the lab's update(dt): whole steps, deterministic, the same frames as advance(to:) on the steps")
    func clock() throws {
        func run() -> ([FigurePose], [[FigureActionPlayer.Event]]) {
            var p = Self.player()
            p.placeWalking()
            p.play(clip: "sit_down")
            var poses: [FigurePose] = [], events: [[FigureActionPlayer.Event]] = []
            for frame in 0..<180 {
                events.append(p.update(by: 1 / 30))
                if frame % 9 == 0 { poses.append(p.pose()) }
            }
            return (poses, events)
        }
        let first = run(), second = run()
        #expect(first.0 == second.0 && first.1 == second.1)
        // A player on a clock far from 0 (the screen's), advanced to every eighth step, makes the same frames and events.
        let start = 1_000_000.0
        var a = Self.player(), b = Self.player(time: start)
        a.placeWalking()
        b.placeWalking()
        a.play(clip: "stretch")
        b.play(clip: "stretch")
        var eventsA: [String] = [], eventsB: [String] = []
        for frame in 1...90 {
            eventsA += a.update(by: 1 / 30).map(\.name)
            eventsB += b.advance(to: start + Double(frame) * 8 / 240).map(\.name)
            #expect(a.current.joints == b.current.joints, "frame \(frame)")
        }
        #expect(eventsA == eventsB && eventsA.contains("clipStart"))
        #expect(a.pose() == b.pose())
        #expect(a.time == Double(90 * 8) / 240)
        // Half a step on: between the last two steps.
        var c = b
        c.advance(to: start + 90 * 8 / 240 + 0.5 / 240)
        var d = c
        d.advance(to: start + (90 * 8 + 1) / 240)
        let before = b.joints().hip.x, mid = c.joints().hip.x, after = d.joints().hip.x
        #expect(min(before, after) - 1e-9 <= mid && mid <= max(before, after) + 1e-9 && before != after)
        // An earlier time is ignored; update(by:) takes at least one step and at most maxCatchUp seconds.
        let t = c.time
        c.advance(to: start)
        #expect(c.time == t)
        let steps = a.steps
        a.update(by: 0)
        #expect(a.steps == steps + 1)
        a.update(by: 100)
        #expect(a.steps == steps + 1 + Int(FigureActionPlayer.maxCatchUp * FigureActionPlayer.stepRate))
    }

    @Test("stop and start: the hip's speed never jumps, planted feet never slide")
    func stopAndStart() {
        var p = Self.player()
        p.placeWalking()
        p.stopWalking()
        var hips: [Double] = [], standing: [Sides<Double>] = []
        for i in 0..<(240 * 6) {
            if i == 240 * 3 { p.startWalking() }
            p.update(by: 1 / 240)
            let j = p.current.joints
            hips.append(j.hip.x)
            if p.locomotion == .standing {
                standing.append(j.legs.map { ClipKinematics.reference.contact($0, support: 5, ground: p.tangent).x })
            }
        }
        #expect(p.locomotion == .walking)
        var worst = 0.0
        for i in 2..<hips.count { worst = max(worst, abs((hips[i] - hips[i - 1]) * 240 - (hips[i - 1] - hips[i - 2]) * 240)) }
        #expect(worst < 0.05, "the hip's velocity jumps by \(worst) units/s in one step")
        #expect(standing.count > 100)
        for side in 0...1 {
            let xs = standing.map { $0[side] }
            #expect(xs.max()! - xs.min()! < 0.002, "foot \(side) slides while standing")
        }
    }

    @Test("survives inputs a caller could get wrong")
    func robust() throws {
        var p = Self.player()
        p.placeWalking(at: .nan, phase: .infinity)
        #expect(p.distance.isFinite && p.locomotion == .walking)
        let unknown = p.play(clip: "no_such_clip"), known = p.play(clip: "stretch", fade: .nan)
        #expect(!unknown && known)
        p.seat = FigureClip.Seat(x: .nan, height: 1, depth: 1)
        p.seat = FigureClip.Seat(x: 0, height: -1, depth: 1)
        p.seat = FigureClip.Seat(x: 0, height: 1, depth: 0)
        #expect(p.seat == nil)
        p.setSlope(.nan)
        p.setSlope(120)
        #expect(p.slopeDegrees == 5)
        var clock = p.clock
        for dt in [Double.nan, .infinity, -1, 0, 1e300] {
            p.update(by: dt)
            #expect(p.clock - clock <= FigureActionPlayer.maxCatchUp + 1e-9)
            clock = p.clock
        }
        p.release(track: .gesture)
        p.cut(track: .gesture, fade: -.infinity)
        for time in [Double.nan, -1, 10, 1e12, 1e300, .infinity] {
            p.advance(to: time)
            #expect(p.clock - clock <= FigureActionPlayer.maxCatchUp + 1e-9, "advance(to: \(time))")
            clock = p.clock
        }
        #expect(p.time == 1e12, "a time the step count cannot hold is ignored")
        #expect(Self.finite(p.pose()))
        // Built with values it cannot walk with: a slope that is not finite or too steep reads as level; a gait that divides by
        // zero walks with the default set's values.
        var gait = WalkParameters.defaultGait
        gait.cycle = 0
        gait.beta = 1
        for parameters in [WalkParameters(slopeDegrees: .infinity), WalkParameters(slopeDegrees: 95), WalkParameters(gait: gait)] {
            var q = FigureActionPlayer(parameters: parameters)
            #expect(q.slopeDegrees.isFinite && abs(q.slopeDegrees) < 89)
            q.placeWalking()
            q.play(clip: "stretch")
            q.advance(to: 3)
            #expect(Self.finite(q.pose()))
        }
        let sitIdle = try #require(FigureClipLibrary.bundled["sit_idle"])
        let still = FigureActionPlayer.still(of: sitIdle, at: .nan, parameters: WalkParameters(slopeDegrees: .infinity),
                                             seat: FigureClip.Seat(x: .nan, height: 0, depth: 0))
        #expect(still.pose.parts.count == 20 && Self.finite(still.pose))
    }

    @Test("a still of each clip: every part, its attachments, the clip's draw order")
    func stills() throws {
        let clips = FigureClipLibrary.bundled
        let stretch = FigureActionPlayer.still(of: try #require(clips["stretch"]), at: 1.2, parameters: WalkParameters(slopeDegrees: 0))
        #expect(stretch.attachments["features"] == "eyesClosed" && stretch.attachments["eye_hi"] == PartPose.hidden, "\(stretch.attachments)")
        #expect(stretch.slotAttachments["eye"] == "closed")
        let sitting = FigureActionPlayer.still(of: try #require(clips["sit_idle"]), at: 1, parameters: WalkParameters(slopeDegrees: 0))
        #expect(sitting.joints.hip.y > -330 && sitting.joints.hip.x < -100, "the hips on the seat, behind the feet: \(sitting.joints.hip)")
        let scratch = FigureActionPlayer.still(of: try #require(clips["scratch_head"]), at: 1.2, parameters: WalkParameters(slopeDegrees: 0))
        if let order = scratch.drawOrder {
            let names = ArtSet.order(FigureSkin.drawOrder.map(\.rawValue), order.moves)
            #expect(scratch.pose.parts.map(\.part.rawValue) == names)
        }
        for name in clips.names {
            let clip = clips[name]!
            for t in [0, clip.duration / 2, clip.duration] {
                for front in 0...1 {
                    let s = FigureActionPlayer.still(of: clip, at: t, front: front)
                    #expect(s.pose.parts.count == 20 && Self.finite(s.pose), "\(name) at \(t)")
                    for part in s.pose.parts { #expect(part.attachment == s.attachments[part.part.rawValue]) }
                }
            }
        }
    }

    /// The farthest any point of `a`'s skeleton lies from `b`'s (PSD px).
    static func apart(_ a: FigureJoints, _ b: FigureJoints) -> Double {
        func d(_ p: FigureJoints.Point, _ q: FigureJoints.Point) -> Double { hypot(p.x - q.x, p.y - q.y) }
        var points = [(a.hip, b.hip), (a.spineMid, b.spineMid), (a.neck, b.neck), (a.headBase, b.headBase), (a.head, b.head)]
        for side in 0...1 {
            points += [(a.legs[side].knee, b.legs[side].knee), (a.legs[side].ankle, b.legs[side].ankle)]
            points += [(a.arms[side].elbow, b.arms[side].elbow), (a.arms[side].hand, b.arms[side].hand)]
        }
        points += zip(a.scarf, b.scarf).map { ($0, $1) }
        return points.map { d($0.0, $0.1) }.max() ?? 0
    }

    /// The hand-over SceneRendering's `RigPoseSource` makes after the stretch at a focus session's end: the player, walking, and
    /// a rig started at its phase, each about its own origin (the two walks are in different worlds).
    @Test("a walk taking over from the player blends joint by joint: the player's pose at 0, the rig's at 1, the bodies agree")
    func handingOver() throws {
        var p = Self.player()
        p.play(clip: "stretch")
        p.startWalking()
        var walking: Double?
        for step in 1...(240 * 8) where walking == nil {
            let events = p.advance(to: Double(step) / 240)
            if events.contains(where: { $0.name == "walking" }) { walking = Double(step) / 240 }
        }
        let at = try #require(walking, "the stretch ends and the player walks on")
        let phase = p.joints().phase
        var rig = FigureRig(parameters: p.parameters, stripTolerance: p.stripTolerance,
                            time: at - (Double(FigureRig.warmUpCycles) + phase) * p.parameters.cycleDuration)
        rig.advance(to: at)
        #expect(abs(rig.phase - phase) < 0.005, "the rig at the player's phase: \(rig.phase) vs \(phase)")
        // The player walks on from where it stood (its root ahead of 0); the rig's world is its own. About their origins the
        // bodies are the same walk: hip and legs within a pixel; the scarf, breath and follow-through apart.
        #expect(p.distance > 50)
        let player = p.joints(), walk = rig.joints()
        #expect(hypot(player.hip.x - walk.hip.x, player.hip.y - walk.hip.y) < 1)
        for side in 0...1 {
            #expect(hypot(player.legs[side].ankle.x - walk.legs[side].ankle.x, player.legs[side].ankle.y - walk.legs[side].ankle.y) < 1)
        }
        // The strips are tiled adaptively (a tile splits where its fit strays), so compare where the poses put each part's art:
        // the centre of every strip of `a`, mapped by the strip of `b` that holds it. The player bends the hair in strips.
        func farthest(_ a: FigurePose, _ b: FigurePose) -> Double {
            var worst = 0.0
            for (x, y) in zip(a.parts, b.parts) {
                guard x.part == y.part else { return .infinity }
                for strip in x.strips {
                    let cx = strip.source.x + strip.source.width / 2, cy = strip.source.y + strip.source.height / 2
                    let here = strip.transform.apply(x: cx, y: cy)
                    let holder = y.strips.first {
                        cx >= $0.source.x && cx <= $0.source.x + $0.source.width && cy >= $0.source.y && cy <= $0.source.y + $0.source.height
                    }
                    guard let there = holder?.transform.apply(x: cx, y: cy) else { return .infinity }
                    worst = max(worst, hypot(here.x - there.x, here.y - there.y))
                }
            }
            return worst
        }
        // Within the strips' tolerance: the same deformation, cut into tiles a little differently where a fit is near the limit.
        let tolerance = p.stripTolerance
        #expect(farthest(p.pose(handingOverTo: rig, weight: 0), p.pose()) <= tolerance, "weight 0: the player's pose")
        #expect(farthest(p.pose(handingOverTo: rig, weight: 1), rig.pose()) <= tolerance, "weight 1: the rig's pose")
        #expect(farthest(p.pose(handingOverTo: rig, weight: .nan), rig.pose()) <= tolerance, "not finite: the rig's")
        let half = p.pose(handingOverTo: rig, weight: 0.5)
        #expect(half.parts.count == 20 && Self.finite(half))
        #expect(farthest(half, p.pose()) > 0.5 && farthest(half, rig.pose()) > 0.5, "halfway is neither")
        // Joint by joint: halfway, each joint halfway (the aligned skeletons, through `aboutOrigin`).
        let mine = p.interpolated().joints.aboutOrigin, theirs = rig.skeleton().aboutOrigin
        let mid = FigureJoints(LabJoints.interpolate(mine, theirs, 0.5))
        #expect(Self.apart(mid, FigureJoints(mine)) <= Self.apart(FigureJoints(mine), FigureJoints(theirs)) / 2 + 1e-9)
        #expect(Self.apart(FigureJoints(mine), player) < 1e-6 && Self.apart(FigureJoints(theirs), walk) < 1e-6,
                "moving a skeleton to the origin keeps it in figure space")
    }
}
