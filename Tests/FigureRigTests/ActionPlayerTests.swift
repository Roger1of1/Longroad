import Foundation
import Testing
@testable import FigureRig

/// The action player's behaviour: determinism, planted feet, every clip to its end, the pose it hands the renderer.
@Suite("FigureActionPlayer")
struct ActionPlayerTests {
    static func walk(_ slope: Double) -> WalkParameters { WalkParameters(labBody: 0, labSpirit: 1, gait: .c, slopeDegrees: slope) }

    /// Irregular frame times, as a display link might deliver them.
    static func frameTimes(until end: Double) -> [Double] {
        let count = Int(end * 60)
        return (1...count).map { (frame: Int) -> Double in
            let late: Double = frame % 7 == 0 ? 0.004 : 0
            return Double(frame) / 60 + late
        }
    }

    @Test("kinematics: channels decompose and rebuild the walk and the stand exactly (the lab's test)")
    func channelsRoundTrip() {
        for slope in [0.0, 5, 11] {
            let p = Self.walk(slope), tangent = tan(slope * RigMath.degree)
            for posture in [WalkSolver.Posture.walking, .standing(front: 0), .standing(front: 1)] {
                var s = WalkState(slopeDegrees: slope)
                var worst = 0.0
                for _ in 0..<120 {
                    var j = WalkSolver.step(&s, parameters: p, dt: 1 / 240, posture: posture, breathing: false)
                    for _ in 0..<3 { j = WalkSolver.step(&s, parameters: p, dt: 1 / 240, posture: posture, breathing: false) }
                    let k = ClipKinematics.forward(ClipKinematics.decompose(j, rootX: s.hipX, tangent: tangent), tangent: tangent)
                    let pairs = [(j.hip, k.hip), (j.spineMid, k.spineMid), (j.neck, k.neck), (j.headBase, k.headBase), (j.head, k.head)]
                        + (0...1).flatMap { i in [(j.legs[i].knee, k.legs[i].knee), (j.legs[i].ankle, k.legs[i].ankle),
                                                  (j.arms[i].shoulder, k.arms[i].shoulder), (j.arms[i].elbow, k.arms[i].elbow),
                                                  (j.arms[i].wrist, k.arms[i].wrist), (j.arms[i].hand, k.arms[i].hand)] }
                    worst = max(worst, pairs.map { ($0 - $1).length }.max()!)
                    worst = max(worst, abs(j.legs.near.pitch - k.legs.near.pitch), abs(j.legs.far.pitch - k.legs.far.pitch))
                }
                #expect(worst < 1e-9, "\(posture) on \(slope)°: \(worst)")
            }
        }
    }

    @Test("mulberry32 gives the lab's numbers (the reference values for seed 1)")
    func randomNumbers() {
        var r = Mulberry32(seed: 1)
        let first = (0..<3).map { _ in (r.next() * 1e9).rounded() / 1e9 }
        #expect(first == [0.627073941, 0.002735721, 0.52744704])
        var breath = Mulberry32(seed: 3 ^ 0x9E37_79B9)
        let v = breath.next()
        #expect(v >= 0 && v < 1)
    }

    @Test("foot contacts round-trip through the stance model (the lab's test)")
    func contacts() {
        for th in [0.0, 5, 18] {
            for roll in [-50.0, -10, 0, 12, 25] {
                let foot = ClipKinematics.foot(FootContact(x: 0.3, y: 0.1, roll: roll), support: th)
                let leg = LabJoints.Leg(knee: .zero, ankle: foot.ankle, pitch: foot.pitch, toe: foot.toe, miss: 0)
                let c = ClipKinematics.contact(leg, support: th)
                #expect(abs(c.x - 0.3) < 1e-12 && abs(c.y - 0.1) < 1e-12 && abs(c.roll - roll) < 1e-12)
            }
        }
    }

    @Test("deterministic: the same calls and frame times give the same poses, bit for bit; fixed steps at any frame rate")
    func deterministic() throws {
        let fixture = try ClipFixture.load()
        let clips = try FigureClipLibrary.loadBundled()
        for sequence in [fixture.sequences[0], fixture.sequences[3]] {
            var stepped = ClipReplay(sequence, clips: clips), framed = ClipReplay(sequence, clips: clips)
            var again = ClipReplay(sequence, clips: clips)
            let times = Self.frameTimes(until: Double(sequence.steps) / FigureActionPlayer.stepRate)
            for (k, t) in times.enumerated() {
                stepped.advance(to: t, everyStep: true)
                framed.advance(to: t)
                again.advance(to: t)
                guard k % 3 == 0 else { continue }
                let pose = framed.player.pose()
                #expect(pose == again.player.pose(), "\(sequence.name) at \(t)")
                #expect(pose == stepped.player.pose(), "\(sequence.name) at \(t): one frame and every step differ")
                #expect(framed.player.attachments == stepped.player.attachments)
            }
        }
    }

    /// What holds foot `i` in place now, or nil: a stop's or a start's planted foot, a clip's foot target at full weight
    /// (captured where the foot was), or the stand's own feet while no clip targets that foot.
    static func pin(_ p: FigureActionPlayer, _ i: Int) -> String? {
        switch p.loco.mode {
        case .walk:
            return nil
        case .toStand, .toWalk:
            if case .planted = p.loco.pins[i] { return p.loco.mode == .toStand ? "planted in a stop" : "planted in a start" }
            return nil
        case .stand:
            let effector: FigureClip.Effector = i == 0 ? .foot0 : .foot1
            var w = 0.0
            for instance in p.tracks.joined() {
                guard let target = instance.clip.clip.ik[effector] else { continue }
                w = max(w, min(1, max(0, FigureClip.value(of: target.weight, at: instance.t))) * instance.weight)
            }
            return w >= 1 ? "a clip's foot target" : w == 0 ? "the stand" : nil
        }
    }

    /// The stand's own feet are not pinned in the lab: the stand solver's soft knee IK lets them drift with the hip's 7 s
    /// sway, up to 0.52 px peak to peak (`createRig`'s standing posture), and the player pins the legs to them.
    static let standDrift = 0.6

    @Test("planted feet hold: no slip over 0.5 px while pinned (a stop's or start's planted foot, a clip's foot target)")
    func footPins() throws {
        let fixture = try ClipFixture.load()
        let clips = try FigureClipLibrary.loadBundled()
        var worst: [String: Double] = [:], pinnedSteps: [String: Int] = [:]
        for sequence in fixture.sequences {
            var replay = ClipReplay(sequence, clips: clips)
            var anchor: [(contact: FootContact, pin: String)?] = [nil, nil]
            let th = sequence.slopeDegrees
            for step in 1...sequence.steps {
                replay.step(to: step)
                for i in 0...1 {
                    guard let pin = Self.pin(replay.player, i) else {
                        anchor[i] = nil
                        continue
                    }
                    let c = ClipKinematics.contact(replay.player.current.joints.legs[i], support: th)
                    pinnedSteps[pin, default: 0] += 1
                    if let a = anchor[i], a.pin == pin {
                        let slip = hypot(c.x - a.contact.x, c.y - a.contact.y) * RigSkeleton.unit
                        worst[pin] = max(worst[pin] ?? 0, slip)
                        let limit = pin == "the stand" ? Self.standDrift : 0.5
                        #expect(slip < limit, "\(sequence.name): foot \(i) slips \(slip) px at step \(step), \(pin)")
                    } else {
                        anchor[i] = (c, pin)
                    }
                }
            }
        }
        print("FOOTPINS \(worst.sorted { $0.key < $1.key })")
        // The real pins hold exactly; the stand drifts as in the lab.
        for pin in ["planted in a stop", "planted in a start", "a clip's foot target"] { #expect((worst[pin] ?? 1) < 1e-6, "\(pin)") }
        for pin in ["planted in a stop", "planted in a start", "a clip's foot target", "the stand"] {
            #expect((pinnedSteps[pin] ?? 0) > 100, "\(pin): \(pinnedSteps[pin] ?? 0) steps")
        }
    }

    @Test("every clip plays to its end from a walk, with its chain, on 0° and 5° (the lab's test)", arguments: [0.0, 5])
    func everyClip(_ slope: Double) throws {
        let clips = try FigureClipLibrary.loadBundled()
        for name in clips.names {
            var player = FigureActionPlayer(parameters: Self.walk(slope), clips: clips, seed: 1)
            player.placeWalking(at: -4)
            let queued = player.play(clip: name)
            #expect(queued)
            var t = 0.0, releaseAt: Double?
            var started: [String] = []
            var worstMiss = 0.0
            while t < 20 {
                t += 1.0 / 30
                for e in player.advance(to: t) where e.name == "clipStart" {
                    started.append(e.source)
                    if clips[e.source]?.loop != nil { releaseAt = t + 1 }
                }
                if let at = releaseAt, t >= at {
                    player.release()
                    releaseAt = nil
                }
                worstMiss = max(worstMiss, player.current.joints.legs.near.miss, player.current.joints.legs.far.miss)
                if !player.isBusy && player.locomotion == .standing && !started.isEmpty { break }
            }
            #expect(!player.isBusy, "\(name) on \(slope)° never finished")
            var chain = [name]
            while let next = clips[chain.last!]?.next { chain.append(next) }
            #expect(started == chain, "\(name) on \(slope)°: played \(started)")
            #expect(worstMiss * RigSkeleton.unit < 2, "\(name) on \(slope)°: a foot misses its target by \(worstMiss * RigSkeleton.unit) px")
        }
    }

    @Test("a seat target follows the seat: the hips land on a higher stone (the lab's test)")
    func seat() {
        for height in [0.6, 0.75, 0.95] {
            var player = FigureActionPlayer(parameters: Self.walk(0), seed: 1)
            player.seat = FigureClip.Seat(x: -0.45, height: height, depth: 1)
            player.play(clip: "sit_down")
            player.advance(to: 45.0 / 30)
            #expect(abs(player.current.joints.hip.y - (height + 0.31)) < 0.02, "a \(height) seat: hip at \(player.current.joints.hip.y)")
        }
    }

    @Test("blinks: on schedule, 100–150 ms each (the lab's test)")
    func blinks() {
        var player = FigureActionPlayer(parameters: Self.walk(5), seed: 3)
        var closed: [(start: Double, length: Double)] = []
        var start: Int?
        for step in 1...(20 * 240) {
            player.advance(to: Double(step) / 240)
            let blinking = player.attachments["features"] != nil
            if blinking && start == nil { start = step }
            if !blinking, let s = start {
                closed.append((Double(s) / 240, Double(step - s) / 240))
                start = nil
            }
        }
        #expect(closed.count >= 3 && closed.count <= 9, "\(closed.count) blinks in 20 s")
        for blink in closed { #expect(blink.length >= 0.099 && blink.length <= 0.151, "a blink lasts \(blink.length) s") }
        for (a, b) in zip(closed, closed.dropFirst()) { #expect(b.start - a.start >= 0.2 && b.start - a.start <= 6.2) }
        // No blinks when they are off.
        var still = FigureActionPlayer(parameters: Self.walk(5), seed: 3, options: .init(blinks: false))
        for step in stride(from: 24, through: 20 * 240, by: 24) {
            still.advance(to: Double(step) / 240)
            #expect(still.attachments.isEmpty)
        }
    }

    @Test("the pose: every part once, attachments, the clip's draw order, the hair bending, figure space under the root")
    func pose() throws {
        let fixture = try ClipFixture.load()
        var replay = ClipReplay(fixture.sequences[2], clips: try FigureClipLibrary.loadBundled())   // scratch_head standing
        var sawScratch = false, sawBentHair = false
        for step in stride(from: 12, through: fixture.sequences[2].steps, by: 12) {
            _ = replay.step(to: step)
            let player = replay.player, pose = player.pose()
            #expect(Set(pose.parts.map(\.part)) == Set(FigurePart.allCases) && pose.parts.count == FigurePart.allCases.count)
            for part in pose.parts {
                #expect(part.attachment == player.attachments[part.part.rawValue])
                for strip in part.strips {
                    let m = strip.transform
                    let finite = [m.a, m.b, m.c, m.d, m.tx, m.ty].allSatisfy { $0.isFinite }
                    #expect(finite, "\(part.part)")
                    let box = part.part.artBox
                    #expect(strip.source.x + strip.source.width <= box.width + 1e-9 && strip.source.y + strip.source.height <= box.height + 1e-9)
                }
            }
            let order = pose.parts.map(\.part)
            if player.arrangement == FigureClip.Arrangement.nearHandFront.rawValue {
                #expect(order.firstIndex(of: .handNear)! == order.firstIndex(of: .hair)! + 1)
                #expect(order.firstIndex(of: .upperArmNear)! < order.firstIndex(of: .face)!)
            } else {
                #expect(order == FigureSkin.drawOrder)
            }
            if pose.parts.first(where: { $0.part == .handNear })?.attachment == "scratch" { sawScratch = true }
            if abs(player.hairRotation) > 0.05 {
                sawBentHair = true
                #expect(pose.parts.first { $0.part == .hair }!.strips.count > 1)
            }
            // Figure space: origin on the ground under the root; standing, the feet stay near it.
            let joints = player.joints()
            #expect(abs(player.distance - player.current.channels[ChannelPose.rootX] * RigSkeleton.unit) < 1e-9)
            let feetNearRoot = joints.legs.allSatisfy { abs($0.ankle.x) < 120 && $0.ankle.y < 0 && $0.ankle.y > -60 }
            #expect(feetNearRoot)
        }
        #expect(sawScratch && sawBentHair)
        // The walk's own rig keeps the hair one rigid strip and no attachments.
        var rig = FigureRig()
        rig.advance(to: 1)
        let walkPose = rig.pose()
        #expect(walkPose.parts.first { $0.part == .hair }!.strips.count == 1)
        #expect(walkPose.parts.allSatisfy { $0.attachment == nil })
    }

    @Test("commands: unknown clips are refused, release and stop only act when they can, a long gap is skipped")
    func commands() {
        var player = FigureActionPlayer(parameters: Self.walk(0))
        let refused = !player.play(clip: "juggle")
        #expect(refused)
        #expect(!player.isBusy && player.locomotion == .standing)
        player.stopWalking()
        player.release()
        player.advance(to: 1)
        #expect(player.locomotion == .standing && !player.isBusy)
        player.placeWalking()
        #expect(player.locomotion == .walking && player.walkShare == 1)
        player.advance(to: 1000)
        #expect(player.locomotion == .walking && player.steps == 1000 * 240)
        let wave = FigureClip(name: "wave", duration: 1.5, track: .gesture, mask: [.uarm0: 1, .farm0: 1], entry: .any,
                              bones: [.uarm0: [.rot: [.init(t: 0, v: 4), .init(t: 0.5, v: 150, ease: .named(.out)), .init(t: 1.1, v: 150), .init(t: 1.5, v: 4)]]])
        let added = player.play(clip: wave)
        #expect(added)
        player.advance(to: 1000.5)
        #expect(player.locomotion == .walking && player.playing.map(\.clip) == ["wave"])
        player.advance(to: 1003)
        #expect(!player.isBusy)
    }
}

@Suite("FigureActionPlayer performance")
struct ActionPlayerPerformanceTests {
    @Test("a step takes under 0.5 ms in a debug build (0.1 ms optimized); a pose under 8 ms (1 ms)")
    func step() throws {
        // Measured on Linux (x86-64) while sitting down with every IK target: see the README.
        var player = FigureActionPlayer(parameters: WalkParameters(slopeDegrees: 0), clips: try FigureClipLibrary.loadBundled())
        player.play(clip: "sit_down")
        player.advance(to: 0.5)
        let clock = ContinuousClock()
        let start = clock.now
        player.advance(to: 1.5)   // 240 steps
        let perStep = (clock.now - start) / 240
        var poseTime = Duration.zero
        for i in 1...60 {
            player.advance(to: 1.5 + Double(i) / 60)
            let t = clock.now
            _ = player.pose()
            poseTime += clock.now - t
        }
        let perPose = poseTime / 60
        print("PLAYERPERF step \(perStep), pose \(perPose)")
        #if DEBUG
        #expect(perStep < .microseconds(500), "\(perStep) a step")
        #expect(perPose < .milliseconds(8), "\(perPose) a pose")
        #else
        #expect(perStep < .microseconds(100), "\(perStep) a step")
        #expect(perPose < .milliseconds(1), "\(perPose) a pose")
        #endif
    }
}
