import Foundation
import Testing
@testable import FigureRig

/// Clip format version 5 (`deform`, clips/FORMAT.md "Deform (v5)"): the reader's checks, the player's layering and sampling, and
/// the deformed parts' skinned meshes against the parts lab's (`v5_deform` and the stills of `t_deform` in the fixture).
@Suite("Clip format version 5: deform")
struct DeformTests {
    /// A deformed lab mesh point may differ from the lab's by this much (PSD px): as `LabGoldenTests.meshTolerance`.
    static let meshTolerance = 0.02

    /// The lab's grid over a first-PSD part's box (`buildMesh`): about 22 px cells (at most 28 a side) on a bending part, the
    /// corners of a rigid one.
    static func grid(_ part: FigurePart) -> (nx: Int, ny: Int) {
        let box = part.artBox
        guard FigureSkin.bends(part) || part == .hair else { return (1, 1) }
        return (max(2, min(28, Int((box.width / 22).rounded(.up)))), max(2, min(28, Int((box.height / 22).rounded(.up)))))
    }

    /// The largest distance (PSD px) from the lab's deformed mesh of `name` to the same rest points deformed and skinned here.
    static func worstMiss(_ name: String, _ lab: ClipFixture.PartMesh, frame: PlayerFrame, flex: Double) throws -> Double {
        let part = try #require(FigurePart(rawValue: name), "\(name)")
        let deformation = try #require(FigureDeformation(frame.deform), "\(name): a deformation")
        let terms = try #require(deformation.parts[part], "\(name): its terms")
        // The lab's stills keep shapes of weight 0, which draw nothing; the player drops them.
        let weights = lab.weights.filter { $0 > 0 }
        #expect(terms.count == weights.count, "\(name): \(terms.count) shapes, lab \(weights.count)")
        for (term, weight) in zip(terms, weights) { #expect(abs(term.weight - weight) < 1e-4, "\(name): weight \(term.weight), lab \(weight)") }
        let skin = FigureSkin(joints: frame.joints, flex: flex, hairRotation: frame.hairRotation, tuftRotation: frame.tuftRotation, skeleton: .reference)
        let box = part.artBox, (nx, ny) = grid(part)
        #expect(lab.vertices == (nx + 1) * (ny + 1), "\(name): \(lab.vertices) vertices")
        var worst = 0.0
        for row in 0...ny {
            for column in 0...nx {
                let k = row * (nx + 1) + column
                let rest = StripLayout.rest(Vec2(x: box.width * Double(column) / Double(nx), y: box.height * Double(row) / Double(ny)), box: box)
                let binding: FigureSkin.Binding
                if part == .hair {
                    binding = FigureSkin.hairBinding(at: rest, .reference)
                } else if FigureSkin.bends(part) {
                    binding = FigureSkin.binding(part, at: rest, .reference)
                } else {
                    var rigid = FigureSkin.Binding()
                    rigid.add(FigureSkin.rigidBone(part), 1)
                    binding = rigid
                }
                let placed = skin.deform(rest, binding, displacedBy: FigureDeformation.displacement(terms, at: rest))
                let world = ClipGoldenTests.world(placed)
                worst = max(worst, hypot(world[0] - lab.positions[2 * k], world[1] - lab.positions[2 * k + 1]))
            }
        }
        return worst
    }

    @Test("the deformed parts' meshes follow the lab's within 0.02 px, step for step, with the same shapes' weights")
    func meshes() throws {
        let fixture = try ClipFixture.load()
        let sequence = try #require(fixture.sequences.first { $0.name == "v5_deform" })
        let recorded = try #require(sequence.partMeshes)
        var replay = ClipReplay(sequence, clips: try fixture.library(sequence))
        var checked = 0, worst = 0.0, layered = false
        for mesh in recorded {
            replay.advance(to: Double(mesh.step) / FigureActionPlayer.stepRate, everyStep: true)
            let frame = replay.player.current
            #expect((frame.deform == nil) == mesh.parts.isEmpty, "step \(mesh.step): a deformation \(frame.deform != nil), lab \(!mesh.parts.isEmpty)")
            if mesh.parts.isEmpty { continue }
            let drawn = try #require(FigureDeformation(frame.deform))
            #expect(Set(drawn.parts.keys.map(\.rawValue)) == Set(mesh.parts.keys), "step \(mesh.step): the parts deformed")
            for (name, lab) in mesh.parts {
                worst = max(worst, try Self.worstMiss(name, lab, frame: frame, flex: replay.player.parameters.flex))
                layered = layered || lab.weights.count > 2
                checked += 1
            }
        }
        print("DEFORMMESH \(checked) meshes, largest difference \(worst) px")
        #expect(checked >= 12 && layered, "the override and the additive clip layered")
        #expect(worst < Self.meshTolerance, "largest deformed mesh difference \(worst) px")
    }

    @Test("a still of a version 5 clip carries its deformation at full weight, as the lab's evalStatic")
    func stills() throws {
        let fixture = try ClipFixture.load()
        let library = try fixture.labLibrary()
        let stills = fixture.stills.filter { $0.partMeshes != nil }
        #expect(stills.count >= 3)
        var worst = 0.0
        for lab in stills {
            let clip = try #require(library[lab.clip])
            let parameters = WalkParameters(labBody: 0, labSpirit: 1, gait: .c, slopeDegrees: lab.slopeDegrees)
            let (frame, player) = FigureActionPlayer.stillFrame(of: clip, at: lab.t, parameters: parameters, seat: lab.seat, front: lab.front,
                                                                stripTolerance: FigureRig.defaultStripTolerance, body: .reference)
            for (name, mesh) in lab.partMeshes! where !mesh.weights.allSatisfy({ $0 == 0 }) {
                worst = max(worst, try Self.worstMiss(name, mesh, frame: frame, flex: player.parameters.flex))
            }
        }
        #expect(worst < Self.meshTolerance, "largest still mesh difference \(worst) px")
    }

    @Test("a deformation moves the strips of its parts only, never a joint; without one, every pose is as before")
    func strips() throws {
        let fixture = try ClipFixture.load()
        var library = try fixture.labLibrary()
        let deforming = try #require(library["t_deform"])
        var plain = deforming
        plain.deform = nil
        plain.name = "t_plain"
        library.add(plain)
        let parameters = WalkParameters(labBody: 0, labSpirit: 1, gait: .c, slopeDegrees: 0)
        var a = FigureActionPlayer(parameters: parameters, clips: library, seed: 3)
        var b = FigureActionPlayer(parameters: parameters, clips: library, seed: 3)
        a.play(clip: "t_deform")
        b.play(clip: "t_plain")
        var seen = 0
        for step in stride(from: 12, through: 600, by: 12) {
            let time = Double(step) / FigureActionPlayer.stepRate
            a.advance(to: time)
            b.advance(to: time)
            #expect(a.joints() == b.joints(), "a deformation never moves a joint")
            let poseA = a.pose(), poseB = b.pose()
            guard let deformation = FigureDeformation(a.current.deform) else {
                #expect(poseA == poseB, "no deformation, the same strips")
                continue
            }
            seen += 1
            for (pa, pb) in zip(poseA.parts, poseB.parts) {
                #expect(pa.part == pb.part)
                if deformation.parts[pa.part] == nil { #expect(pa == pb, "\(pa.part): not deformed, the same strips") }
            }
            // The strips of a deformed part follow the deformation: each strip's corners land within the tolerance (and the
            // overlap) of the deformed and skinned point.
            let frame = a.current
            let skin = FigureSkin(joints: frame.joints, flex: a.parameters.flex, skeleton: .reference)
            for part in poseA.parts where deformation.parts[part.part] != nil {
                let terms = deformation.parts[part.part]!, box = part.part.artBox
                var binding = FigureSkin.Binding()
                binding.add(FigureSkin.rigidBone(part.part), 1)
                for strip in part.strips {
                    let centre = Vec2(x: strip.source.x + strip.source.width / 2, y: strip.source.y + strip.source.height / 2)
                    let rest = StripLayout.rest(centre, box: box)
                    let bound = FigureSkin.bends(part.part) ? FigureSkin.binding(part.part, at: rest, .reference) : binding
                    let want = frame.joints.toFigure.apply(skin.deform(rest, bound, displacedBy: FigureDeformation.displacement(terms, at: rest)))
                    let got = strip.transform.apply(centre)
                    #expect(hypot(got.x - want.x, got.y - want.y) < 2 * FigureRig.defaultStripTolerance + 1, "\(part.part): a strip strays")
                }
            }
        }
        #expect(seen > 30, "\(seen) deformed frames")
    }

    @Test("the reader reads version 5 as the lab does, and refuses version 6, an older version using deform, and bad deformations")
    func reader() throws {
        let fixture = try ClipFixture.load()
        let text = try #require(fixture.testClips["t_deform"])
        let clip = try FigureClip(json: Data(text.utf8))
        #expect(clip.version == 5 && clip.minimumVersion == 5 && clip.deform?.count == 3)
        #expect(clip.versionTwoUses.contains("tin/tout"), "the chest's weight keys have slopes")
        let farm = try #require(clip.deform?["farm_far"])
        #expect(farm.shapes.map(\.name) == ["bunch", "curl"] && farm.shapes.allSatisfy { $0.offsets.count == 20 })
        #expect(farm.lattice == DeformLattice(x0: 932, y0: 773, x1: 1098, y1: 964, columns: 4, rows: 5))
        // Written back, it reads the same.
        let again = try FigureClip(parsing: clip.tree)
        #expect(again.deform == clip.deform && again.version == 5)

        guard case .object(let tree) = try JSONDecoder().decode(FigureClip.Value.self, from: Data(text.utf8)) else {
            Issue.record("not an object")
            return
        }
        func refuses(_ change: (inout [String: FigureClip.Value]) -> Void, _ expected: String) {
            var o = tree
            change(&o)
            do {
                _ = try FigureClip(parsing: .object(o))
                Issue.record("read a clip that should be refused: \(expected)")
            } catch let error as FigureClip.FormatError {
                #expect(error.description.contains(expected), "\(error.description) should say \(expected)")
            } catch {
                Issue.record("\(error)")
            }
        }
        refuses({ $0["version"] = .number(4) }, "version 4 cannot use deform: set version 5")
        refuses({ $0["version"] = .number(6) }, "this reader reads versions 1 to 5")
        func editing(_ part: String, _ change: @escaping (inout [String: FigureClip.Value]) -> Void) -> (inout [String: FigureClip.Value]) -> Void {
            { o in
                guard case .object(var deform)? = o["deform"], case .object(var entry)? = deform[part] else { return }
                change(&entry)
                deform[part] = .object(entry)
                o["deform"] = .object(deform)
            }
        }
        refuses({ o in
            guard case .object(var deform)? = o["deform"] else { return }
            deform["elbow"] = deform["farm_far"]
            o["deform"] = .object(deform)
        }, "deform: unknown part or slot \"elbow\"")
        refuses({ $0["deform"] = .array([]) }, "deform must be an object")
        refuses(editing("hand_far") { $0["box"] = .array([1042, 903, 1000, 1012].map(FigureClip.Value.number)) }, "deform.hand_far.box")
        refuses(editing("hand_far") { $0["lattice"] = .array([1, 3].map(FigureClip.Value.number)) }, "deform.hand_far.lattice")
        refuses(editing("hand_far") { $0["lattice"] = .array([3, 17].map(FigureClip.Value.number)) }, "deform.hand_far.lattice")
        refuses(editing("hand_far") { $0["lattice"] = .array([4, 3].map(FigureClip.Value.number)) }, "deform.hand_far.shapes.turn: 12 offsets")
        refuses(editing("hand_far") { $0["shapes"] = .object([:]) }, "deform.hand_far.shapes: at least one shape")
        refuses(editing("hand_far") { $0["extra"] = .bool(true) }, "deform.hand_far: unknown key \"extra\"")
        refuses(editing("hand_far") { $0["weight"] = .object([:]) }, "the shape \"turn\" needs weight keys")
        refuses(editing("hand_far") { e in
            guard case .object(var w)? = e["weight"] else { return }
            w["other"] = w["turn"]
            e["weight"] = .object(w)
        }, "deform.hand_far.weight: no shape \"other\"")
        refuses(editing("hand_far") { e in
            guard case .object(var shapes)? = e["shapes"], case .array(var offsets)? = shapes["turn"] else { return }
            offsets[0] = .array([.number(65), .number(0)])
            shapes["turn"] = .array(offsets)
            e["shapes"] = .object(shapes)
        }, "each within ±64")
        refuses(editing("hand_far") { e in
            e["weight"] = .object(["turn": .array([.object(["t": .number(0), "v": .number(1.5)])])])
        }, "deform.hand_far.weight.turn: values must be 0..1")
    }

    @Test("the lattice: zero two grid steps outside its box, never larger than its largest control offset, linear offsets kept")
    func lattice() {
        let lattice = DeformLattice(x0: 100, y0: 200, x1: 300, y1: 400, columns: 3, rows: 3)
        let ones = [DeformOffset](repeating: DeformOffset(dx: 2, dy: -3), count: 9)
        let inside = lattice.offset(ones, x: 200, y: 300)
        // The cubic B-spline of a constant is the constant where all its kernels are inside; at the centre of a 3 × 3 lattice
        // they are.
        #expect(abs(inside.dx - 2) < 1e-12 && abs(inside.dy + 3) < 1e-12)
        #expect(lattice.offset(ones, x: 100 - 200, y: 300) == DeformOffset(dx: 0, dy: 0), "two grid steps left of the box")
        #expect(lattice.offset(ones, x: 200, y: 400 + 200 + 1e-9) == DeformOffset(dx: 0, dy: 0), "two grid steps below it")
        #expect(lattice.offset(ones, x: .infinity, y: 0) == DeformOffset(dx: 0, dy: 0))
        var largest = 0.0
        for k in 0..<400 {
            let x = 60 + Double(k % 20) * 14, y = 160 + Double(k / 20) * 14
            let o = lattice.offset(ones, x: x, y: y)
            largest = max(largest, abs(o.dx), abs(o.dy) / 1.5)
        }
        #expect(largest <= 2 + 1e-12)
    }
}
