import Foundation
import Testing
@testable import FigureRig

/// Another body against the parts lab (`createRig` on an art with `character`; docs/handoffs/characters.md): the TEST-ONLY bodies
/// `test_elder` and `test_child`, the older man `old` (who holds a cane) and the grown-up `middle` (whose long coat's skirt follows
/// both legs) read from the tables gen_art.py writes for them, measured, walking and standing as the lab's rig does on them, and
/// their own slots skinned as the lab skins them.
@Suite("Bodies match the parts lab")
struct CharacterGoldenTests {
    static let pointTolerance = 0.01
    static let meshTolerance = 0.02

    static func distance(_ a: FigureJoints.Point, _ b: [Double]) -> Double { hypot(a.x - b[0], a.y - b[1]) }

    @Test("a body's file reads: its id, age, family, walk, style, and its art's slots", arguments: CharacterFixture.bodies)
    func reads(_ id: String) throws {
        let body = try CharacterFixture.body(id)
        #expect(body.id == id && body.isTestOnly == id.hasPrefix("test_") && !body.isReference && body.family == FigureBodyCatalog.referenceFamily)
        let age = ["test_child": "child", "middle": "middle"][id] ?? "old"
        #expect(body.age == age)
        #expect(body.walkName == ["child": "child", "middle": "middle"][age, default: "older"] && body.gait == WalkGait.preset(named: body.walkName))
        #expect(body.tempo == ["child": 0.95, "middle": 1.05][age, default: 1.15] && body.spirit == 1)
        // Only the grown-up wears a long coat: its part below the hips is the skirt slot.
        #expect(body.slots!.bendingHair.contains { $0.slot == .skirt } == (id == "middle"))
        // Only the older man holds a prop: the cane, in his near hand, drawn in its own slot.
        #expect((body.skeleton.hold != nil) == (id == "old"))
        #expect(body.slots!.bendingHair.contains { $0.slot == .cane } == (id == "old"))
        let slots = Set(try #require(body.slots).bendingHair.map(\.slot))
        #expect(slots.isSuperset(of: [.pelvis, .chest, .eye, .mouth, .shoulderNear, .hair, .scarfCollar]), "\(slots)")
        // The older man's scarf tail is hidden in his file (his picture has none): no tail slot.
        #expect(slots.contains(.scarfTail) == (id != "old"), "\(slots)")
        // Its eye has the five attachments, its own painted ones and the stand-ins.
        let eye = try #require(body.slots?.bendingHair.first { $0.slot == .eye })
        #expect(Set(eye.images.keys) == ["open", "half", "closed", "up", "smile"])
        #expect(eye.images["open"]?.standIn == false && eye.images["smile"]?.standIn == true)
        // The reference is the first PSD, as before.
        #expect(FigureBody.reference.isReference && FigureBody.reference.slots == nil && FigureBody.reference.legScale == 1)
    }

    @Test("the rig measures a body as the lab does: legs, foot, spine, hand, head, stand, drawn lean, arms", arguments: CharacterFixture.bodies)
    func measures(_ id: String) throws {
        let c = try CharacterFixture.load(id).consts, K = try CharacterFixture.body(id).skeleton, U = RigSkeleton.unit
        let pairs: [(String, Double, Double)] = [
            ("THIGH", K.thigh, c.THIGH), ("SHIN", K.shin, c.SHIN), ("LEG", K.leg, c.LEG), ("KB", K.kb, c.KB), ("HEEL", K.heel, c.HEEL),
            ("ANK", K.ankleHeight, c.ANK), ("BALL", K.ball, c.BALL), ("PELVIS", K.pelvis, c.PELVIS), ("CHEST", K.chest, c.CHEST),
            ("NECK", K.neck, c.NECK), ("HAND", K.hand, c.HAND), ("HEAD_SIZE", K.headSize, c.HEAD_SIZE), ("STAND_HIP", K.standHip, c.STAND_HIP),
            ("STAND_FEET front", K.standFeet.front, c.STAND_FEET[0]), ("STAND_FEET back", K.standFeet.back, c.STAND_FEET[1]),
            ("REST_LEAN pelvis", K.restLean!.pelvis, c.REST_LEAN[0]), ("REST_LEAN chest", K.restLean!.chest, c.REST_LEAN[1]),
            ("REST_LEAN neck", K.restLean!.neck, c.REST_LEAN[2]), ("REST_CHEST", K.restChestAngle, c.REST_CHEST),
            ("REST_UARM0", K.restUpperArmNear, c.REST_UARM0),
            ("REST_EYE x", K.restEye.x * U, c.REST_EYE[0]), ("REST_EYE y", -K.restEye.y * U, c.REST_EYE[1]),
            ("tuftBack x", K.tuftRoots.near.x * U, c.TUFT_ROOT[0][0]), ("tuftFront y", -K.tuftRoots.far.y * U, c.TUFT_ROOT[1][1]),
            ("WAIST x", K.restMid.x * U, c.WAIST[0]), ("WAIST y", -K.restMid.y * U, c.WAIST[1]),
            ("near UARM", K.arms.near.upperArm, c.arms[0].UARM), ("far FARM", K.arms.far.forearm, c.arms[1].FARM),
            ("near shoulder a", K.shoulderLocal.near.x, c.shoulderLocal[0].a), ("far shoulder b", K.shoulderLocal.far.y, c.shoulderLocal[1].b),
        ]
        for (name, swift, lab) in pairs { #expect(abs(swift - lab) < 1e-9, "\(id) \(name): \(swift), the lab \(lab)") }
        // The test bodies are smaller than the reference; the older man's legs are drawn longer, the grown-up's longer still.
        let legs: ClosedRange<Double> = ["old": 1...1.3, "middle": 1.3...1.45][id] ?? 0.5...1
        #expect(legs.contains(K.kb) && K.kb != 1, "\(id): legs \(K.kb) of the reference's")
    }

    @Test("a body walks its own walk and runs the run on its legs and stands its own stand, within 0.01 px of the lab", arguments: CharacterFixture.bodies)
    func walks(_ id: String) throws {
        let fixture = try CharacterFixture.load(id), body = try CharacterFixture.body(id)
        #expect(fixture.walks.map(\.posture) == ["walking", "walking", "standing", "running", "running"])
        for walk in fixture.walks {
            // (the run is every body's, `WalkGait.run`: its lengths go on the body's legs in the solver, as the walk's do)
            let p = WalkParameters(labBody: fixture.player.body, labSpirit: fixture.player.spirit,
                                   gait: walk.posture == "running" ? .run : body.gait, slopeDegrees: walk.slopeDegrees)
            var rig = FigureRig(parameters: p, body: body)
            var state = WalkState(slopeDegrees: walk.slopeDegrees), standing = LabJoints?.none, steps = 0
            var worst = 0.0, worstScalar = 0.0
            for sample in walk.samples {
                let lab: LabJoints
                if walk.posture != "standing" {
                    rig.advance(to: Double(sample.step) / fixture.stepHz)
                    lab = rig.skeleton()
                    worst = max(worst, abs(rig.distanceWalked - sample.distance))
                } else {
                    while steps < sample.step {
                        standing = WalkSolver.step(&state, parameters: p, dt: 1 / fixture.stepHz, posture: .standing(front: 0), breathing: true,
                                                   skeleton: body.skeleton)
                        steps += 1
                    }
                    lab = standing!
                }
                let j = FigureJoints(lab)
                var points = [Self.distance(j.hip, sample.hip), Self.distance(j.spineMid, sample.spineMid), Self.distance(j.neck, sample.neck),
                              Self.distance(j.headBase, sample.headBase), Self.distance(j.head, sample.head)]
                for side in 0...1 {
                    let leg = sample.legs[side], arm = sample.arms[side]
                    points += [Self.distance(j.legs[side].knee, leg.knee), Self.distance(j.legs[side].ankle, leg.ankle),
                               Self.distance(j.arms[side].shoulder, arm.shoulder), Self.distance(j.arms[side].elbow, arm.elbow),
                               Self.distance(j.arms[side].wrist, arm.wrist), Self.distance(j.arms[side].hand, arm.hand)]
                    worstScalar = max(worstScalar, abs(lab.legs[side].pitch - leg.pitchDeg), abs(lab.arms[side].bow - arm.bowUnits))
                }
                points += zip(j.scarf, sample.tail).map { Self.distance($0, $1) }
                worst = max(worst, points.max()!)
                worstScalar = max(worstScalar, abs(lab.headAngle - sample.headAngleDeg), abs(lab.phase - sample.phase))
            }
            let name = "\(id) \(walk.posture) \(walk.slopeDegrees)°"
            print("CHARACTERWALK \(name): \(worst) px, scalars \(worstScalar)")
            #expect(worst < Self.pointTolerance, "\(name): largest joint difference \(worst) px")
            #expect(worstScalar < 1e-3, "\(name): largest angle difference \(worstScalar)")
        }
    }

    @Test("a body's own slots are skinned as the lab skins them while it walks, within 0.02 px", arguments: CharacterFixture.bodies)
    func meshes(_ id: String) throws {
        let fixture = try CharacterFixture.load(id), body = try CharacterFixture.body(id), K = body.skeleton
        var checked = 0
        for walk in fixture.walks {
            guard let mesh = walk.mesh else { continue }
            let p = WalkParameters(labBody: 0, labSpirit: 1, gait: body.gait, slopeDegrees: walk.slopeDegrees)
            var rig = FigureRig(parameters: p, body: body)
            rig.advance(to: Double(mesh.step) / fixture.stepHz)
            let joints = rig.skeleton(), skin = FigureSkin(joints: joints, flex: p.flex, skeleton: K)
            var worst = 0.0
            for (name, lab) in mesh.parts {
                let slot = try #require(FigureSlot(rawValue: name), "\(name)")
                let box = try #require(body.art.image(lab.image)?.box, "\(lab.image)")
                let rule = SlotSkin.rule(slot, hairBends: false, art: body.art)
                let (nx, ny) = SlotPoseTests.grid(rule, box)
                #expect(lab.vertices == (nx + 1) * (ny + 1), "\(id) \(name): \(lab.vertices) vertices, \(nx) × \(ny) cells")
                guard lab.vertices == (nx + 1) * (ny + 1) else { continue }
                for row in 0...ny {
                    for column in 0...nx {
                        let k = row * (nx + 1) + column
                        let rest = StripLayout.rest(Vec2(x: box.width * Double(column) / Double(nx), y: box.height * Double(row) / Double(ny)), box: box)
                        let placed: Vec2
                        switch rule {
                        case .rigid(let bone): placed = skin.bone(bone).apply(rest)
                        case .part(let part):
                            placed = FigureSkin.bends(part) ? skin.deform(rest, FigureSkin.binding(part, at: rest, K))
                                : skin.bone(FigureSkin.rigidBone(part)).apply(rest)
                        case .waist: placed = skin.deform(rest, SlotSkin.waistBinding(at: rest, K))
                        case .hair: placed = skin.deform(rest, FigureSkin.hairBinding(at: rest, K))
                        case .skirt: placed = skin.deform(rest, SlotSkin.skirtBinding(at: rest, box: box, K))
                        }
                        let q = joints.toFigure.apply(placed)
                        worst = max(worst, hypot(q.x - lab.positions[2 * k], q.y - lab.positions[2 * k + 1]))
                    }
                }
                checked += 1
            }
            print("CHARACTERMESH \(id) \(walk.slopeDegrees)°: \(mesh.parts.count) slots, \(worst) px")
            #expect(worst < Self.meshTolerance, "\(id): largest mesh difference \(worst) px")
            // The rig draws every one of those slots, each its own image, in the lab's order.
            let pose = rig.pose()
            #expect(pose.parts.map { $0.image ?? "" } == FigureSlot.allCases.compactMap { s in mesh.parts[s.rawValue]?.image })
            #expect(pose.parts.allSatisfy { part in part.strips.allSatisfy { $0.transform.tx.isFinite } && !part.strips.isEmpty })
        }
        #expect(checked >= 40)
    }

    @Test("a skirt hangs from the knees seated and crouching, bends over and kicks as the lab skins it, within 0.02 px")
    func skirtStills() throws {
        let fixture = try CharacterFixture.load("middle"), body = try CharacterFixture.body("middle"), library = try fixture.library()
        let gait = try #require(WalkGait.preset(named: fixture.player.walk)), K = body.skeleton
        let stills = try #require(fixture.skirtStills)
        #expect(stills.count >= 6)
        let box = try #require(body.art.image("skirt")?.box)
        let (nx, ny) = SlotPoseTests.grid(.skirt, box)
        var worst = 0.0, hanging = 0
        for lab in stills {
            let clip = try #require(library[lab.clip])
            let parameters = WalkParameters(labBody: 0, labSpirit: 1, gait: gait, slopeDegrees: lab.slopeDegrees)
            let seat = lab.seat.map { FigureClip.Seat(x: $0["x"]!, height: $0["height"]!, depth: $0["depth"]!) }
            let (frame, _) = FigureActionPlayer.stillFrame(of: clip, at: lab.t, parameters: parameters, seat: seat, front: lab.front,
                                                           stripTolerance: FigureRig.defaultStripTolerance, body: body)
            let skin = FigureSkin(joints: frame.joints, flex: parameters.flex, hairRotation: frame.hairRotation,
                                  tuftRotation: frame.tuftRotation, skeleton: K)
            #expect(lab.mesh.vertices == (nx + 1) * (ny + 1), "\(lab.clip): \(lab.mesh.vertices) vertices, \(nx) × \(ny) cells")
            guard lab.mesh.vertices == (nx + 1) * (ny + 1) else { continue }
            for row in 0...ny {
                for column in 0...nx {
                    let k = row * (nx + 1) + column
                    let rest = StripLayout.rest(Vec2(x: box.width * Double(column) / Double(nx), y: box.height * Double(row) / Double(ny)), box: box)
                    let binding = SlotSkin.skirtBinding(at: rest, box: box, K)
                    if binding.count == 4 { hanging += 1 }
                    let world = ClipGoldenTests.world(skin.deform(rest, binding))
                    worst = max(worst, hypot(world[0] - lab.mesh.positions[2 * k], world[1] - lab.mesh.positions[2 * k + 1]))
                }
            }
        }
        print("CHARACTERSKIRT middle: \(stills.count) stills, \(worst) px")
        #expect(worst < Self.meshTolerance, "the skirt: largest mesh difference \(worst) px")
        // The hem's band at the knees blends four bones (the thighs in front and behind, and their hanging maps).
        #expect(hanging > 0)
    }

    /// How many sequences each body's fixture holds: ten of the reference's, and since 20 November 2026 (the outside review's F-5)
    /// the bodies' own four on 11° and 18° (`export_clip_poses.js`, `CHARACTER_EXTRA_SEQUENCES`): down onto the ground seat off the
    /// walk, the seated yawn, the book, and up; standing, the yawn, the brow wipe and the pause on the stick.
    static let sequenceCount = 14
    /// The cases: each body's sequences (the indices into its fixture's).
    static let sequenceCases: [(String, Int)] = CharacterFixture.bodies.flatMap { id in (0..<sequenceCount).map { (id, $0) } }

    @Test("the player plays the clips retargeted onto a body as the lab does, step for step", arguments: sequenceCases)
    func sequence(_ id: String, _ index: Int) throws {
        let fixture = try CharacterFixture.load(id), body = try CharacterFixture.body(id)
        #expect(fixture.sequences.count == Self.sequenceCount)
        let sequence = fixture.sequences[index]
        let gait = try #require(WalkGait.preset(named: fixture.player.walk))
        var player = FigureActionPlayer(
            parameters: WalkParameters(labBody: fixture.player.body, labSpirit: fixture.player.spirit, gait: gait, slopeDegrees: sequence.slopeDegrees),
            clips: try fixture.library(), seed: sequence.seed, options: sequence.options?.options ?? FigureActionPlayer.Options(), body: body)
        let start = sequence.script[0]
        if start.op == "startWalking" {
            player.placeWalking(at: start.x ?? 0, phase: start.phase ?? 0)
        } else {
            player.placeStanding(at: start.x ?? 0, front: start.front ?? 0)
        }
        var next = 1, samples = sequence.samples[...]
        var events: [ClipFixture.EventRecord] = [], slots: [CharacterFixture.SlotAttachments] = [], locomotion: [ClipFixture.Locomotion] = []
        var worstPoint = 0.0, worstAngle = 0.0
        for step in 1...sequence.steps {
            events += player.advance(to: Double(step) / FigureActionPlayer.stepRate).map {
                ClipFixture.EventRecord(step: step, name: $0.name, source: $0.source, data: $0.data)
            }
            while next < sequence.script.count && sequence.script[next].step == step {
                let c = sequence.script[next]
                switch c.op {
                case "play": player.play(clip: c.clip!, cut: (c.cut ?? []).map(ClipReplay.track))
                case "release": player.release(track: ClipReplay.track(c.track))
                case "stop": player.stopWalking()
                case "walk": player.startWalking()
                case "cut": player.cut(track: ClipReplay.track(c.track), fade: c.fade)
                case "blinkProfile": player.setBlinkProfile(FigureActionPlayer.BlinkProfile(rawValue: c.profile ?? "")!)
                default: Issue.record("unknown command \(c.op)")
                }
                next += 1
            }
            let now = CharacterFixture.SlotAttachments(step: step, swaps: player.slotAttachments, order: ClipFixture.value(player.drawOrder))
            if slots.last.map({ $0.swaps != now.swaps || $0.order != now.order }) ?? true { slots.append(now) }
            let loco = ClipFixture.labName(player.locomotion)
            if locomotion.last?.loco != loco { locomotion.append(ClipFixture.Locomotion(step: step, loco: loco)) }
            guard let sample = samples.first, sample.step == step else { continue }
            samples = samples.dropFirst()
            let frame = player.current, j = frame.joints
            var points = [ClipGoldenTests.distance(j.hip, sample.hip), ClipGoldenTests.distance(j.spineMid, sample.spineMid),
                          ClipGoldenTests.distance(j.neck, sample.neck), ClipGoldenTests.distance(j.headBase, sample.headBase),
                          ClipGoldenTests.distance(j.head, sample.head), abs(frame.channels[ChannelPose.rootX] * RigSkeleton.unit - sample.root)]
            var angles = [abs(j.headAngle - sample.headAngleDeg), abs(frame.hairRotation - sample.hairRotDeg)]
            for side in 0...1 {
                let leg = j.legs[side], labLeg = sample.legs[side], arm = j.arms[side], labArm = sample.arms[side]
                points += [ClipGoldenTests.distance(leg.knee, labLeg.knee), ClipGoldenTests.distance(leg.ankle, labLeg.ankle),
                           abs(leg.miss * RigSkeleton.unit - labLeg.missPx), ClipGoldenTests.distance(arm.shoulder, labArm.shoulder),
                           ClipGoldenTests.distance(arm.elbow, labArm.elbow), ClipGoldenTests.distance(arm.wrist, labArm.wrist),
                           ClipGoldenTests.distance(arm.hand, labArm.hand)]
                angles += [abs(leg.pitch - labLeg.pitchDeg), abs(leg.toe - labLeg.toeDeg)]
            }
            points += zip(j.tail, sample.tail).map { ClipGoldenTests.distance($0, $1) }
            // The stick set apart from the near hand (the older man on the ground seat): where both players put it.
            #expect((j.cane == nil) == (sample.cane == nil), "\(id) \(sequence.name): the stick's line at step \(step)")
            if let cane = j.cane, let lab = sample.cane {
                points += [ClipGoldenTests.distance(cane.tip, lab.tip), ClipGoldenTests.distance(cane.grip, lab.grip)]
            }
            #expect((frame.look == nil) == (sample.look == nil), "\(id) \(sequence.name): look-at at step \(step)")
            if let look = frame.look, let lab = sample.look {
                points.append(ClipGoldenTests.distance(look.target, lab.target))
                #expect(look.eyes == lab.eye, "\(id) \(sequence.name): the look's eyes at step \(step)")
            }
            worstPoint = max(worstPoint, points.max()!)
            worstAngle = max(worstAngle, angles.max()!)
        }
        let name = "\(id) \(sequence.name)"
        print("CHARACTERCLIP \(name): joints \(worstPoint) px, angles \(worstAngle)°")
        #expect(samples.isEmpty, "\(name): \(samples.count) samples not reached")
        #expect(worstPoint < ClipGoldenTests.pointTolerance, "\(name): largest joint difference \(worstPoint) px")
        #expect(worstAngle < ClipGoldenTests.angleTolerance, "\(name): largest angle difference \(worstAngle)°")
        #expect(events == sequence.events, "\(name): events differ")
        if events != sequence.events, let first = zip(events, sequence.events).first(where: { $0 != $1 }) {
            Issue.record("\(name): first differing event \(first.0), lab \(first.1)")
        }
        #expect(slots == sequence.slotAttachments, "\(name): slot attachments differ")
        #expect(locomotion == sequence.locomotion, "\(name): locomotion differs")
        // Drawn in the body's own slots: each part names an image the body's art has.
        let pose = player.pose()
        #expect(!pose.parts.isEmpty && pose.parts.allSatisfy { $0.image.map { body.art.image($0) != nil } ?? false }, "\(name): the body's images")
    }

    @Test("every clip's stills on a body: the lab's evalStatic with the clip retargeted", arguments: CharacterFixture.bodies)
    func stills(_ id: String) throws {
        let fixture = try CharacterFixture.load(id), body = try CharacterFixture.body(id), library = try fixture.library()
        let gait = try #require(WalkGait.preset(named: fixture.player.walk))
        #expect(Set(fixture.stills.map(\.clip)) == Set(library.names), "every clip has stills")
        var worstPoint = 0.0
        for lab in fixture.stills {
            let clip = try #require(library[lab.clip])
            let parameters = WalkParameters(labBody: 0, labSpirit: 1, gait: gait, slopeDegrees: lab.slopeDegrees)
            let seat = lab.seat.map { FigureClip.Seat(x: $0["x"]!, height: $0["height"]!, depth: $0["depth"]!) }
            let still = FigureActionPlayer.still(of: clip, at: lab.t, parameters: parameters, seat: seat, front: lab.front, body: body)
            let (frame, _) = FigureActionPlayer.stillFrame(of: clip, at: lab.t, parameters: parameters, seat: seat, front: lab.front,
                                                           stripTolerance: FigureRig.defaultStripTolerance, body: body)
            let j = frame.joints, name = "\(id) \(lab.clip) at \(lab.t) s, \(lab.slopeDegrees)°, front \(lab.front)"
            var points = [ClipGoldenTests.distance(j.hip, lab.hip), ClipGoldenTests.distance(j.neck, lab.neck),
                          ClipGoldenTests.distance(j.head, lab.head), abs(frame.channels[ChannelPose.rootX] * RigSkeleton.unit - lab.root)]
            for side in 0...1 {
                points += [ClipGoldenTests.distance(j.legs[side].knee, lab.legs[side].knee), ClipGoldenTests.distance(j.legs[side].ankle, lab.legs[side].ankle),
                           ClipGoldenTests.distance(j.arms[side].elbow, lab.arms[side].elbow), ClipGoldenTests.distance(j.arms[side].wrist, lab.arms[side].wrist),
                           ClipGoldenTests.distance(j.arms[side].hand, lab.arms[side].hand)]
            }
            points += zip(j.tail, lab.tail).map { ClipGoldenTests.distance($0, $1) }
            let worst = points.max()!
            #expect(worst < ClipGoldenTests.pointTolerance, "\(name): a joint \(worst) px from the lab's")
            worstPoint = max(worstPoint, worst)
            #expect(still.slotAttachments == lab.slotSwaps, "\(name): slot attachments \(still.slotAttachments), lab \(lab.slotSwaps)")
            #expect(ClipFixture.value(still.drawOrder) == lab.order, "\(name): draw order")
            #expect(still.pose.parts.allSatisfy { $0.image != nil } && still.joints == FigureJoints(j), "\(name): the body's pose")
        }
        print("CHARACTERSTILLS \(id): \(fixture.stills.count) stills, joints \(worstPoint) px")
    }

    @Test("on a body the clips are retargeted once: deformations dropped, the seat scaled; the reference keeps them as written")
    func retargetsOnce() throws {
        let body = try CharacterFixture.body("test_elder")
        let clip = try #require(FigureClipLibrary.bundled["sit_down"])
        let player = FigureActionPlayer(clips: FigureClipLibrary([clip]), body: body), reference = FigureActionPlayer(clips: FigureClipLibrary([clip]))
        #expect(reference.retarget == nil && reference.playable["sit_down"]?.clip == clip)
        let retarget = try #require(player.retarget), on = try #require(player.playable["sit_down"]?.clip)
        #expect(on == retarget.clip(clip) && on != clip)
        if let seat = clip.stageSeat { #expect(abs(on.stageSeat!.height - seat.height * retarget.k) < 1e-12) }
        // The gap fades' stills of a playing clip do not retarget it again.
        let (once, _) = FigureActionPlayer.stillFrame(of: on, at: 1, parameters: player.parameters, seat: nil, front: 0,
                                                      stripTolerance: FigureRig.defaultStripTolerance, body: body, onBody: true)
        let (fresh, _) = FigureActionPlayer.stillFrame(of: clip, at: 1, parameters: player.parameters, seat: nil, front: 0,
                                                       stripTolerance: FigureRig.defaultStripTolerance, body: body)
        #expect(once.joints == fresh.joints)
        let deformed = try FigureClip(json: Data(try CharacterFixture.load("test_elder").testClips["t_deform"]!.utf8))
        #expect(deformed.deform != nil && retarget.clip(deformed).deform == nil)
    }

    @Test("a malformed body file is refused, and the reference is never read from one")
    func refusals() throws {
        let good = try JSONSerialization.jsonObject(with: Data(contentsOf: CharacterFixture.bodyURL("test_child"))) as! [String: Any]
        func refused(_ change: (inout [String: Any]) -> Void) -> Bool {
            var file = good
            change(&file)
            let data = try! JSONSerialization.data(withJSONObject: file)
            return (try? FigureBody(json: data)) == nil
        }
        #expect(!refused { _ in })
        #expect(refused { $0["version"] = 2 })
        #expect(refused { $0["walk"] = "Z" })
        #expect(refused { $0["id"] = "young" })
        #expect(refused { var l = $0["landmarks"] as! [String: Any]; l["kneeN"] = nil; $0["landmarks"] = l })
        #expect(refused { var i = $0["images"] as! [String: Any]; i["thigh_near"] = nil; $0["images"] = i })
        #expect(refused {
            var i = $0["images"] as! [String: Any], face = i["face"] as! [String: Any], paint = face["paint"] as! [String: Any]
            paint["hex"] = "0"
            face["paint"] = paint
            i["face"] = face
            $0["images"] = i
        })
        #expect(refused { $0["stand"] = ["lean": [1, 2]] })
        // A prop held: only in the near hand, only a prop slot the body has an image for.
        let pose: [String: Any] = ["stand": ["uarm": 1, "farm": 2, "hand": 3], "walk": ["uarm": 1, "farm": 2, "hand": 3]]
        #expect(refused { $0["holds"] = ["hand": "near", "prop": "cane", "tip": [1, 2], "pose": pose] })   // test_child has no cane
        #expect(refused { $0["holds"] = ["hand": "near", "prop": "face", "tip": [1, 2], "pose": pose] })
        // The far arm in the walk and the stand: "still" or "swing".
        #expect(!refused { $0["arms"] = ["far": "swing"] })
        #expect(refused { $0["arms"] = ["far": "wave"] })
        // A held prop's step (the older man's cane, `holds.plant`): a leg to step with, a stance within the cycle, two leans.
        let old = try JSONSerialization.jsonObject(with: Data(contentsOf: CharacterFixture.bodyURL("old"))) as! [String: Any]
        func stepRefused(_ change: (inout [String: Any]) -> Void) -> Bool {
            var file = old, holds = old["holds"] as! [String: Any], plant = holds["plant"] as! [String: Any]
            change(&plant)
            holds["plant"] = plant
            file["holds"] = holds
            let data = try! JSONSerialization.data(withJSONObject: file)
            return (try? FigureBody(json: data)) == nil
        }
        #expect(!stepRefused { _ in })
        #expect(stepRefused { $0["with"] = "left" })
        #expect(stepRefused { $0["stance"] = 1.2 })
        #expect(stepRefused { $0["tilt"] = [10] })
        // (20 November 2026, the outside review's F-14) no lift, which the seated stick's arc divides by.
        #expect(stepRefused { $0["lift"] = 0 })
        // ... and a prop with no length (its tip at the near wrist), which the seated stick divides by too.
        var stub = old, holds = old["holds"] as! [String: Any]
        holds["tip"] = (old["landmarks"] as! [String: Any])["wristN"]
        stub["holds"] = holds
        #expect((try? FigureBody(json: try JSONSerialization.data(withJSONObject: stub))) == nil)
        // A TEST-ONLY body carries the marker the release check refuses in a shipping build.
        #expect(good["marker"] as? String == "LONGROAD-TEST-ONLY-FIGURE-BODY" && good["testOnly"] as? Bool == true)
    }
}

/// The seam where the choice of body plugs in (`FigureBodyCatalog`): a figure family and an age level to a registered body.
@Suite("FigureBodyCatalog")
struct FigureBodyCatalogTests {
    static let catalog = FigureBodyCatalog([
        .init(id: "middle", family: "first", age: .middle),
        .init(id: "old", family: "first", age: .old),
        .init(id: "woman_old", family: "woman", age: .old),
        .init(id: "woman_child", family: "woman", age: .child),
        .init(id: "old", family: "other", age: .young),   // a repeated id is ignored
    ])

    @Test("a family's body at the age asked for; its nearest painted age; the reference for a family not painted")
    func resolves() {
        let c = Self.catalog
        #expect(c.entries.first == FigureBodyCatalog.referenceEntry && c.entries.count == 5)
        #expect(c.resolve(family: "first", age: .middle).id == "middle")
        #expect(c.resolve(family: "first", age: .old).id == "old")
        // No child painted in the first family: the reference (young) is the nearest.
        #expect(c.resolve(family: "first", age: .child).id == FigureBody.reference.id)
        // The woman, painted as a child and old: middle is nearer the old (child < young < middle < old); young, the child.
        #expect(c.resolve(family: "woman", age: .middle).id == "woman_old")
        #expect(c.resolve(family: "woman", age: .young).id == "woman_child")
        #expect(c.resolve(family: "woman", age: .old).id == "woman_old")
        // A family nobody has painted yet: the reference.
        #expect(c.resolve(family: "grandmother", age: .old) == FigureBodyCatalog.referenceEntry)
    }

    @Test("Release resolves every family and age to the reference; the bundled catalog lists no TEST-ONLY body")
    func bundled() throws {
        for family in ["first", "woman", ""] {
            for age in FigureAge.allCases {
                #expect(FigureBodyCatalog.reference.resolve(family: family, age: age).id == FigureBody.reference.id)
            }
        }
        #expect(FigureBodyCatalog.bundled.entries.allSatisfy { !$0.id.hasPrefix("test_") })
        #expect(FigureBody.bundled("young") === FigureBody.reference && FigureBody.bundled("test_elder") == nil)
        // The older man and the grown-up ship: the first family's old and middle ages resolve to them in the bundled catalog
        // (Release does not ask yet), its child age to the reference, the nearest painted age.
        #expect(FigureBodyCatalog.bundled.resolve(family: "first", age: .old).id == "old" && FigureBody.bundled("old")?.id == "old")
        #expect(FigureBodyCatalog.bundled.resolve(family: "first", age: .middle).id == "middle" && FigureBody.bundled("middle")?.id == "middle")
        #expect(FigureBodyCatalog.bundled.resolve(family: "first", age: .child).id == FigureBody.reference.id)
        // A catalog of loaded bodies: the test bodies by their own families and ages.
        let bodies = try CharacterFixture.testBodies.map(CharacterFixture.body)
        let catalog = FigureBodyCatalog(bodies: bodies)
        #expect(catalog.resolve(family: "first", age: .old).id == "test_elder")
        #expect(catalog.resolve(family: "first", age: .child).id == "test_child")
        #expect(catalog.resolve(family: "first", age: .middle).id == "young")
    }

    @Test("the catalog file reads, and refuses an age it does not know")
    func file() throws {
        let json = #"{"format": "longroad-figure-bodies", "version": 1, "bodies": [{"id": "middle", "age": "middle"}]}"#
        let c = try FigureBodyCatalog(json: Data(json.utf8))
        #expect(c.entries == [FigureBodyCatalog.referenceEntry, .init(id: "middle", family: "first", age: .middle)])
        #expect(throws: DecodingError.self) {
            try FigureBodyCatalog(json: Data(#"{"format": "longroad-figure-bodies", "version": 1, "bodies": [{"id": "x", "age": "teen"}]}"#.utf8))
        }
    }
}
