import Foundation
import Testing
@testable import FigureRig

/// Version 5 deformations (clips/FORMAT.md, "Deform (v5)") on the meshes the Metal path draws (`FigureMesh`, the GPU mesh plan's
/// phase P2): a deformed part's vertices against the parts lab's deformed meshes, the Metal path's mesh against the strips the
/// `Canvas` path draws for the same frames, a deformed rigid part drawn from its lattice, and frames without a deformation as
/// before. The sequence is the fixture's `v5_deform` (`t_deform` on the far forearm, the far hand and the chest, then the additive
/// `t_deform_add`), replayed as `DeformTests` replays it.
@Suite("FigureRig meshes with version 5 deformations")
struct MeshDeformTests {

    /// The parts lab's grid: 22 px cells over every bending part's box, every cell kept, the hair rigid (`MeshTests`' lab parity).
    static let labMesh = FigureMesh(cells: .uniform(22), hairBends: false, trimMargin: nil)

    static func inverse(_ m: RigAffine) -> RigAffine {
        let det = m.a * m.d - m.b * m.c
        let a = m.d / det, b = -m.b / det, c = -m.c / det, d = m.a / det
        return RigAffine(a: a, b: b, c: c, d: d, tx: -(a * m.tx + c * m.ty), ty: -(b * m.tx + d * m.ty))
    }

    /// The replayed frames at the fixture's recorded steps that deform something, with the lab's meshes.
    static func deformedSteps() throws -> [(player: FigureActionPlayer, lab: ClipFixture.PartMeshes)] {
        let fixture = try ClipFixture.load()
        let sequence = try #require(fixture.sequences.first { $0.name == "v5_deform" })
        var replay = ClipReplay(sequence, clips: try fixture.library(sequence))
        var out: [(FigureActionPlayer, ClipFixture.PartMeshes)] = []
        for mesh in try #require(sequence.partMeshes) {
            replay.advance(to: Double(mesh.step) / FigureActionPlayer.stepRate, everyStep: true)
            if !mesh.parts.isEmpty { out.append((replay.player, mesh)) }
        }
        return out
    }

    @Test("a deformed bending part's vertices follow the lab's deformed meshes within 0.02 px; the others are as without a deformation")
    func lab() throws {
        let steps = try Self.deformedSteps()
        #expect(steps.count >= 5, "the recorded steps that deform: \(steps.count)")
        var worst = 0.0, checked = 0
        for (player, lab) in steps {
            let frame = player.current
            let deformed = FigureActionPlayer.meshFrame(frame, flex: player.parameters.flex, mesh: Self.labMesh, skeleton: .reference)
            var plain = frame
            plain.deform = nil
            let undeformed = FigureActionPlayer.meshFrame(plain, flex: player.parameters.flex, mesh: Self.labMesh, skeleton: .reference)
            let skin = FigureSkin(joints: frame.joints, flex: player.parameters.flex, hairRotation: frame.hairRotation,
                                  tuftRotation: frame.tuftRotation, skeleton: .reference)
            let back = Self.inverse(skin.joints.toFigure)
            for part in Self.labMesh.parts {
                if let mesh = lab.parts[part.part.rawValue], part.bends {
                    #expect(mesh.vertices == part.vertices.count, "\(part.part): the lab's grid")
                    for (k, v) in part.vertices.enumerated() {
                        let p = back.apply(x: Double(deformed.positions[v].x), y: Double(deformed.positions[v].y))
                        let world = ClipGoldenTests.world(Vec2(x: p.x, y: p.y))
                        worst = max(worst, hypot(world[0] - mesh.positions[2 * k], world[1] - mesh.positions[2 * k + 1]))
                    }
                    checked += 1
                } else if lab.parts[part.part.rawValue] == nil {
                    #expect(part.vertices.allSatisfy { deformed.positions[$0] == undeformed.positions[$0] }, "\(part.part): not deformed")
                }
            }
        }
        print("MESHDEFORM \(checked) deformed bending parts, largest difference from the lab \(worst) px")
        #expect(checked >= 10, "deformed bending parts checked: \(checked)")
        // Float32 positions mapped back through the figure's map: the lab's tolerance plus the rounding.
        #expect(worst < 0.02, "largest difference \(worst) px")
    }

    @Test("a deformed rigid part is placed on its lattice by the strips' function, and the draw list draws it from there")
    func rigidLattice() throws {
        let steps = try Self.deformedSteps()
        let rects = Dictionary(uniqueKeysWithValues: FigurePart.allCases.map { part in
            (part, RigRect(x: -1, y: -1, width: part.artBox.width + 2, height: part.artBox.height + 2))
        })
        let art = FigureMeshArt(parts: rects)
        var seen = 0
        for (player, lab) in steps where lab.parts["hand_far"] != nil {
            let frame = player.current
            let mesh = FigureActionPlayer.meshFrame(frame, flex: player.parameters.flex, mesh: .standard, skeleton: .reference)
            let k = try #require(mesh.items.firstIndex { $0.part == .handFar })
            let item = mesh.items[k]
            let part = FigureMesh.standard.parts[item.meshPart]
            let lattice = try #require(part.lattice)
            let corners = try #require(item.lattice, "the far hand deformed")
            #expect(corners.count == lattice.local.count)
            let deformation = try #require(FigureDeformation(frame.deform))
            let terms = try #require(deformation.parts[.handFar])
            let skin = FigureSkin(joints: frame.joints, flex: player.parameters.flex, hairRotation: frame.hairRotation,
                                  tuftRotation: frame.tuftRotation, skeleton: .reference)
            var binding = FigureSkin.Binding()
            binding.add(FigureSkin.rigidBone(.handFar), 1)
            for c in lattice.rest.indices {
                let p = skin.joints.toFigure.apply(skin.deform(lattice.rest[c], binding, displacedBy: FigureDeformation.displacement(terms, at: lattice.rest[c])))
                #expect(abs(Double(corners[c].x) - p.x) < 1e-3 && abs(Double(corners[c].y) - p.y) < 1e-3)
            }
            // The lattice reaches past the box on every side, as the strips' rigid lattice does.
            let reach = Float(StripLayout.rigidReach)
            #expect(lattice.local.map(\.x).min() == -reach && lattice.local.map(\.y).min() == -reach)
            let (vertices, draws) = art.drawList(mesh)
            let draw = try #require(draws.first { $0.part == .handFar })
            guard case .vertices(let range) = draw.primitive else {
                Issue.record("a deformed rigid part draws its lattice: \(draw.primitive)")
                continue
            }
            #expect(range.count == lattice.indices.count && vertices.count <= art.vertexCapacity)
            for (n, index) in lattice.indices.enumerated() {
                #expect(vertices[range.lowerBound + n].position == corners[Int(index)])
            }
            seen += 1
        }
        #expect(seen >= 3, "frames deforming the far hand: \(seen)")
    }

    @Test("the Metal path's mesh draws a deformed part where the Canvas path's strips draw it")
    func strips() throws {
        let steps = try Self.deformedSteps()
        var worst = 0.0, points = 0
        for (player, lab) in steps {
            let pose = player.pose(), mesh = player.meshFrame()
            #expect(mesh.items.map(\.part) == pose.parts.map(\.part))
            for name in lab.parts.keys {
                let part = try #require(FigurePart(rawValue: name))
                let item = try #require(mesh.items.first { $0.part == part })
                let strips = try #require(pose.parts.first { $0.part == part }?.strips)
                let meshPart = FigureMesh.standard.parts[item.meshPart]
                // The points the mesh places: a bending part's vertices, a rigid part's lattice corners inside its box.
                var placed: [(local: SIMD2<Float>, at: SIMD2<Float>)] = []
                if let corners = item.lattice, let lattice = meshPart.lattice {
                    for c in corners.indices { placed.append((lattice.local[c], corners[c])) }
                } else {
                    for v in meshPart.vertices { placed.append((FigureMesh.standard.local[v], mesh.positions[v])) }
                }
                for (local, at) in placed {
                    let x = Double(local.x), y = Double(local.y)
                    guard x > 0.5, y > 0.5, x < meshPart.box.width - 0.5, y < meshPart.box.height - 0.5,
                          let strip = strips.last(where: { $0.source.x <= x && x <= $0.source.x + $0.source.width
                              && $0.source.y <= y && y <= $0.source.y + $0.source.height }) else { continue }
                    let q = strip.transform.apply(x: x, y: y)
                    worst = max(worst, hypot(Double(at.x) - q.x, Double(at.y) - q.y))
                    points += 1
                }
            }
        }
        print("MESHDEFORM strips: \(points) points, largest distance \(worst) px")
        #expect(points > 1_000)
        // The strips stray up to their tolerance (3 px) from the deformed bend they are cut against; the mesh sits on it.
        #expect(worst < 4, "largest distance between the mesh and the strips \(worst) px")
    }
}
