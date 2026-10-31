import Foundation
import Testing
@testable import FigureRig

/// The action player's behaviour (the lab's `tools/test_player.js`, run on the Swift player) and its public API: the clock,
/// the poses it hands the renderer, stills, and inputs it must survive.
@Suite("FigureActionPlayer")
struct FigureActionPlayerTests {
    static let clips = Result { try ClipFixture.labClips() }

    static func player(slope: Double = 5, seed: UInt32 = 3) throws -> FigureActionPlayer {
        FigureActionPlayer(parameters: WalkParameters(labBody: 0, labSpirit: 1, gait: .c, slopeDegrees: slope),
                           clips: Array(try clips.get().values), options: .init(seed: seed))
    }

    static func finite(_ pose: FigurePose) -> Bool {
        pose.parts.allSatisfy { part in
            part.strips.allSatisfy { s in [s.transform.a, s.transform.b, s.transform.c, s.transform.d, s.transform.tx, s.transform.ty].allSatisfy(\.isFinite) }
        }
    }

    @Test("the player is deterministic: the same calls give the same poses and events")
    func deterministic() throws {
        func run() throws -> ([FigurePose], [[FigureActionPlayer.Event]]) {
            var p = try Self.player()
            p.startWalking()
            p.play("sit_down")
            var poses: [FigurePose] = [], events: [[FigureActionPlayer.Event]] = []
            for frame in 0..<180 {
                events.append(p.update(by: 1 / 30))
                if frame % 9 == 0 { poses.append(p.pose()) }
            }
            return (poses, events)
        }
        let a = try run(), b = try run()
        #expect(a.0 == b.0)
        #expect(a.1 == b.1)
    }

    @Test("stop and start: the hip never jumps, planted feet never slide")
    func stopAndStart() throws {
        var p = try Self.player()
        p.startWalking()
        p.stop()
        var hips: [Double] = [], standing: [Sides<Double>] = []
        for i in 0..<(240 * 6) {
            if i == 240 * 3 { p.walk() }
            p.update(by: 1 / 240)
            let j = p.frame.joints
            hips.append(j.hip.x)
            if p.locomotion == .stand {
                standing.append(j.legs.map { ClipKinematics.contact($0, support: 5).x })
            }
        }
        #expect(p.locomotion == .walk)
        var worst = 0.0
        for i in 2..<hips.count { worst = max(worst, abs((hips[i] - hips[i - 1]) * 240 - (hips[i - 1] - hips[i - 2]) * 240)) }
        #expect(worst < 0.05, "the hip's velocity jumps by \(worst) units/s in one step")
        #expect(standing.count > 100)
        for side in 0...1 {
            let xs = standing.map { $0[side] }
            #expect(xs.max()! - xs.min()! < 0.002, "foot \(side) slides while standing")
        }
    }

    @Test("every clip plays to its end from a walk, with its chain, on 0° and 5°", arguments: [0.0, 5])
    func everyClip(_ slope: Double) throws {
        let clips = try Self.clips.get()
        for name in clips.keys.sorted() {
            var p = try Self.player(slope: slope, seed: 1)
            p.startWalking(atX: -4 * 240)
            p.play(name)
            var started: [String] = [], releaseAt: Int?
            for frame in 0..<600 {
                for e in p.update(by: 1 / 30) where e.name == "clipStart" {
                    started.append(e.source)
                    if clips[e.source]?.loop != nil { releaseAt = frame + 30 }
                }
                if frame == releaseAt { p.release() }
                for leg in [p.frame.joints.legs.near, p.frame.joints.legs.far] {
                    #expect(leg.miss * 240 < 2, "\(name) \(slope)°: a foot misses its target by \(leg.miss * 240) px")
                }
                if frame % 10 == 0 { #expect(Self.finite(p.pose())) }
                if !p.isBusy && p.locomotion == .stand && !started.isEmpty { break }
            }
            #expect(!p.isBusy, "\(name) never finished")
            var chain = [name]
            while let next = clips[chain.last!]?.next { chain.append(next) }
            #expect(started == chain, "\(name): played \(started)")
        }
    }

    @Test("a seat target follows the seat: the hips land on a higher stone")
    func seat() throws {
        for height in [0.6, 0.75, 0.95] {
            var p = try Self.player(slope: 0, seed: 1)
            p.startStanding()
            p.setSeat(.init(x: -0.45 * 240, height: height * 240, depth: 240))
            p.play("sit_down")
            for _ in 0..<45 { p.update(by: 1 / 30) }
            #expect(abs(p.frame.joints.hip.y - (height + 0.31)) < 0.02, "hip over a \(height) seat")
            #expect(abs(p.currentSeat!.height - height * 240) < 1e-9)
        }
    }

    @Test("blinks: on schedule, 100–150 ms, and a clip showing its own eyes wins")
    func blinks() throws {
        var p = try Self.player()
        p.startStanding()
        var closed: [(start: Double, length: Double)] = [], start: Int?
        for i in 0..<(240 * 20) {
            p.update(by: 1 / 240)
            let blinking = p.swaps[.features] != nil
            if blinking && start == nil { start = i }
            if !blinking, let s = start {
                closed.append((Double(s) / 240, Double(i - s) / 240))
                start = nil
            }
        }
        #expect(closed.count >= 3 && closed.count <= 9, "\(closed.count) blinks in 20 s")
        for c in closed { #expect(c.length >= 0.099 && c.length <= 0.151, "a blink lasts \(c.length) s") }
        for k in 1..<closed.count {
            let gap = closed[k].start - closed[k - 1].start
            #expect(gap >= 0.2 && gap <= 6.2, "gap \(gap)")
        }
        var quiet = FigureActionPlayer(parameters: WalkParameters(), options: .init(seed: 3, blinks: false))
        for _ in 0..<600 { quiet.update(by: 1 / 30) }
        #expect(quiet.swaps.isEmpty)
    }

    @Test("the poses: every part once, in the frame's draw order, the hair in strips while it follows through")
    func poses() throws {
        var p = try Self.player(slope: 0, seed: 2)
        p.startStanding()
        p.play("scratch_head")
        var arranged = 0
        for frame in 0..<75 {
            p.update(by: 1 / 30)
            let pose = p.pose()
            #expect(pose.parts.map(\.part) == p.drawOrder)
            #expect(Set(pose.parts.map(\.part)) == Set(FigurePart.allCases) && pose.parts.count == 20)
            #expect(Self.finite(pose))
            if p.drawOrder != FigureSkin.drawOrder { arranged += 1 }
            guard frame == 40 else { continue }
            #expect(p.swaps[.handNear] == "scratch")
            #expect(pose.parts.first { $0.part == .hair }!.strips.count > 1)
            #expect(p.playing.map(\.name) == ["scratch_head"] && p.playing.first?.track == .gesture)
            // Figure space's origin is the ground under the root, which stays where the stand put it.
            #expect(p.rootX == 0)
            let j = p.joints()
            #expect(j.hip.y < -400 && abs(j.legs[0].ankle.y) < 120)
        }
        #expect(arranged > 10)
        #expect(!p.isBusy && p.swaps[.handNear] == nil && p.drawOrder == FigureSkin.drawOrder)
    }

    @Test("advance(to:) follows a clock: on a step it is update(by:), between steps it interpolates")
    func clock() throws {
        var a = try Self.player(), b = try Self.player()
        a.startWalking()
        b.startWalking()
        a.play("stretch")
        b.play("stretch")
        let start = 1_000_000.0
        b.advance(to: start)
        var eventsA: [String] = [], eventsB: [String] = []
        for frame in 1...90 {
            eventsA += a.update(by: 1 / 30).map(\.name)
            eventsB += b.advance(to: start + Double(frame) * 8 / 240).map(\.name)
            #expect(a.frame.joints == b.frame.joints)
        }
        #expect(eventsA == eventsB)
        #expect(a.pose() == b.pose())
        // Half a step on: between the last two steps.
        var c = b
        c.advance(to: start + 90 * 8 / 240 + 0.5 / 240)
        let before = b.joints().hip.x, after = { var d = c; d.advance(to: start + 91 * 8 / 240); return d.joints().hip.x }()
        let mid = c.joints().hip.x
        #expect(min(before, after) - 1e-9 <= mid && mid <= max(before, after) + 1e-9)
        // An earlier time is ignored.
        let t = c.time
        c.advance(to: start)
        #expect(c.time == t)
    }

    @Test("survives inputs a caller could get wrong")
    func robust() throws {
        var p = try Self.player()
        p.startWalking(atX: .nan, phase: .infinity)
        let unknown = p.play("no_such_clip"), known = p.play("stretch", fade: .nan)
        #expect(!unknown && known)
        p.setSeat(.init(x: .nan, height: 1, depth: 1))
        p.setSeat(.init(x: 0, height: -1, depth: 1))
        #expect(p.currentSeat == nil)
        p.setSlope(.nan)
        p.setSlope(120)
        #expect(p.slope == 5)
        for dt in [Double.nan, .infinity, -1, 0, 1e300] { p.update(by: dt) }
        #expect(p.time <= 2 * FigureActionPlayer.maxCatchUp + 1)
        p.release(.gesture)
        let t = p.time
        p.advance(to: .nan)
        p.advance(to: 10)
        p.advance(to: 1e12)
        #expect(p.time - t <= FigureActionPlayer.maxCatchUp + 1e-9)
        #expect(Self.finite(p.pose()))
        let still = FigureActionPlayer.still(of: try #require(try Self.clips.get()["sit_idle"]), at: .nan,
                                             parameters: WalkParameters(slopeDegrees: .infinity), seat: .init(x: .nan, height: 0, depth: 0))
        #expect(still.pose.parts.count == 20 && Self.finite(still.pose))
    }

    @Test("a still of each clip: every part, its swaps, the clip's draw order")
    func stills() throws {
        let clips = try Self.clips.get()
        let stretch = FigureActionPlayer.still(of: clips["stretch"]!, at: 1.2, parameters: WalkParameters(slopeDegrees: 0))
        #expect(stretch.swaps[.handNear] == "open" && stretch.swaps[.features] == "eyesClosed" && stretch.swaps[.eyeHighlight] == FigureClip.hidden)
        #expect(stretch.pose.parts.map(\.part) == ClipArrangement.nearArmFront.apply(to: FigureSkin.drawOrder))
        let sitting = FigureActionPlayer.still(of: clips["sit_idle"]!, at: 1, parameters: WalkParameters(slopeDegrees: 0))
        #expect(sitting.joints.hip.y > -330 && sitting.joints.hip.x < -100, "the hips on the seat, behind the feet")
        for clip in clips.values {
            for t in [0, clip.duration / 2, clip.duration] {
                let s = FigureActionPlayer.still(of: clip, at: t)
                #expect(s.pose.parts.count == 20 && Self.finite(s.pose), "\(clip.name) at \(t)")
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
        var p = try Self.player()
        p.startStanding()
        p.play("stretch")
        p.walk()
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
        #expect(p.rootX > 50)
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
        let mine = p.displayed().joints.aboutOrigin, theirs = rig.skeleton().aboutOrigin
        let mid = FigureJoints(LabJoints.interpolate(mine, theirs, 0.5))
        #expect(Self.apart(mid, FigureJoints(mine)) <= Self.apart(FigureJoints(mine), FigureJoints(theirs)) / 2 + 1e-9)
        #expect(Self.apart(FigureJoints(mine), player) < 1e-6 && Self.apart(FigureJoints(theirs), walk) < 1e-6,
                "moving a skeleton to the origin keeps it in figure space")
    }

    @Test("a 30 fps frame of an action costs little: eight steps and a pose")
    func performance() throws {
        var p = try Self.player()
        p.startWalking()
        p.play("sit_down")
        for _ in 0..<30 { p.update(by: 1 / 30) }
        let clock = ContinuousClock()
        var strips = 0
        let elapsed = clock.measure {
            for _ in 0..<60 {
                p.update(by: 1 / 30)
                strips += p.pose().parts.reduce(0) { $0 + $1.strips.count }
            }
        }
        let perFrame = elapsed / 60
        print("action player: \(perFrame) a frame (eight steps and a pose), \(strips / 60) strips a pose")
        #expect(perFrame < .milliseconds(40))
    }
}
