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
                    var j = WalkSolver.step(&s, parameters: p, dt: 1 / 240, posture: posture, breathing: false, skeleton: .reference)
                    for _ in 0..<3 { j = WalkSolver.step(&s, parameters: p, dt: 1 / 240, posture: posture, breathing: false, skeleton: .reference) }
                    let k = ClipKinematics.reference.forward(ClipKinematics.reference.decompose(j, rootX: s.hipX, tangent: tangent), tangent: tangent)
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

    @Test("foot contacts round-trip through the stance model (the lab's test): exactly on the ground and outside the pivot band")
    func contacts() {
        for th in [0.0, 5, 18] {
            let tangent = tan(th * RigMath.degree)
            for roll in [-50.0, -10, 0, 12, 25] {
                for lift in [0.0, 0.1] {
                    let y = 0.3 * tangent + lift
                    let foot = ClipKinematics.reference.foot(FootContact(x: 0.3, y: y, roll: roll), support: th, ground: tangent)
                    let leg = LabJoints.Leg(knee: .zero, ankle: foot.ankle, pitch: foot.pitch, toe: foot.toe, miss: 0)
                    let c = ClipKinematics.reference.contact(leg, support: th, ground: tangent)
                    let eps = lift > 0 && roll != 0 && abs(roll) < ClipKinematics.pivotBand ? 2e-5 : 1e-12
                    #expect(abs(c.x - 0.3) < eps && abs(c.y - y) < eps && abs(c.roll - roll) < 1e-12, "\(th)° roll \(roll) lift \(lift)")
                }
            }
        }
    }

    @Test("a foot in the air turns about a pivot moving from the ball to the heel near flat: no break in the ankle's speed")
    func airbornePivot() {
        func worst(lift: Double) -> Double {
            var w = 0.0, previous: Vec2?, velocity: Vec2?
            for k in 0...120 {
                let a = ClipKinematics.reference.foot(FootContact(x: 0.3, y: lift, roll: -25 + 200 * Double(k) / 240), support: 0, ground: 0).ankle
                if let p = previous {
                    let v = Vec2(x: (a.x - p.x) * 240, y: (a.y - p.y) * 240)
                    if let pv = velocity { w = max(w, hypot(v.x - pv.x, v.y - pv.y) * 240) }
                    velocity = v
                }
                previous = a
            }
            return w
        }
        #expect(worst(lift: 0.1) < 40, "in the air")
        #expect(worst(lift: 0) > 300, "on the ground the foot still rolls on its heel or its ball")
    }

    @Test("deterministic: the same calls and frame times give the same poses, bit for bit; fixed steps at any frame rate")
    func deterministic() throws {
        let fixture = try ClipFixture.load()
        let clips = try fixture.labLibrary()
        for sequence in [fixture.sequences[0], fixture.sequences[3], fixture.sequences[6], fixture.sequences[9]] {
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
    /// (captured where the foot was), or the stand's own foot point at full weight (no clip owns the leg, or a clip's foot
    /// lock holds it; FORMAT.md, "Standing feet" and "v2 foot locks").
    static func pin(_ p: FigureActionPlayer, _ i: Int) -> String? {
        switch p.loco.mode {
        case .walk:
            return nil
        case .toStand, .toWalk:
            if case .planted = p.loco.pins[i] { return p.loco.mode == .toStand ? "planted in a stop" : "planted in a start" }
            return nil
        case .stand:
            let effector: FigureClip.Effector = i == 0 ? .foot0 : .foot1
            var target = 0.0, moving = 0.0, thigh = 0.0, shin = 0.0
            var locks: [(value: Double, weight: Double)] = []
            for instance in p.tracks.joined() {
                let clip = instance.clip.clip, w = instance.weight
                // The instance's targets and locks with the feet by side (version 3 names them by stance in the file).
                for (e, t) in instance.targets where e == effector {
                    let tw = min(1, max(0, FigureClip.value(of: t.weight, at: instance.t))) * w
                    // A target holds the foot where it was captured when no channel is keyed, or (version 3, relative) when
                    // every keyed offset is 0 now; otherwise it moves the foot, as it does in root space (which moves with the root).
                    let keyed = [t.x, t.y, t.roll].compactMap { $0 }
                    let held = t.space != .root
                        && (keyed.isEmpty || (t.relative == true && keyed.allSatisfy { FigureClip.value(of: $0, at: instance.t) == 0 }))
                    if held { target = max(target, tw) } else { moving = max(moving, tw) }
                }
                if clip.mode == .override {
                    thigh = 1 - (1 - thigh) * (1 - w * (clip.mask[.thigh(i)] ?? 0))
                    shin = 1 - (1 - shin) * (1 - w * (clip.mask[.shin(i)] ?? 0))
                }
                for (side, keys) in instance.pins where side == i { locks.append((min(1, max(0, FigureClip.value(of: keys, at: instance.t))), w)) }
            }
            var stand = 1 - max(thigh, shin)
            for lock in locks { stand = RigMath.lerp(stand, lock.value, lock.weight) }
            if moving > 0 { return nil }
            if target >= 1 { return "a clip's foot target" }
            return target == 0 && stand >= 1 ? "the stand" : nil
        }
    }

    @Test("planted feet hold exactly: a stop's or start's planted foot, a clip's foot target, the stand's feet; no jump at hand-overs")
    func footPins() throws {
        let fixture = try ClipFixture.load()
        var worst: [String: Double] = [:], pinnedSteps: [String: Int] = [:], handOvers = 0
        let flat: Set<String> = ["planted in a stop", "planted in a start", "the stand"]
        for sequence in fixture.sequences {
            var replay = ClipReplay(sequence, clips: try fixture.library(sequence))
            var anchor: [(contact: FootContact, pin: String)?] = [nil, nil]
            let th = sequence.slopeDegrees
            var standX = replay.player.loco.stand.hipX
            for step in 1...sequence.steps {
                replay.step(to: step)
                // A clip that moved the root hands its end to the stand (FORMAT.md, "Ending"): the stand's feet move with it.
                if replay.player.loco.stand.hipX != standX {
                    standX = replay.player.loco.stand.hipX
                    anchor = [nil, nil]
                }
                for i in 0...1 {
                    guard let pin = Self.pin(replay.player, i) else {
                        anchor[i] = nil
                        continue
                    }
                    let c = ClipKinematics.reference.contact(replay.player.current.joints.legs[i], support: th, ground: replay.player.tangent)
                    pinnedSteps[pin, default: 0] += 1
                    if let a = anchor[i] {
                        let slip = hypot(c.x - a.contact.x, c.y - a.contact.y) * RigSkeleton.unit
                        if a.pin == pin {
                            worst[pin] = max(worst[pin] ?? 0, slip)
                            #expect(slip < 1e-6, "\(sequence.name): foot \(i) slips \(slip) px at step \(step), \(pin)")
                        } else if flat.contains(a.pin) && flat.contains(pin) {
                            // The stop's planted foot becomes the stand's, the stand's becomes the start's: no jump (rig v2).
                            handOvers += 1
                            worst["hand-over"] = max(worst["hand-over"] ?? 0, slip)
                            #expect(slip < 1e-6, "\(sequence.name): foot \(i) jumps \(slip) px at step \(step), \(a.pin) → \(pin)")
                        }
                    }
                    anchor[i] = (c, pin)
                }
            }
        }
        print("FOOTPINS \(worst.sorted { $0.key < $1.key }), \(handOvers) hand-overs")
        for pin in ["planted in a stop", "planted in a start", "a clip's foot target", "the stand"] {
            #expect((pinnedSteps[pin] ?? 0) > 100, "\(pin): \(pinnedSteps[pin] ?? 0) steps")
        }
        #expect(handOvers >= 8)
    }

    @Test("every clip plays to its end from a walk, with its chain, on 0° and 5° (the lab's test)", arguments: [0.0, 5])
    func everyClip(_ slope: Double) throws {
        let clips = try FigureClipLibrary.loadBundled()
        for name in clips.names {
            var player = FigureActionPlayer(parameters: Self.walk(slope), clips: clips, seed: 1)
            player.placeWalking(at: -4)
            // A clip seated on the ground (9 November 2026: its feet are where the ground seat put them, not under a stand) plays
            // as the app plays it: after its sit chain's sit down, over the seat it settles in.
            let clip = try #require(clips[name])
            let ground: Bool = clip.entryPosture == .seated && clip.stageSeat == nil
            let lead = FigureActionStage.seatChain(of: clip)
            var leadIn = ground && name != lead.sitIdle
            let queued = player.play(clip: ground ? lead.sitDown : name)
            #expect(queued)
            var t = 0.0, releaseAt: Double?
            var started: [String] = []
            var worstMiss = 0.0
            while t < 20 {
                t += 1.0 / 30
                for e in player.advance(to: t) where e.name == "clipStart" {
                    started.append(e.source)
                    if leadIn && e.source == lead.sitIdle {
                        _ = player.play(clip: name)
                        leadIn = false
                    } else if clips[e.source]?.loop != nil {
                        releaseAt = t + 1
                    }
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
            if ground { chain = [lead.sitDown] + (name == lead.sitIdle ? [] : [lead.sitIdle]) + chain }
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

    @Test("the pose: every part once, attachments, the clip's draw order, the hair rigid with the head, figure space under the root")
    func pose() throws {
        let fixture = try ClipFixture.load()
        var replay = ClipReplay(fixture.sequences[2], clips: try FigureClipLibrary.loadBundled())   // scratch_head standing
        var sawScratch = false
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
            // (the scratch's hand shape: the far hand's since 31 October 2026)
            if pose.parts.contains(where: { ($0.part == .handNear || $0.part == .handFar) && $0.attachment != nil }) { sawScratch = true }
            // (the hair moves rigidly with the head since 9 November 2026: never turned, one strip; a clip that asks for its
            // follow-through bends it, as the lab's goldens check)
            #expect(player.hairRotation == 0 && player.tuftRotation.back == 0 && player.tuftRotation.front == 0)
            #expect(pose.parts.first { $0.part == .hair }!.strips.count == 1)
            // Figure space: origin on the ground under the root; standing, the feet stay near it.
            let joints = player.joints()
            #expect(abs(player.distance - player.current.channels[ChannelPose.rootX] * RigSkeleton.unit) < 1e-9)
            let feetNearRoot = joints.legs.allSatisfy { abs($0.ankle.x) < 120 && $0.ankle.y < 0 && $0.ankle.y > -60 }
            #expect(feetNearRoot)
        }
        #expect(sawScratch)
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

@Suite("FigureActionPlayer rig v2 commands")
struct ActionPlayerCommandTests {
    @Test("reset returns to the state the player was made in: the same calls then give the same frames")
    func reset() throws {
        let fixture = try ClipFixture.load()
        let clips = try fixture.labLibrary()
        var player = FigureActionPlayer(parameters: ActionPlayerTests.walk(5), clips: clips, seed: 4)
        player.seat = FigureClip.Seat(x: 0.3, height: 0.8, depth: 1)
        func run(_ p: inout FigureActionPlayer, from start: Int) -> [(LabJoints, [String: String])] {
            p.play(clip: "t_lunge")
            p.play(clip: "t_look")
            var frames: [(LabJoints, [String: String])] = []
            for k in 1...240 {
                p.advance(to: Double(start + 4 * k) / FigureActionPlayer.stepRate)
                if k % 20 == 0 { frames.append((p.current.joints, p.slotAttachments)) }
            }
            return frames
        }
        let first = run(&player, from: 0)
        player.reset()
        #expect(!player.isBusy && player.locomotion == .standing && player.seat == FigureClip.Seat(x: 0.3, height: 0.8, depth: 1))
        let second = run(&player, from: 960)
        // The same clips and calls from the restarted clock: the same steps, bit for bit.
        #expect(first.count == second.count)
        for (a, b) in zip(first, second) { #expect(a.0 == b.0 && a.1 == b.1) }
    }

    @Test("cut fades a track's clips now, drops its chain, reports clipEnd with data.cut")
    func cut() throws {
        let clips = try ClipFixture.load().labLibrary()
        var player = FigureActionPlayer(parameters: ActionPlayerTests.walk(0), clips: clips, seed: 2)
        player.play(clip: "sit_down")
        player.advance(to: 1)
        #expect(player.playing.map(\.clip) == ["sit_down"])
        player.cut(track: .body, fade: 0.2)
        let events = player.advance(to: 1 + 1.0 / 240)
        #expect(events.contains { $0.name == "clipEnd" && $0.source == "sit_down" && $0.data == .object(["cut": .bool(true)]) })
        player.advance(to: 2)
        #expect(!player.isBusy, "sit_idle must not follow a cut sit_down: \(player.playing)")
        // play(cut:) ends the other tracks' clips as the new one fades in.
        player.play(clip: "t_look")
        player.advance(to: 2.5)
        player.play(clip: "t_lunge", cut: [.gesture])
        let later = player.advance(to: 3)
        #expect(later.contains { $0.name == "clipEnd" && $0.source == "t_look" && $0.data == .object(["cut": .bool(true)]) })
        player.advance(to: 3.6)
        #expect(player.playing.allSatisfy { $0.track == .body })
    }

    @Test("version 3: a step hands over to the stand with the new front foot; an additive clip hands nothing over (no foot jump)")
    func handOver() throws {
        let clips = try ClipFixture.load().labLibrary()
        for slope in [0.0, 5] {
            for front in 0...1 {
                // The back foot steps forward: it becomes the stand's front foot, the stand 0.5 ahead, the feet where it holds them.
                var player = FigureActionPlayer(parameters: ActionPlayerTests.walk(slope), clips: clips, seed: 2)
                player.placeStanding(at: 0, front: front)
                player.play(clip: "step_forward")
                for k in 1...180 { player.advance(to: Double(k) / 60) }   // in frames: a gap over maxCatchUp is skipped
                #expect(!player.isBusy && player.loco.standFront == 1 - front, "\(slope)° front \(front)")
                #expect(abs(player.loco.stand.hipX - 0.5) < 1e-9)
                let stand = player.standContacts()
                for i in 0...1 {
                    let c = ClipKinematics.reference.contact(player.current.joints.legs[i], support: slope, ground: player.tangent)
                    #expect(abs(c.x - stand[i].x) < 1e-9, "\(slope)° front \(front): foot \(i) is \(c.x - stand[i].x) from the stand's")
                }
                // The kick resolves footBack to the foot behind, and the foot comes back where it stood.
                player.play(clip: "kick_stone")
                player.advance(to: 3.05)
                #expect(player.tracks[0].last?.front == 1 - front)
                for k in 184...360 { player.advance(to: Double(k) / 60) }
                #expect(!player.isBusy && player.loco.standFront == 1 - front)
            }
            // t_nod (additive, layer.reference start) keys root.x 0.5 to 0.55: the stand and its feet stay; the offset fades out.
            var player = FigureActionPlayer(parameters: ActionPlayerTests.walk(slope), clips: clips, seed: 2)
            player.advance(to: 0.5)
            let standX = player.loco.stand.hipX
            player.play(clip: "t_nod")
            var previous = player.current.joints.legs.map { ClipKinematics.reference.contact($0, support: slope, ground: player.tangent) }, worst = 0.0
            for step in 1...480 {
                player.advance(to: 0.5 + Double(step) / 240)
                let feet = player.current.joints.legs.map { ClipKinematics.reference.contact($0, support: slope, ground: player.tangent) }
                for i in 0...1 { worst = max(worst, hypot(feet[i].x - previous[i].x, feet[i].y - previous[i].y) * RigSkeleton.unit) }
                previous = feet
            }
            #expect(!player.isBusy && player.loco.stand.hipX == standX)
            #expect(worst < 0.01, "\(slope)°: a standing foot moves \(worst) px in a step")
        }
    }

    @Test("the player's spring settings change the follow-through; the hair stays rigid with the head; the defaults")
    func springs() throws {
        let clips = try FigureClipLibrary.loadBundled()
        // The near forearm against the upper arm (degrees) and the hair's turn, while the figure sits down
        func run(_ options: FigureActionPlayer.Options) -> (forearm: [Double], hair: [Double]) {
            var player = FigureActionPlayer(parameters: ActionPlayerTests.walk(0), clips: clips, seed: 1, options: options)
            player.play(clip: "sit_down")
            var forearm: [Double] = [], hair: [Double] = []
            for k in 1...120 {
                player.advance(to: Double(k) / 30)
                let arm = player.current.joints.arms[0]
                forearm.append(ClipKinematics.angleDown(arm.elbow, arm.wrist) - ClipKinematics.angleDown(arm.shoulder, arm.elbow))
                hair.append(player.hairRotation)
            }
            return (forearm, hair)
        }
        let plain = run(.init()), same = run(.init(springs: [.farm0: [.stiffness: 2.5, .damping: 0.55]]))
        let loose = run(.init(springs: [.farm0: [.damping: 0.1, .gain: -0.2]]))
        #expect(plain.forearm == same.forearm)
        #expect(zip(loose.forearm, plain.forearm).map { abs($0 - $1) }.max()! > 1)
        // (9 November 2026: mix 0, the hair's settings change nothing until a clip asks for its follow-through)
        let hairSettings = run(.init(springs: [.hair: [.damping: 0.1, .gain: 0.4]]))
        #expect(plain.hair.allSatisfy { $0 == 0 } && hairSettings.hair.allSatisfy { $0 == 0 })
        let d = SpringTable.defaults
        #expect(d[.hair].mix == 0 && d[.tuft0].mix == 0 && d[.tuft1].mix == 0 && d[.tuft1].windLag == 0.7)
        #expect(d[.scarf].halfLife == 0.24 && d[.scarf].lag == 0.3 && d[.scarf].drag == 0.02 && d[.scarf].gravity == 1
            && d[.scarf].tie == 0.35 && d[.scarf].windFrequency == 0.13 && d[.scarf].mix == 1)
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
        // Robust against a busy machine (a shared CI runner, another test's background work): the fastest of five runs of the
        // same 240 steps from the same state, and the median pose of 60. A preemption only ever makes a run slower.
        var fastest: Duration?
        for _ in 0..<5 {
            var run = player
            let start = clock.now
            run.advance(to: 1.5)   // 240 steps
            let took = clock.now - start
            fastest = min(fastest ?? took, took)
        }
        player.advance(to: 1.5)
        let perStep = try #require(fastest) / 240
        var poseTimes: [Duration] = []
        for i in 1...60 {
            player.advance(to: 1.5 + Double(i) / 60)
            let t = clock.now
            _ = player.pose()
            poseTimes.append(clock.now - t)
        }
        let perPose = poseTimes.sorted()[poseTimes.count / 2]
        print("PLAYERPERF step \(perStep), pose \(perPose) (fastest run, median pose)")
        #if DEBUG
        #expect(perStep < .microseconds(500), "\(perStep) a step")
        #expect(perPose < .milliseconds(8), "\(perPose) a pose")
        #else
        #expect(perStep < .microseconds(100), "\(perStep) a step")
        #expect(perPose < .milliseconds(1), "\(perPose) a pose")
        #endif
    }
}
