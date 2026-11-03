import Foundation

/// One vertex the GPU draws: a point of figure space (PSD px, y down) and where it samples its image (0…1 across the image,
/// y down). 16 bytes, laid out as the Metal shader's `FigureVertex` (`float2 position; float2 uv;`, SceneRendering's
/// `FigureMetalRenderer`).
public struct FigureMeshVertex: Sendable, Equatable {
    public var position: SIMD2<Float>
    public var uv: SIMD2<Float>

    public init(position: SIMD2<Float>, uv: SIMD2<Float>) {
        self.position = position
        self.uv = uv
    }
}

/// Figure space to the GPU's clip space for one drawable: clip = `x` · p.x + `y` · p.y + `t` (Metal's normalized device
/// coordinates: −1…1 across, +1 at the top). 24 bytes, laid out as the shader's `FigureClip` (`float2 x, y, t;`).
public struct FigureClipTransform: Sendable, Equatable {
    public var x: SIMD2<Float>
    public var y: SIMD2<Float>
    public var t: SIMD2<Float>

    public init(x: SIMD2<Float>, y: SIMD2<Float>, t: SIMD2<Float>) {
        self.x = x
        self.y = y
        self.t = t
    }

    /// `map` (figure space to a drawable's pixels, x right, y down) followed by the drawable's pixels to clip space, for a
    /// drawable `width` × `height` pixels: its top-left corner goes to (−1, +1), its bottom-right to (+1, −1).
    public init(_ map: RigAffine, width: Double, height: Double) {
        let sx: Double = width > 0 ? 2 / width : 0
        let sy: Double = height > 0 ? -2 / height : 0
        x = SIMD2<Float>(Float(sx * map.a), Float(sy * map.b))
        y = SIMD2<Float>(Float(sx * map.c), Float(sy * map.d))
        t = SIMD2<Float>(Float(sx * map.tx - 1), Float(sy * map.ty + 1))
    }

    /// Where a point of figure space lands in clip space.
    public func apply(_ p: SIMD2<Float>) -> SIMD2<Float> {
        x * p.x + y * p.y + t
    }
}

/// One draw call of a mesh frame: a part's triangles, or a quad of its own, sampling one image.
public struct FigureMeshDraw: Sendable, Equatable {
    public enum Primitive: Sendable, Equatable {
        /// Triangles from the mesh's index list, `FigureMesh.indices[range]` (a multiple of 6 from the start: every part's
        /// triangles start on a whole cell, so the byte offset of UInt16 indices is a multiple of 4, as Metal asks).
        case triangles(Range<Int>)
        /// Four vertices of the draw list from `firstVertex` (top-left, top-right, bottom-left, bottom-right), a triangle strip:
        /// an attachment drawn over a box of its own.
        case quad(firstVertex: Int)
        /// Vertices of the draw list, three a triangle: a rigid part that a version 5 deformation bends, drawn from its lattice.
        case vertices(Range<Int>)
    }

    public let part: FigurePart
    public let image: FigureMeshArt.Image
    public let primitive: Primitive

    public init(part: FigurePart, image: FigureMeshArt.Image, primitive: Primitive) {
        self.part = part
        self.image = image
        self.primitive = primitive
    }
}

/// The images a mesh frame is drawn with, as a renderer has them: each part's own image and each attachment's, with the rect it
/// covers in its part's space (SceneRendering's `FigurePartArt.imageRect(_:attachment:)`). Made once per art set; it turns every
/// frame (`FigureMeshFrame`) into the vertices and draw calls a GPU takes (`drawList`), so a renderer only uploads and encodes
/// (the GPU mesh plan, "Keep every decision in the pure draw list").
///
/// The decisions, the same as `WatercolorFigure`'s (SceneRendering's `FigureDrawing.draw`) for the same pose:
/// - the parts back to front in the frame's order (`FigureMeshFrame.items`, the clip's draw order included);
/// - a hidden part (`PartPose.hidden`) and one whose joints are not finite draw nothing; nor does a part with no image here (a
///   resource that did not load);
/// - a part showing an attachment draws that attachment's image when this table has it for that part, its own image otherwise;
/// - a bending part is its triangles (both of a folding part's layers in one call: with normal blending that is the same as
///   drawing them in turn), its vertices sampling the image it draws; a rigid part's own image is its one quad of the mesh; a
///   rigid part's attachment is a quad over the attachment's own rect, placed by the part's map (`FigureMeshFrame.Item.map`), as
///   the strips clip it; a rigid part that a version 5 deformation bends is its lattice (`FigureMesh.Lattice`, over the box and
///   past it, so an attachment's own rect is covered too), each corner where the frame put it, sampling the image it draws.
public struct FigureMeshArt: Sendable {
    /// What one draw samples.
    public enum Image: Hashable, Sendable {
        /// A part's own image.
        case part(FigurePart)
        /// An attachment's image, by key (`PartPose.attachmentKey`, `<part>@<attachment>`).
        case attachment(String)
    }

    /// An attachment's image: whose part it belongs to and the rect it covers in that part's space (PSD px).
    public struct Attachment: Sendable, Equatable {
        public let part: FigurePart
        public let rect: RigRect

        public init(part: FigurePart, rect: RigRect) {
            self.part = part
            self.rect = rect
        }
    }

    public let mesh: FigureMesh
    /// Each part's own image rect in part space; a part missing here has no image and is not drawn.
    public let parts: [FigurePart: RigRect]
    /// The attachments with an image, by key.
    public let attachments: [String: Attachment]
    /// Every mesh vertex's texture coordinates in its part's own image (zero for a part with no image).
    let ownUV: [SIMD2<Float>]
    /// A bending part's vertices' texture coordinates in an attachment's image (by key; from the part's first vertex on).
    let attachmentUV: [String: [SIMD2<Float>]]

    public init(mesh: FigureMesh = .standard, parts: [FigurePart: RigRect], attachments: [String: Attachment] = [:]) {
        self.mesh = mesh
        self.parts = parts
        self.attachments = attachments
        var own = [SIMD2<Float>](repeating: .zero, count: mesh.vertexCount)
        for part in mesh.parts {
            guard let rect = parts[part.part] else { continue }
            for v in part.vertices { own[v] = Self.uv(mesh.local[v], in: rect) }
        }
        ownUV = own
        var byKey: [String: [SIMD2<Float>]] = [:]
        for (key, attachment) in attachments {
            guard let part = mesh.parts.first(where: { $0.part == attachment.part }), part.bends else { continue }
            byKey[key] = part.vertices.map { Self.uv(mesh.local[$0], in: attachment.rect) }
        }
        attachmentUV = byKey
    }

    /// The most vertices one frame's draw list writes: the mesh's, then four for each part drawn as a quad of its own, or, for a
    /// deformed rigid part, three for each triangle of its lattice.
    public var vertexCapacity: Int {
        mesh.vertexCount + mesh.parts.reduce(0) { total, part in total + max(4, part.lattice?.indices.count ?? 0) }
    }

    /// A part-space point's texture coordinates in an image covering `rect` of that space.
    static func uv(_ local: SIMD2<Float>, in rect: RigRect) -> SIMD2<Float> {
        guard rect.width > 0, rect.height > 0 else { return .zero }
        return SIMD2<Float>(Float((Double(local.x) - rect.x) / rect.width), Float((Double(local.y) - rect.y) / rect.height))
    }

    /// The image an item draws and the rect it covers in the part's space, or nil when it draws nothing.
    func image(for item: FigureMeshFrame.Item) -> (image: Image, rect: RigRect)? {
        guard !item.isHidden, item.isDrawable else { return nil }
        if let key = item.attachmentKey, let attachment = attachments[key], attachment.part == item.part {
            return (.attachment(key), attachment.rect)
        }
        return parts[item.part].map { (.part(item.part), $0) }
    }

    /// Writes `frame`'s vertices into `vertices` (at least `vertexCapacity` long): every mesh vertex at its own index with the
    /// texture coordinates of the image its part draws, then the attachments' quads. Returns the draw calls, back to front.
    public func drawList(_ frame: FigureMeshFrame, into vertices: UnsafeMutableBufferPointer<FigureMeshVertex>) -> [FigureMeshDraw] {
        precondition(vertices.count >= vertexCapacity, "FigureMeshArt: the vertex buffer is too small")
        precondition(frame.positions.count == mesh.vertexCount, "FigureMeshArt: the frame is not of this mesh")
        for v in 0..<mesh.vertexCount {
            vertices[v] = FigureMeshVertex(position: frame.positions[v], uv: ownUV[v])
        }
        var next = mesh.vertexCount
        var draws: [FigureMeshDraw] = []
        draws.reserveCapacity(frame.items.count)
        for item in frame.items {
            guard let (image, rect) = image(for: item) else { continue }
            let part = mesh.parts[item.meshPart]
            if let corners = item.lattice, let lattice = part.lattice, corners.count == lattice.local.count {
                let first = next
                for index in lattice.indices {
                    let k = Int(index)
                    vertices[next] = FigureMeshVertex(position: corners[k], uv: Self.uv(lattice.local[k], in: rect))
                    next += 1
                }
                draws.append(FigureMeshDraw(part: item.part, image: image, primitive: .vertices(first..<next)))
            } else if part.bends {
                if case .attachment(let key) = image, let uv = attachmentUV[key] {
                    for (k, v) in part.vertices.enumerated() { vertices[v].uv = uv[k] }
                }
                let layers = item.layers.isEmpty ? [part.indices] : item.layers
                let range = (layers.map(\.lowerBound).min() ?? part.indices.lowerBound)..<(layers.map(\.upperBound).max() ?? part.indices.upperBound)
                draws.append(FigureMeshDraw(part: item.part, image: image, primitive: .triangles(range)))
            } else if case .attachment = image, let map = item.map {
                let corners: [(Double, Double, Float, Float)] = [
                    (rect.x, rect.y, 0, 0), (rect.x + rect.width, rect.y, 1, 0),
                    (rect.x, rect.y + rect.height, 0, 1), (rect.x + rect.width, rect.y + rect.height, 1, 1),
                ]
                for (k, corner) in corners.enumerated() {
                    let p = map.apply(x: corner.0, y: corner.1)
                    vertices[next + k] = FigureMeshVertex(position: SIMD2<Float>(Float(p.x), Float(p.y)), uv: SIMD2<Float>(corner.2, corner.3))
                }
                draws.append(FigureMeshDraw(part: item.part, image: image, primitive: .quad(firstVertex: next)))
                next += 4
            } else {
                draws.append(FigureMeshDraw(part: item.part, image: image, primitive: .triangles(part.indices)))
            }
        }
        return draws
    }

    /// `drawList(_:into:)` into an array of its own: the vertices written (the mesh's and the quads') and the draw calls.
    public func drawList(_ frame: FigureMeshFrame) -> (vertices: [FigureMeshVertex], draws: [FigureMeshDraw]) {
        var vertices = [FigureMeshVertex](repeating: FigureMeshVertex(position: .zero, uv: .zero), count: vertexCapacity)
        let draws = vertices.withUnsafeMutableBufferPointer { drawList(frame, into: $0) }
        let extra = draws.reduce(0) { count, draw in
            switch draw.primitive {
            case .quad: count + 4
            case .vertices(let range): count + range.count
            case .triangles: count
            }
        }
        vertices.removeLast(vertexCapacity - mesh.vertexCount - extra)
        return (vertices, draws)
    }
}

extension FigureMesh {
    /// A pose whose every part is one strip over its whole box (the PSD's drawn pose, SceneRendering's `RestPoseProvider`), as a
    /// mesh frame: each part's vertices placed by its strip's map, the parts in the pose's order with their attachments. Nil when a
    /// part has more or fewer strips, or a strip covers less than its part's box (only the strips can draw that).
    public func frame(rigid pose: FigurePose) -> FigureMeshFrame? {
        var positions = [SIMD2<Float>](repeating: .zero, count: vertexCount)
        var items: [FigureMeshFrame.Item] = []
        items.reserveCapacity(pose.parts.count)
        for partPose in pose.parts {
            guard partPose.strips.count == 1, let strip = partPose.strips.first,
                  let k = parts.firstIndex(where: { $0.part == partPose.part }) else { return nil }
            let part = parts[k]
            let source = strip.source
            guard source.x <= 1e-6, source.y <= 1e-6, source.x + source.width >= part.box.width - 1e-6,
                  source.y + source.height >= part.box.height - 1e-6 else { return nil }
            let map = strip.transform
            for v in part.vertices {
                let p = map.apply(x: Double(local[v].x), y: Double(local[v].y))
                positions[v] = SIMD2<Float>(Float(p.x), Float(p.y))
            }
            let drawable = [map.a, map.b, map.c, map.d, map.tx, map.ty].allSatisfy(\.isFinite) && abs(map.a * map.d - map.b * map.c) > 1e-12
            // `map` is set for every part here, the bending ones too: the whole part moves by it.
            items.append(FigureMeshFrame.Item(part: part.part, meshPart: k, attachment: partPose.attachment, map: map,
                                              layers: [part.indices], isDrawable: drawable))
        }
        return FigureMeshFrame(positions: positions, items: items)
    }
}
