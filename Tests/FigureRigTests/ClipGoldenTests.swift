import Foundation
import Testing
@testable import FigureRig

/// The Swift action player against the JS one it ports (`createActionPlayer` in `lab/rig.js` on `claude/animation`, rig v2),
/// step for step: joints within 0.01 px, and the same events, attachments (in both art sets' names), draw order, look-at and
/// locomotion at the same steps.
@Suite("FigureActionPlayer matches the parts lab")
struct ClipGoldenTests {
    /// Joints may differ from the lab's by this much (PSD px): the libraries' last bits, and the fixture's rounding (0.001 px).
    static let pointTolerance = 0.01
    /// Angles (degrees) and the lab's other scalars.
    static let angleTolerance = 1e-3

    static func world(_ p: Vec2) -> [Double] { [p.x * RigSkeleton.unit, -p.y * RigSkeleton.unit] }
    static func distance(_ p: Vec2, _ q: [Double]) -> Double {
        let w = world(p)
        return hypot(w[0] - q[0], w[1] - q[1])
    }

    static let sequenceCount = 19

    @Test("joints, events, attachments, look-at and locomotion follow the lab, step for step", arguments: 0..<sequenceCount)
    func sequence(_ index: Int) throws {
        let fixture = try ClipFixture.load()
        let sequence = fixture.sequences[index]
        var replay = ClipReplay(sequence, clips: try fixture.library(sequence))
        var events: [ClipFixture.EventRecord] = []
        var attachments: [ClipFixture.Attachments] = []
        var slotAttachments: [ClipFixture.SlotAttachments] = []
        var locomotion: [ClipFixture.Locomotion] = []
        var samples = sequence.samples[...]
        var worstPoint = 0.0, worstAngle = 0.0, worstOther = 0.0
        for step in 1...sequence.steps {
            let fired = replay.step(to: step)
            let player = replay.player
            events += fired.map { ClipFixture.EventRecord(step: step, name: $0.name, source: $0.source, data: $0.data) }
            let now = ClipFixture.Attachments(step: step, swaps: player.attachments, order: ClipFixture.value(player.drawOrder))
            if attachments.last.map({ $0.swaps != now.swaps || $0.order != now.order }) ?? true { attachments.append(now) }
            let slots = ClipFixture.SlotAttachments(step: step, swaps: player.slotAttachments)
            if slotAttachments.last.map({ $0.swaps != slots.swaps }) ?? true { slotAttachments.append(slots) }
            let loco = ClipFixture.labName(player.locomotion)
            if locomotion.last?.loco != loco { locomotion.append(ClipFixture.Locomotion(step: step, loco: loco)) }
            guard let sample = samples.first, sample.step == step else { continue }
            samples = samples.dropFirst()
            let frame = player.current, j = frame.joints
            var points = [
                Self.distance(j.hip, sample.hip), Self.distance(j.spineMid, sample.spineMid), Self.distance(j.neck, sample.neck),
                Self.distance(j.headBase, sample.headBase), Self.distance(j.head, sample.head),
                abs(frame.channels[ChannelPose.rootX] * RigSkeleton.unit - sample.root),
            ]
            var angles = [abs(j.headAngle - sample.headAngleDeg), abs(frame.hairRotation - sample.hairRotDeg),
                          abs(frame.tuftRotation.near - sample.tuftRotDeg[0]), abs(frame.tuftRotation.far - sample.tuftRotDeg[1])]
            var others = [abs(frame.walkShare - sample.walkShare)]
            for side in 0...1 {
                let leg = j.legs[side], labLeg = sample.legs[side], arm = j.arms[side], labArm = sample.arms[side]
                points += [Self.distance(leg.knee, labLeg.knee), Self.distance(leg.ankle, labLeg.ankle),
                           abs(leg.miss * RigSkeleton.unit - labLeg.missPx),
                           Self.distance(arm.shoulder, labArm.shoulder), Self.distance(arm.elbow, labArm.elbow),
                           Self.distance(arm.wrist, labArm.wrist), Self.distance(arm.hand, labArm.hand)]
                angles += [abs(leg.pitch - labLeg.pitchDeg), abs(leg.toe - labLeg.toeDeg)]
                others.append(abs(arm.bow - labArm.bowUnits))
            }
            points += zip(j.tail, sample.tail).map { Self.distance($0, $1) }
            #expect((frame.look == nil) == (sample.look == nil), "\(sequence.name): look-at at step \(step)")
            if let look = frame.look, let lab = sample.look {
                points.append(Self.distance(look.target, lab.target))
                angles += [abs(look.error - lab.errorDeg)]
                others.append(abs(look.weight - lab.weight))
                #expect(look.eyes == lab.eye, "\(sequence.name): the look's eyes at step \(step)")
            }
            worstPoint = max(worstPoint, points.max()!)
            worstAngle = max(worstAngle, angles.max()!)
            worstOther = max(worstOther, others.max()!)
        }
        let name = sequence.name
        #expect(samples.isEmpty, "\(name): \(samples.count) samples not reached")
        #expect(worstPoint < Self.pointTolerance, "\(name): largest joint difference \(worstPoint) px")
        #expect(worstAngle < Self.angleTolerance, "\(name): largest angle difference \(worstAngle)°")
        #expect(worstOther < 1e-4, "\(name): largest difference in the walk's share, the arms' bow or the look's weight \(worstOther)")
        #expect(events == sequence.events, "\(name): events differ")
        if events != sequence.events {
            for (a, b) in zip(events, sequence.events) where a != b {
                Issue.record("\(name): first differing event \(a), lab \(b)")
                break
            }
        }
        #expect(attachments == sequence.attachments, "\(name): attachments differ")
        if attachments != sequence.attachments {
            for (a, b) in zip(attachments, sequence.attachments) where a != b {
                Issue.record("\(name): first differing attachments \(a), lab \(b)")
                break
            }
        }
        #expect(slotAttachments == sequence.slotAttachments, "\(name): slot attachments differ")
        if slotAttachments != sequence.slotAttachments {
            for (a, b) in zip(slotAttachments, sequence.slotAttachments) where a != b {
                Issue.record("\(name): first differing slot attachments \(a), lab \(b)")
                break
            }
        }
        #expect(locomotion == sequence.locomotion, "\(name): locomotion differs: \(locomotion) vs \(sequence.locomotion)")
        print("CLIPGOLDEN \(name): joints \(worstPoint) px, angles \(worstAngle)°, other \(worstOther)")
    }

    @Test("the fixture covers the lab's clips, the frozen version 1 clips, every version 2 and 3 key, both slopes and both stand feet")
    func coverage() throws {
        let fixture = try ClipFixture.load()
        #expect(fixture.sequences.count == Self.sequenceCount)
        let started = Set(fixture.sequences.flatMap { $0.events.filter { $0.name == "clipStart" }.map(\.source) })
        #expect(started.isSuperset(of: ["sit_down", "sit_idle", "stand_up", "scratch_head", "stretch"]))
        #expect(started.isSuperset(of: ["t_look", "t_reach", "t_sway", "t_nod", "t_lunge", "t_rest_a", "t_rest_b"]))
        // Version 3: the library's clips that move a foot from where it stands, and the test clips.
        #expect(started.isSuperset(of: ["kick_stone", "step_back", "step_forward", "shift_weight", "sit_stretch_legs", "t_step", "t_tap", "t_lift"]))
        #expect(fixture.sequences.contains { $0.clips == "v1" })
        // Version 4: the cyclic loops, an inner one and one to the clip's end released just before its wrap.
        #expect(started.isSuperset(of: ["hands_on_knees", "idle_breathe", "t_overlap"]))
        // Version 5: the deformations, override and additive.
        #expect(started.isSuperset(of: ["t_deform", "t_deform_add"]))
        let names = Set(fixture.sequences.flatMap { $0.events.map(\.name) })
        #expect(names.isSuperset(of: ["stopped", "walking", "loopStart", "clipEnd", "contact", "canInterrupt", "footPlant", "xGaze"]))
        #expect(fixture.sequences.contains { $0.events.contains { $0.data == .object(["cut": .bool(true)]) } })
        #expect(Set(fixture.sequences.map(\.slopeDegrees)) == [0, 5])
        let loopStarts = fixture.sequences[0].events.filter { $0.name == "loopStart" && $0.source == "sit_idle" }
        #expect(loopStarts.count == 2)
        // The test clips use every version 2 and 3 key between them, and each needs the version it says (2 or 3).
        var uses = Set<String>(), usesThree = Set<String>()
        for text in fixture.testClips.values {
            let clip = try FigureClip(json: Data(text.utf8))
            #expect(clip.minimumVersion >= 2 && Double(clip.minimumVersion) == clip.version, "\(clip.name)")
            if clip.name.hasPrefix("t_deform") { #expect(clip.versionFiveUses == ["deform"]) }
            if clip.name == "t_overlap" { #expect(clip.overlap == 1.5 && clip.versionFourUses == ["overlap"]) }
            uses.formUnion(clip.versionTwoUses.map { $0.hasPrefix("swaps.") ? "swaps" : $0.hasPrefix("ik.") ? "ik" : $0 })
            usesThree.formUnion(clip.versionThreeUses.map { $0.hasSuffix(".relative") ? "relative" : $0 })
        }
        let lab = try FigureClipLibrary.loadBundled()
        for clip in lab.clips.values {
            uses.formUnion(clip.versionTwoUses.map { $0.hasPrefix("swaps.") ? "swaps" : $0.hasPrefix("ik.") ? "ik" : $0 })
            usesThree.formUnion(clip.versionThreeUses.map { $0.hasSuffix(".relative") ? "relative" : $0 })
        }
        #expect(uses.isSuperset(of: ["tin/tout", "ik", "layer.reference", "swaps", "order", "pins", "springs", "exit.next", "entry.posture", "exit.posture"]),
                "\(uses.sorted())")
        #expect(usesThree == ["ik.footFront", "ik.footBack", "relative", "pins.footFront", "pins.footBack"], "\(usesThree.sorted())")
        // The version 3 sequences stand on either foot in front to begin with.
        let v3Fronts = fixture.sequences.filter { $0.name.hasPrefix("v3") && $0.script[0].op == "startStanding" }.map { $0.script[0].front ?? 0 }
        #expect(Set(v3Fronts) == [0, 1])
        // Weighted exits drew both of t_lunge's next clips; the look-at asked for the eyes up.
        let rests = Set(fixture.sequences.flatMap { $0.events.filter { $0.name == "clipStart" && $0.source.hasPrefix("t_rest") }.map(\.source) })
        #expect(rests == ["t_rest_a", "t_rest_b"])
        #expect(fixture.sequences.contains { $0.slotAttachments.contains { $0.swaps["eye"] == "up" } })
    }

    /// `FigureActionPlayer.still(of:at:)` against the lab's `evalStatic` (the editor's pose): every bundled clip and every test
    /// clip at three of its times, the version 3 clips also on 5° with the far foot in front, the seated clips also on a seat
    /// given from outside. This replaces `main`'s 42 stills of the five clips from the lab before rig v2
    /// (`lab-clip-frames.json`, retired on 31 October 2026 with `main`'s first player).
    @Test("stills: the joints, attachments, draw order and look-at of the lab's evalStatic, for every clip")
    func stills() throws {
        let fixture = try ClipFixture.load()
        let library = try fixture.labLibrary()
        #expect(Set(fixture.stills.map(\.clip)) == Set(library.names), "every clip has stills")
        #expect(fixture.stills.contains { $0.front == 1 } && fixture.stills.contains { $0.seat != nil })
        var worstPoint = 0.0, worstAngle = 0.0
        for lab in fixture.stills {
            let clip = try #require(library[lab.clip])
            let parameters = WalkParameters(labBody: 0, labSpirit: 1, gait: .c, slopeDegrees: lab.slopeDegrees)
            let (frame, _) = FigureActionPlayer.stillFrame(of: clip, at: lab.t, parameters: parameters, seat: lab.seat, front: lab.front,
                                                           stripTolerance: FigureRig.defaultStripTolerance, body: .reference)
            let still = FigureActionPlayer.still(of: clip, at: lab.t, parameters: parameters, seat: lab.seat, front: lab.front)
            let j = frame.joints, name = "\(lab.clip) at \(lab.t) s, \(lab.slopeDegrees)°, front \(lab.front)"
            var points = [Self.distance(j.hip, lab.hip), Self.distance(j.spineMid, lab.spineMid), Self.distance(j.neck, lab.neck),
                          Self.distance(j.headBase, lab.headBase), Self.distance(j.head, lab.head),
                          abs(frame.channels[ChannelPose.rootX] * RigSkeleton.unit - lab.root)]
            var angles = [abs(j.headAngle - lab.headAngleDeg)]
            for side in 0...1 {
                let leg = j.legs[side], labLeg = lab.legs[side], arm = j.arms[side], labArm = lab.arms[side]
                points += [Self.distance(leg.knee, labLeg.knee), Self.distance(leg.ankle, labLeg.ankle),
                           Self.distance(arm.shoulder, labArm.shoulder), Self.distance(arm.elbow, labArm.elbow),
                           Self.distance(arm.wrist, labArm.wrist), Self.distance(arm.hand, labArm.hand)]
                angles += [abs(leg.pitch - labLeg.pitchDeg), abs(leg.toe - labLeg.toeDeg)]
            }
            points += zip(j.tail, lab.tail).map { Self.distance($0, $1) }
            #expect((frame.look == nil) == (lab.look == nil), "\(name): look-at")
            if let look = frame.look, let labLook = lab.look {
                points.append(Self.distance(look.target, labLook.target))
                angles.append(abs(look.error - labLook.errorDeg))
                #expect(abs(look.weight - labLook.weight) < 1e-4 && look.eyes == labLook.eye, "\(name): the look's weight and eyes")
            }
            let worst = points.max()!
            #expect(worst < Self.pointTolerance, "\(name): a joint \(worst) px from the lab's")
            worstPoint = max(worstPoint, worst)
            worstAngle = max(worstAngle, angles.max()!)
            #expect(still.attachments == lab.swaps, "\(name): attachments \(still.attachments), lab \(lab.swaps)")
            #expect(still.slotAttachments == lab.slotSwaps, "\(name): slot attachments \(still.slotAttachments), lab \(lab.slotSwaps)")
            #expect(ClipFixture.value(still.drawOrder) == lab.order, "\(name): draw order")
            #expect(still.pose.parts.count == 20 && still.joints == FigureJoints(j), "\(name): the pose and the joints")
        }
        #expect(worstAngle < Self.angleTolerance, "largest angle difference \(worstAngle)°")
        print("CLIPSTILLS \(fixture.stills.count) stills: joints \(worstPoint) px, angles \(worstAngle)°")
    }
}
