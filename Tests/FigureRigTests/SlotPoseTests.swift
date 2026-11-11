import Foundation
import Testing
@testable import FigureRig

/// Rig v2's step 2 slots (the lab's `createRig(…, { parts: 'v2' })`): the slots the stand-ins draw, the waist's blend, the
/// shoulder cap, the face's slots and the hands' attachments, against the lab's skinned meshes.
@Suite("FigureActionPlayer slot pose")
struct SlotPoseTests {
    /// The lab's mesh grid over an image's box: about `cell` px cells (at most `most` a side) on a bending image, its corners on
    /// a rigid one (the lab's `buildMesh`).
    static func grid(_ rule: SlotSkin.Rule, _ box: RigRect) -> (nx: Int, ny: Int) {
        let (cell, most): (Double, Int)
        switch rule {
        case .rigid: return (1, 1)
        case .part(let part): if !FigureSkin.bends(part) { return (1, 1) }; (cell, most) = (22, 28)
        case .waist: (cell, most) = (10, 64)
        case .hair, .skirt: (cell, most) = (22, 28)
        }
        return (max(2, min(most, Int((box.width / cell).rounded(.up)))), max(2, min(most, Int((box.height / cell).rounded(.up)))))
    }

    @Test("the slots' skinned meshes land within 0.02 px of the lab's: waist, shoulder cap, eyes, mouth, hands")
    func meshes() throws {
        let fixture = try ClipFixture.load()
        var checked = 0, worst = 0.0
        for sequence in fixture.sequences where !sequence.slotMeshes.isEmpty {
            var replay = ClipReplay(sequence, clips: try fixture.library(sequence))
            for mesh in sequence.slotMeshes {
                replay.advance(to: Double(mesh.step) / FigureActionPlayer.stepRate, everyStep: true)
                let frame = replay.player.current
                let skin = FigureSkin(joints: frame.joints, flex: replay.player.parameters.flex, hairRotation: frame.hairRotation,
                                      tuftRotation: frame.tuftRotation, skeleton: .reference)
                for (name, lab) in mesh.parts {
                    let slot = try #require(FigureSlot(rawValue: String(name.prefix { $0 != "." })), "\(name)")
                    let box = try #require(FigureSlot.imageBox(lab.image), "\(lab.image)")
                    #expect([box.x, box.y, box.x + box.width, box.y + box.height] == lab.box, "\(name)")
                    let rule = SlotSkin.rule(slot, hairBends: true)
                    let (nx, ny) = Self.grid(rule, box)
                    #expect(lab.vertices == (nx + 1) * (ny + 1), "\(name): \(lab.vertices) vertices, \(nx) × \(ny) cells")
                    guard lab.vertices == (nx + 1) * (ny + 1) else { continue }
                    for row in 0...ny {
                        for column in 0...nx {
                            let k = row * (nx + 1) + column
                            let local = Vec2(x: box.width * Double(column) / Double(nx), y: box.height * Double(row) / Double(ny))
                            let rest = StripLayout.rest(local, box: box)
                            let placed: Vec2
                            switch rule {
                            case .rigid(let bone): placed = skin.bone(bone).apply(rest)
                            case .part(let part):
                                placed = FigureSkin.bends(part) ? skin.deform(rest, FigureSkin.binding(part, at: rest, .reference))
                                    : skin.bone(FigureSkin.rigidBone(part)).apply(rest)
                            case .waist: placed = skin.deform(rest, SlotSkin.waistBinding(at: rest, .reference))
                            case .hair: placed = skin.deform(rest, FigureSkin.hairBinding(at: rest, .reference))
                            case .skirt: placed = skin.deform(rest, SlotSkin.skirtBinding(at: rest, box: box, .reference))
                            }
                            let world = ClipGoldenTests.world(placed)
                            let miss = hypot(world[0] - lab.positions[2 * k], world[1] - lab.positions[2 * k + 1])
                            worst = max(worst, miss)
                        }
                    }
                    checked += 1
                }
            }
        }
        print("SLOTMESH \(checked) meshes, largest difference \(worst) px")
        #expect(checked >= 5 * 20)
        #expect(worst < 0.02, "largest slot mesh difference \(worst) px")
    }

    @Test("the slot pose: the slots the art has, their attachments' images, the clip's draw order, finite strips in the image")
    func pose() throws {
        let fixture = try ClipFixture.load()
        let sequence = try #require(fixture.sequences.first { $0.name == "v2_look_sway_nod" })
        var replay = ClipReplay(sequence, clips: try fixture.library(sequence))
        let drawn: [FigureSlot] = [.handFar, .forearmFar, .upperArmFar, .shinFar, .thighFar, .shoeFar, .shinNear, .thighNear, .shoeNear,
                                   .neck, .pelvis, .chest, .handNear, .upperArmNear, .shoulderNear, .forearmNear, .face, .eye, .mouth,
                                   .hair, .scarfTail, .scarfCollar]
        var sawUp = false, sawYawn = false
        for step in stride(from: 24, through: sequence.steps, by: 24) {
            replay.advance(to: Double(step) / FigureActionPlayer.stepRate)
            let pose = replay.player.slotPose(), attachments = replay.player.slotAttachments
            #expect(Set(pose.slots.map(\.slot)) == Set(drawn) && pose.slots.count == drawn.count)
            if replay.player.drawOrder == nil { #expect(pose.slots.map(\.slot) == drawn) }
            for s in pose.slots {
                #expect(s.attachment == attachments[s.slot.rawValue])
                let box = try #require(FigureSlot.imageBox(s.image))
                for strip in s.strips {
                    let m = strip.transform
                    let finite = [m.a, m.b, m.c, m.d, m.tx, m.ty].allSatisfy { $0.isFinite }
                    #expect(finite, "\(s.slot)")
                    #expect(strip.source.x + strip.source.width <= box.width + 1e-9 && strip.source.y + strip.source.height <= box.height + 1e-9)
                }
            }
            let eye = try #require(pose.slots.first { $0.slot == .eye })
            if eye.attachment == "up" { sawUp = true; #expect(eye.image == "eye.up" && eye.isStandIn) }
            if eye.attachment == nil { #expect(eye.image == "eye.open") }
            if pose.slots.first(where: { $0.slot == .mouth })?.image == "mouth.yawn" { sawYawn = true }
            // The real hands win over their stand-ins; the pelvis and the chest bend at the waist (several strips).
            #expect(pose.slots.first { $0.slot == .handNear }?.image == "hand_near")
            #expect(pose.slots.first { $0.slot == .pelvis }!.strips.count > 1 && pose.slots.first { $0.slot == .chest }!.strips.count > 1)
        }
        #expect(sawUp && sawYawn)
        // The near arm in front takes its shoulder cap along.
        let moved = ArtSet.order(drawn.map(\.rawValue), [FigureClip.Arrangement.nearArmFront.move])
        #expect(Array(moved.suffix(6)) == ["uarm_near", "shoulder_near", "farm_near", "hand_near", "scarf_tail", "scarf_collar"])
    }

    @Test("draw-order moves: after, before, absent names, lists (the lab's orderParts)")
    func order() {
        let names = ["a", "b", "c", "d", "e"]
        typealias M = FigureClip.Move
        #expect(ArtSet.order(names, [M(move: ["b", "a"], after: "d")]) == ["c", "d", "b", "a", "e"])
        #expect(ArtSet.order(names, [M(move: ["e"], before: "b")]) == ["a", "e", "b", "c", "d"])
        #expect(ArtSet.order(names, [M(move: ["c", "x"], after: "nowhere")]) == ["c", "a", "b", "d", "e"])
        #expect(ArtSet.order(names, [M(move: ["a"], before: "nowhere")]) == ["b", "c", "d", "e", "a"])
        #expect(ArtSet.order(names, [M(move: ["a"], after: "e"), M(move: ["e"], before: "b")]) == ["e", "b", "c", "d", "a"])
    }

    @Test("swap names between the art sets (the lab's SWAP_ALIASES)")
    func aliases() {
        #expect(ArtSet.firstPSD.names([("eye", "half")]) == ["features": "eyesHalf", "eye_hi": "eyesHalf"])
        #expect(ArtSet.firstPSD.names([("eye", "closed"), ("hand_near", "relaxed"), ("mouth", "yawn")]) == ["features": "eyesClosed", "eye_hi": "none"])
        #expect(ArtSet.firstPSD.names([("chest", "none"), ("hand_far", "fist"), ("cup", "full")]) == ["torso": "none", "hand_far": "fist"])
        #expect(ArtSet.slots.names([("features", "eyesHalf"), ("eye_hi", "none")]) == ["eye": "half"])
        #expect(ArtSet.slots.names([("features", "none")]) == ["eye": "none", "mouth": "none"])
        #expect(ArtSet.slots.names([("torso", "none"), ("hand_near", "scratch")]) == ["chest": "none", "pelvis": "none", "hand_near": "scratch"])
    }
}
