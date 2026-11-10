import Foundation
import Testing
@testable import FigureRig

/// Another body against the parts lab (`createRig` on an art with `character`; docs/handoffs/characters.md): the TEST-ONLY bodies
/// `test_elder` and `test_child` read from the tables gen_art.py writes for them, measured, walking and standing as the lab's rig
/// does on them, and their own slots skinned as the lab skins them.
@Suite("Bodies match the parts lab")
struct CharacterGoldenTests {
    static let pointTolerance = 0.01
    static let meshTolerance = 0.02

    static func distance(_ a: FigureJoints.Point, _ b: [Double]) -> Double { hypot(a.x - b[0], a.y - b[1]) }

    @Test("a body's file reads: its id, age, family, walk, style, and its art's slots", arguments: CharacterFixture.bodies)
    func reads(_ id: String) throws {
        let body = try CharacterFixture.body(id)
        #expect(body.id == id && body.isTestOnly && !body.isReference && body.family == FigureBodyCatalog.referenceFamily)
        let elder = id == "test_elder"
        #expect(body.age == (elder ? "old" : "child"))
        #expect(body.walkName == (elder ? "older" : "child") && body.gait == WalkGait.preset(named: body.walkName))
        #expect(body.tempo == (elder ? 1.15 : 0.95) && body.spirit == 1)
        let slots = Set(try #require(body.slots).bendingHair.map(\.slot))
        #expect(slots.isSuperset(of: [.pelvis, .chest, .eye, .mouth, .shoulderNear, .hair, .scarfTail, .scarfCollar]), "\(slots)")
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
        #expect(K.kb < 1 && K.kb > 0.5, "\(id): a smaller body")
    }

    @Test("a body walks its own walk on its legs and stands its own stand, within 0.01 px of the lab", arguments: CharacterFixture.bodies)
    func walks(_ id: String) throws {
        let fixture = try CharacterFixture.load(id), body = try CharacterFixture.body(id)
        #expect(fixture.walks.count == 3)
        for walk in fixture.walks {
            let p = WalkParameters(labBody: fixture.player.body, labSpirit: fixture.player.spirit, gait: body.gait, slopeDegrees: walk.slopeDegrees)
            var rig = FigureRig(parameters: p, body: body)
            var state = WalkState(slopeDegrees: walk.slopeDegrees), standing = LabJoints?.none, steps = 0
            var worst = 0.0, worstScalar = 0.0
            for sample in walk.samples {
                let lab: LabJoints
                if walk.posture == "walking" {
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
        #expect(FigureBodyCatalog.bundled.resolve(family: "first", age: .middle).id == "young")   // until a middle-aged body ships
        #expect(FigureBody.bundled("young") === FigureBody.reference && FigureBody.bundled("test_elder") == nil)
        // A catalog of loaded bodies: the test bodies by their own families and ages.
        let bodies = try CharacterFixture.bodies.map(CharacterFixture.body)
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
