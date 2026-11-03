import Foundation
import Testing
@testable import FigureRig

/// The mesh frame turned into what a GPU draws (`FigureMeshArt.drawList`, the GPU mesh plan's phase P2): the vertices, the draw
/// calls back to front and the image each samples, by the same rules as the strips' renderer (SceneRendering's
/// `FigureDrawing.draw`); the transform into clip space; the drawn pose as a mesh frame; the memory layout the shader reads.
@Suite("FigureRig mesh draw list")
struct MeshDrawListTests {

    /// Each part's image a little larger than its box, as the bundled images are (a transparent pixel all round).
    static let partRects: [FigurePart: RigRect] = Dictionary(uniqueKeysWithValues: FigurePart.allCases.map { part in
        let box = FigureRigArt.box(part)
        return (part, RigRect(x: -2.5, y: -1.5, width: box.width + 5, height: box.height + 3))
    })

    static let art = FigureMeshArt(parts: partRects)

    static func walkFrame(_ f: Int = 6) -> FigureMeshFrame {
        var rig = FigureRig(parameters: WalkParameters(), stripTolerance: 3)
        rig.advance(to: 8 + Double(f) / 30)
        return rig.meshFrame()
    }

    static func item(_ frame: FigureMeshFrame, _ part: FigurePart) -> Int {
        frame.items.firstIndex { $0.part == part }!
    }

    @Test("the walk: every part back to front, its triangles from the mesh, its vertices where the frame puts them, sampling its own image")
    func walk() {
        let mesh = FigureMesh.standard
        let frame = Self.walkFrame()
        let (vertices, draws) = Self.art.drawList(frame)
        #expect(draws.map(\.part) == frame.items.map(\.part))
        #expect(vertices.count == mesh.vertexCount, "no quads of their own in the walk")
        let uv = mesh.textureCoordinates { Self.partRects[$0]! }
        for v in 0..<mesh.vertexCount {
            #expect(vertices[v].position == frame.positions[v])
            #expect(vertices[v].uv == uv[v])
        }
        for draw in draws {
            let part = mesh.parts.first { $0.part == draw.part }!
            #expect(draw.image == .part(draw.part))
            #expect(draw.primitive == .triangles(part.indices), "\(draw.part): its triangles, both layers of a fold in one call")
            if case .triangles(let range) = draw.primitive {
                #expect(range.lowerBound % 6 == 0, "a whole cell: a 4-byte aligned offset into UInt16 indices")
            }
        }
        #expect(frame.items.contains { $0.folds }, "frame 6 folds the shoe's crease")
    }

    @Test("a stage's clip: the clip's draw order and attachments, an attachment with a box of its own as a quad over that box")
    func stage() throws {
        var stage = FigureActionStage(program: .clip("scratch_head"), parameters: WalkParameters(), states: FigureStates.bundled,
                                      stripTolerance: 3, time: 0)
        // The first frame, at 30 fps, that swaps the far hand (the clip opens it, 0.67–2.23 s).
        var frame = stage.meshFrame()
        for k in 1...120 where !frame.items.contains(where: { $0.attachmentKey?.hasPrefix("hand_far@") == true }) {
            stage.advance(to: Double(k) / 30)
            frame = stage.meshFrame()
        }
        let key = try #require(frame.items.compactMap(\.attachmentKey).first { $0.hasPrefix("hand_far@") }, "the open hand")
        let box = FigureRigArt.box(.handFar)
        let rect = RigRect(x: -9, y: 0, width: box.width + 11, height: box.height - 4)
        let art = FigureMeshArt(parts: Self.partRects, attachments: [key: FigureMeshArt.Attachment(part: .handFar, rect: rect)])
        let (vertices, draws) = art.drawList(frame)
        #expect(draws.map(\.part) == frame.items.filter { !$0.isHidden }.map(\.part), "the clip's order; hidden parts left out")
        let hand = try #require(draws.first { $0.part == .handFar })
        #expect(hand.image == .attachment(key))
        guard case .quad(let first) = hand.primitive else {
            Issue.record("the attachment is not a quad: \(hand.primitive)")
            return
        }
        #expect(first == FigureMesh.standard.vertexCount && vertices.count == first + 4)
        let map = try #require(frame.items[Self.item(frame, .handFar)].map)
        let corners = [(rect.x, rect.y), (rect.x + rect.width, rect.y), (rect.x, rect.y + rect.height),
                       (rect.x + rect.width, rect.y + rect.height)]
        for (k, corner) in corners.enumerated() {
            let p = map.apply(x: corner.0, y: corner.1)
            #expect(abs(Double(vertices[first + k].position.x) - p.x) < 1e-3 && abs(Double(vertices[first + k].position.y) - p.y) < 1e-3)
        }
        let unit: [SIMD2<Float>] = [SIMD2(0, 0), SIMD2(1, 0), SIMD2(0, 1), SIMD2(1, 1)]
        #expect(vertices[first..<(first + 4)].map(\.uv) == unit)
        // Without that attachment's image, the hand draws its own.
        #expect(Self.art.drawList(frame).draws.first { $0.part == .handFar }?.image == .part(.handFar))
    }

    @Test("the rules: hidden, not finite or without an image draws nothing; an attachment of another part or unknown draws the part's own image")
    func rules() {
        let walk = Self.walkFrame(1)
        var frame = walk
        frame.items[Self.item(frame, .features)].attachment = PartPose.hidden
        frame.items[Self.item(frame, .torso)].isDrawable = false
        frame.items[Self.item(frame, .handFar)].attachment = "fist"
        frame.items[Self.item(frame, .handNear)].attachment = "wave"
        var rects = Self.partRects
        rects[.neck] = nil
        let misplaced = FigureMeshArt.Attachment(part: .handNear, rect: RigRect(x: 0, y: 0, width: 10, height: 10))
        let art = FigureMeshArt(parts: rects, attachments: ["hand_far@fist": misplaced])
        let draws = art.drawList(frame).draws
        let parts = draws.map(\.part)
        #expect(!parts.contains(.features) && !parts.contains(.torso) && !parts.contains(.neck))
        #expect(parts.count == walk.items.count - 3)
        #expect(draws.first { $0.part == .handFar }?.image == .part(.handFar), "the table's image is another part's")
        #expect(draws.first { $0.part == .handNear }?.image == .part(.handNear), "no image for that attachment")
    }

    @Test("an attachment on a bending part samples its own rect over the part's triangles")
    func bendingAttachment() {
        var frame = Self.walkFrame()
        frame.items[Self.item(frame, .thighNear)].attachment = "patched"
        let box = FigureRigArt.box(.thighNear)
        let rect = RigRect(x: 4, y: 6, width: box.width - 8, height: box.height - 12)
        let art = FigureMeshArt(parts: Self.partRects, attachments: ["thigh_near@patched": .init(part: .thighNear, rect: rect)])
        let (vertices, draws) = art.drawList(frame)
        let mesh = FigureMesh.standard
        let part = mesh.parts.first { $0.part == .thighNear }!
        #expect(draws.first { $0.part == .thighNear } == FigureMeshDraw(part: .thighNear, image: .attachment("thigh_near@patched"),
                                                                         primitive: .triangles(part.indices)))
        for v in part.vertices {
            #expect(vertices[v].uv == FigureMeshArt.uv(mesh.local[v], in: rect))
        }
        let other = mesh.parts.first { $0.part == .shinNear }!
        let own = mesh.textureCoordinates { Self.partRects[$0]! }
        #expect(other.vertices.allSatisfy { vertices[$0].uv == own[$0] }, "other parts keep their own image's coordinates")
    }

    @Test("every rigid part showing an attachment of its own box stays within the vertex capacity")
    func capacity() {
        var frame = Self.walkFrame()
        let mesh = FigureMesh.standard
        var attachments: [String: FigureMeshArt.Attachment] = [:]
        for k in frame.items.indices where !mesh.parts[frame.items[k].meshPart].bends {
            let part = frame.items[k].part
            frame.items[k].attachment = "other"
            attachments["\(part.rawValue)@other"] = .init(part: part, rect: RigRect(x: -3, y: -3, width: 20, height: 20))
        }
        let art = FigureMeshArt(parts: Self.partRects, attachments: attachments)
        let (vertices, draws) = art.drawList(frame)
        let quads = draws.filter { if case .quad = $0.primitive { return true } else { return false } }.count
        #expect(quads == attachments.count && quads > 5)
        #expect(vertices.count == mesh.vertexCount + 4 * quads && vertices.count <= art.vertexCapacity)
    }

    @Test("clip space: the drawable's top-left corner at (−1, +1), its bottom-right at (+1, −1), through the placement")
    func clipSpace() {
        // Figure space to pixels: 0.3 px per PSD px, the origin at (240, 400) of a 480 × 470 drawable.
        let map = RigAffine(a: 0.3, b: 0, c: 0, d: 0.3, tx: 240, ty: 400)
        let clip = FigureClipTransform(map, width: 480, height: 470)
        func near(_ a: SIMD2<Float>, _ b: SIMD2<Float>) -> Bool { abs(a.x - b.x) < 1e-5 && abs(a.y - b.y) < 1e-5 }
        #expect(near(clip.apply(SIMD2(-800, -4000.0 / 3)), SIMD2(-1, 1)))
        #expect(near(clip.apply(SIMD2(800, 700.0 / 3)), SIMD2(1, -1)))
        #expect(near(clip.apply(.zero), SIMD2(0, 1 - 800.0 / 470)))
        let none = FigureClipTransform(map, width: 0, height: 0)
        #expect(none.x == .zero && none.y == .zero)
    }

    @Test("the drawn pose as a mesh frame: every part placed by its one strip, in the pose's order; anything else is not one")
    func rigidPose() throws {
        let mesh = FigureMesh.standard
        let order: [FigurePart] = FigurePart.allCases.reversed()
        let pose = FigurePose(parts: order.map { part in
            let box = FigureRigArt.box(part)
            let strip = StripPose(source: RigRect(x: 0, y: 0, width: box.width, height: box.height),
                                  transform: RigAffine(a: 1, b: 0, c: 0, d: 1, tx: box.x - 859, ty: box.y - 1445))
            return PartPose(part: part, strips: [strip], attachment: part == .features ? "eyesHalf" : nil)
        })
        let frame = try #require(mesh.frame(rigid: pose))
        #expect(frame.items.map(\.part) == order)
        #expect(frame.items.first { $0.part == .features }?.attachment == "eyesHalf")
        for part in mesh.parts {
            let map = try #require(frame.items.first { $0.part == part.part }?.map)
            for v in part.vertices {
                let p = map.apply(x: Double(mesh.local[v].x), y: Double(mesh.local[v].y))
                #expect(frame.positions[v] == SIMD2<Float>(Float(p.x), Float(p.y)))
            }
        }
        #expect(frame.items.allSatisfy { $0.isDrawable && $0.layers == [mesh.parts[$0.meshPart].indices] })
        var split = pose
        split.parts[0].strips.append(split.parts[0].strips[0])
        #expect(mesh.frame(rigid: split) == nil, "two strips")
        var partial = pose
        partial.parts[2].strips[0].source.width -= 10
        #expect(mesh.frame(rigid: partial) == nil, "a strip short of its box")
        var collapsed = pose
        collapsed.parts[1].strips[0].transform.a = 0
        collapsed.parts[1].strips[0].transform.d = 0
        #expect(mesh.frame(rigid: collapsed)?.items[1].isDrawable == false)
    }

    @Test("the memory layout the shader reads: 16-byte vertices, a 24-byte clip transform")
    func layout() {
        #expect(MemoryLayout<FigureMeshVertex>.size == 16 && MemoryLayout<FigureMeshVertex>.stride == 16)
        #expect(MemoryLayout<FigureMeshVertex>.offset(of: \.uv) == 8)
        #expect(MemoryLayout<FigureClipTransform>.size == 24 && MemoryLayout<FigureClipTransform>.stride == 24)
        #expect(MemoryLayout<FigureClipTransform>.offset(of: \.y) == 8 && MemoryLayout<FigureClipTransform>.offset(of: \.t) == 16)
    }
}
