import Foundation

/// The figure's 20 parts as fixed triangle meshes, for drawing the moving figure on the GPU (the GPU mesh plan,
/// docs/research/2026-11-01-gpu-mesh-and-pacing-plan.md, phase P1). Nothing in the app draws it yet: the strips
/// (`StripLayout`, `FigurePose`) stay what every renderer draws.
///
/// Each part is a grid over its PSD box, built once per art set. A bending part's cells are graded: finer where its bend zone is
/// narrow (`Cells.graded`: 7 px at the shoes' crease, which blends over about 22 px; 14 px along the thighs, shins and arms;
/// 22 px, the parts lab's cell, on the torso, the scarf's tail and the hair). A rigid part is one quad on its bone. Cells with no
/// paint within `trimMargin` are left out. The triangles never change; each frame moves only the vertices, through the same
/// `FigureSkin.deform` the strips are cut against, so there is no re-cut: the vertices are a continuous function of the joints.
/// Measured (the plan's M2; `tools/figure-rig/mesh-probe/run.sh accuracy`): at 240 Hz the graded mesh moves at most 0.11 PSD px
/// a step where the strips jump up to 10–11 px, and it stays within about 2 px of the continuous bend outside folds.
///
/// - **Vertices:** part by part in `FigureSkin.drawOrder` (`parts[k].vertices`), row by row within a part. `local` holds each
///   vertex's part-space point (PSD px from the part's top-left): a renderer takes texture coordinates from it for whichever
///   image it draws there (`textureCoordinates(imageRect:)`).
/// - **Triangles:** `indices`, three a triangle, into the whole vertex list (all fit `UInt16`). Each grid cell is two
///   triangles, the parts lab's `(a, b, c), (b, d, c)` (`lab/rig.js`, `buildMesh`), with a positive signed area in part space
///   (x right, y down) and in figure space unless the pose folds the paint over. Within a part they run along its bone as the
///   strips do (`StripLayout`: down the rows when the bone is drawn more upright than level, across the columns otherwise), so
///   where a fold makes a part overlap itself, the paint further along the bone is drawn on top, as in the strips' second layer.
/// - **A frame** (`FigureMeshFrame`): every vertex in figure space, and the draw list (the parts back to front with the
///   clip's draw order, attachments and folds), from the same skeleton, attachments and draw order as the frame's
///   `FigurePose`: `FigureRig.meshFrame()`, `FigureActionPlayer.meshFrame()`, `FigureActionStage.meshFrame()`.
///
/// Deterministic: the same art, cells and margin give the same mesh, bit for bit, and a frame depends on its pose alone.
public struct FigureMesh: Sendable {
    /// A part's cell size (PSD px) by kind, and the most cells a side.
    public struct Cells: Sendable, Equatable {
        /// The shoes (their crease at the ball blends over about 22 px).
        public var shoe: Double
        /// The thighs, shins, upper arms and forearms (the knee blends over about 77 px, the elbow over 38).
        public var limb: Double
        /// Every other bending part: the torso, the scarf's tail, the hair when it bends.
        public var other: Double
        /// The most cells along either side of a part.
        public var most: Int

        public init(shoe: Double, limb: Double, other: Double, most: Int) {
            self.shoe = shoe
            self.limb = limb
            self.other = other
            self.most = most
        }

        /// The plan's graded cells (`tools/figure-rig/mesh-probe`, `MeshProbe.cellSize`).
        public static let graded = Cells(shoe: 7, limb: 14, other: 22, most: 64)

        /// The same cell on every bending part; `uniform(22)` is the parts lab's grid (at most 28 cells a side).
        public static func uniform(_ side: Double, most: Int = 28) -> Cells {
            Cells(shoe: side, limb: side, other: side, most: most)
        }

        /// The cell size of `part` (PSD px).
        public func side(_ part: FigurePart) -> Double {
            switch part {
            case .shoeNear, .shoeFar: shoe
            case .thighNear, .thighFar, .shinNear, .shinFar, .upperArmNear, .upperArmFar, .forearmNear, .forearmFar: limb
            default: other
            }
        }
    }

    /// One part's mesh.
    public struct Part: Sendable {
        public let part: FigurePart
        /// The part's box in the PSD (px): part space's origin and size.
        public let box: RigRect
        /// The grid's cells across (x) and down (y); 1 × 1 for a rigid part.
        public let columns: Int
        public let rows: Int
        /// Whether the part bends (a grid skinned by `FigureSkin.deform`) or follows one bone (a quad).
        public let bends: Bool
        /// Its vertices in the frame's positions and in `local`.
        public let vertices: Range<Int>
        /// Its triangles' entries in `indices` (a multiple of 3 long), along the bone.
        public let indices: Range<Int>
        /// The bone a rigid part follows.
        let rigid: BoneID
        /// Where each row of cells along the bone starts in `indices` (ascending; the first is `indices.lowerBound`).
        let rowStarts: [Int]
        /// A cell's area in part space (PSD px²): twice each triangle's.
        let cellArea: Double
        /// Per grid cell (row by row), where its first triangle starts in `indices`, or -1 for a cell left out.
        let cellStarts: [Int32]
        /// A rigid part's lattice for frames whose version 5 deformation bends it; nil for a bending part.
        public let lattice: Lattice?

        /// The grid's cell size (PSD px).
        public var cellWidth: Double { box.width / Double(columns) }
        public var cellHeight: Double { box.height / Double(rows) }
        public var triangleCount: Int { indices.count / 3 }
    }

    /// A rigid part's lattice for a frame whose version 5 deformation (clips/FORMAT.md, "Deform (v5)") bends what is otherwise one
    /// quad: a grid over the part's box and `StripLayout.rigidReach` past it (the attachments' images reach up to 16 px past the
    /// box), every cell kept, each corner on the part's bone, as the strips' `StripLayout.rigidLattice` covers it. A frame that
    /// deforms the part places its corners (`FigureMeshFrame.Item.lattice`) and the part is drawn from it.
    public struct Lattice: Sendable {
        /// The corners' part-space points (PSD px from the part's top-left; outside the box by up to `StripLayout.rigidReach`).
        public let local: [SIMD2<Float>]
        /// Three a triangle, into `local`: each cell's `(a, b, c), (b, d, c)`, row by row.
        public let indices: [UInt16]
        /// The corners' rest points (lab space).
        let rest: [Vec2]

        init(_ part: FigurePart, box: RigRect, side: Double, most: Int) {
            let pad = StripLayout.rigidReach
            let width = box.width + 2 * pad, height = box.height + 2 * pad
            let nx = max(2, min(most, Int((width / side).rounded(.up)))), ny = max(2, min(most, Int((height / side).rounded(.up))))
            var local: [SIMD2<Float>] = [], rest: [Vec2] = [], indices: [UInt16] = []
            for j in 0...ny {
                for i in 0...nx {
                    let point = Vec2(x: -pad + width * Double(i) / Double(nx), y: -pad + height * Double(j) / Double(ny))
                    local.append(SIMD2<Float>(Float(point.x), Float(point.y)))
                    rest.append(StripLayout.rest(point, box: box))
                }
            }
            for j in 0..<ny {
                for i in 0..<nx {
                    let a = j * (nx + 1) + i, b = a + 1, c = a + nx + 1, d = c + 1
                    for v in [a, b, c, b, d, c] { indices.append(UInt16(v)) }
                }
            }
            self.local = local
            self.indices = indices
            self.rest = rest
        }
    }

    /// A strip squeezed under this share of its area splits its part's layer in `WatercolorFigure` (SceneRendering's
    /// `FigureDrawing.creaseArea`); a triangle under it marks where a mesh part folds (`FigureMeshFrame.Item.layers`).
    public static let creaseArea = 0.3
    /// How far (PSD px) past a cell paint may lie for the cell to be kept: one paint cell (`FigureRigArt.paintCell`), past the
    /// reach of the texture filter's tail (a texel of the bundled images is 2.7 PSD px).
    public static let defaultTrimMargin = 4.0

    /// The mesh every moving figure draws: graded cells, the hair bending (the action player's follow-through; with no hair
    /// rotation, as in the walk, its vertices follow the head as the walk's one hair strip does), empty cells trimmed.
    public static let standard = FigureMesh()

    public let cells: Cells
    public let hairBends: Bool
    /// nil: every cell of the grid is kept (the parts lab's mesh).
    public let trimMargin: Double?
    /// Back to front at rest (`FigureSkin.drawOrder`); a frame's draw list reorders them.
    public let parts: [Part]
    /// Every vertex's part-space point (PSD px from its part's top-left).
    public let local: [SIMD2<Float>]
    /// Three a triangle, into the vertex list.
    public let indices: [UInt16]
    /// Per vertex: its rest point (lab space) and its binding to bones and limb curve (a rigid part's are unused).
    let rest: [Vec2]
    let bindings: [FigureSkin.Binding]

    public var vertexCount: Int { local.count }
    public var triangleCount: Int { indices.count / 3 }

    /// `cells`: the cell sizes; `hairBends`: whether the hair is a grid (see `standard`) or one quad on the head; `trimMargin`:
    /// keep only cells with paint within this many PSD px (nil: every cell).
    public init(cells: Cells = .graded, hairBends: Bool = true, trimMargin: Double? = FigureMesh.defaultTrimMargin) {
        self.cells = cells
        self.hairBends = hairBends
        self.trimMargin = trimMargin
        var parts: [Part] = []
        var local: [SIMD2<Float>] = []
        var rest: [Vec2] = []
        var bindings: [FigureSkin.Binding] = []
        var indices: [UInt16] = []
        for part in FigureSkin.drawOrder {
            let box = FigureRigArt.box(part)
            let hair = hairBends && part == .hair
            let bends = FigureSkin.bends(part) || hair
            let firstVertex = local.count, firstIndex = indices.count
            let nx = bends ? max(2, min(cells.most, Int((box.width / cells.side(part)).rounded(.up)))) : 1
            let ny = bends ? max(2, min(cells.most, Int((box.height / cells.side(part)).rounded(.up)))) : 1
            let cellWidth = box.width / Double(nx), cellHeight = box.height / Double(ny)

            // The cells kept: all of a rigid part's one; a bending part's with paint within the margin.
            var kept = [Bool](repeating: true, count: nx * ny)
            if bends, let margin = trimMargin {
                let paint = StripLayout.PaintIndex(FigureRigArt.paint(part))
                for j in 0..<ny {
                    for i in 0..<nx {
                        let x0 = max(0, Double(i) * cellWidth - margin), y0 = max(0, Double(j) * cellHeight - margin)
                        let x1 = min(box.width, Double(i + 1) * cellWidth + margin), y1 = min(box.height, Double(j + 1) * cellHeight + margin)
                        kept[j * nx + i] = paint.anyPaint(RigRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0))
                    }
                }
            }

            // The vertices the kept cells use, numbered row by row.
            var used = [Bool](repeating: false, count: (nx + 1) * (ny + 1))
            for j in 0..<ny {
                for i in 0..<nx where kept[j * nx + i] {
                    for (di, dj) in [(0, 0), (1, 0), (0, 1), (1, 1)] { used[(j + dj) * (nx + 1) + i + di] = true }
                }
            }
            var number = [Int](repeating: -1, count: used.count)
            for j in 0...ny {
                for i in 0...nx where used[j * (nx + 1) + i] {
                    number[j * (nx + 1) + i] = local.count
                    let point = Vec2(x: box.width * Double(i) / Double(nx), y: box.height * Double(j) / Double(ny))
                    let restPoint = StripLayout.rest(point, box: box)
                    local.append(SIMD2<Float>(Float(point.x), Float(point.y)))
                    rest.append(restPoint)
                    if !bends {
                        var binding = FigureSkin.Binding()
                        binding.add(FigureSkin.rigidBone(part), 1)
                        bindings.append(binding)
                    } else {
                        bindings.append(hair ? FigureSkin.hairBinding(at: restPoint, .reference) : FigureSkin.binding(part, at: restPoint, .reference))
                    }
                }
            }

            // The triangles, cell by cell along the bone (as the strips are ordered), each row of cells along it in turn.
            let line = hair ? FigureSkin.hairAxis(.reference) : FigureSkin.restAxis(part, .reference)
            let alongRows = line.map { abs($0.to.y - $0.from.y) >= abs($0.to.x - $0.from.x) } ?? true
            var rowStarts: [Int] = []
            var cellStarts = [Int32](repeating: -1, count: nx * ny)
            for along in 0..<(alongRows ? ny : nx) {
                var started = false
                for across in 0..<(alongRows ? nx : ny) {
                    let (i, j) = alongRows ? (across, along) : (along, across)
                    guard kept[j * nx + i] else { continue }
                    if !started {
                        rowStarts.append(indices.count)
                        started = true
                    }
                    cellStarts[j * nx + i] = Int32(indices.count)
                    let a = number[j * (nx + 1) + i], b = number[j * (nx + 1) + i + 1]
                    let c = number[(j + 1) * (nx + 1) + i], d = number[(j + 1) * (nx + 1) + i + 1]
                    for v in [a, b, c, b, d, c] { indices.append(UInt16(v)) }
                }
            }
            precondition(local.count <= Int(UInt16.max) + 1, "FigureMesh: more vertices than UInt16 indices reach")
            let lattice: Lattice? = bends ? nil : Lattice(part, box: box, side: cells.other, most: cells.most)
            parts.append(Part(part: part, box: box, columns: nx, rows: ny, bends: bends, vertices: firstVertex..<local.count,
                              indices: firstIndex..<indices.count, rigid: FigureSkin.rigidBone(part), rowStarts: rowStarts,
                              cellArea: cellWidth * cellHeight, cellStarts: cellStarts, lattice: lattice))
        }
        self.parts = parts
        self.local = local
        self.indices = indices
        self.rest = rest
        self.bindings = bindings
    }

    /// Texture coordinates for every vertex: its part-space point within the rect its part's image covers in part space
    /// (SceneRendering's `FigurePartArt.imageRect(_:)`, a little larger than the box), 0…1 across the image, y down.
    public func textureCoordinates(imageRect: (FigurePart) -> RigRect) -> [SIMD2<Float>] {
        var out = [SIMD2<Float>](repeating: .zero, count: vertexCount)
        for part in parts {
            let rect = imageRect(part.part)
            for v in part.vertices {
                out[v] = SIMD2<Float>(Float((Double(local[v].x) - rect.x) / rect.width), Float((Double(local[v].y) - rect.y) / rect.height))
            }
        }
        return out
    }

    /// The triangle holding a part-space point (PSD px) of `parts[part]`: its three vertices and their weights, or nil outside
    /// the kept cells. A point on a cell's diagonal or edge goes to either neighbour (they agree there).
    func locate(part k: Int, _ point: Vec2) -> (Int, Int, Int, Double, Double, Double)? {
        let part = parts[k]
        let u = point.x / part.cellWidth, v = point.y / part.cellHeight
        guard u >= 0, v >= 0, u <= Double(part.columns), v <= Double(part.rows) else { return nil }
        let i = min(part.columns - 1, Int(u.rounded(.down))), j = min(part.rows - 1, Int(v.rounded(.down)))
        let start = Int(part.cellStarts[j * part.columns + i])
        guard start >= 0 else { return nil }
        let fu = u - Double(i), fv = v - Double(j)
        // The cell's triangles: (a, b, c) then (b, d, c).
        let a = Int(indices[start]), b = Int(indices[start + 1]), c = Int(indices[start + 2]), d = Int(indices[start + 4])
        if fu + fv <= 1 { return (a, b, c, 1 - fu - fv, fu, fv) }
        return (d, c, b, fu + fv - 1, 1 - fu, 1 - fv)
    }

    // MARK: - One frame

    /// What placing a part this frame found.
    struct Placed {
        /// A rigid part's map (part space to figure space, the offset included).
        var map: RigAffine?
        var isDrawable = true
        /// Where a folding part's second layer starts in `indices`.
        var crease: Int?
        /// A deformed rigid part's lattice corners (figure space).
        var lattice: [SIMD2<Float>]?
    }

    /// Every vertex in figure space (PSD px, y down) for `skin`, moved by `offset`, written to `out` (`vertexCount` entries);
    /// per part (in `parts` order) its map, whether it can be drawn and where it folds. With a version 5 `deformation`, each
    /// vertex of a part it deforms is first displaced in its rest pose and then skinned with its own weights (the strips'
    /// `StripLayout.pose(_:deformation:)` against the same function, `FigureSkin.deform(_:_:displacedBy:)`); a deformed rigid
    /// part is placed on its lattice. Without one, every vertex is placed as before, bit for bit.
    func place(
        _ skin: FigureSkin, offset: Vec2 = .zero, deformation: FigureDeformation? = nil, into out: UnsafeMutableBufferPointer<SIMD2<Float>>
    ) -> [Placed] {
        precondition(out.count >= vertexCount, "FigureMesh: the position buffer is too small")
        var toFigure = skin.joints.toFigure
        toFigure.tx += offset.x
        toFigure.ty += offset.y
        var result: [Placed] = []
        result.reserveCapacity(parts.count)
        for part in parts {
            var placed = Placed()
            let terms: [DeformTerm]? = deformation?.parts[part.part].flatMap { $0.isEmpty ? nil : $0 }
            if part.bends {
                var finite = true
                for v in part.vertices {
                    let skinned: Vec2
                    if let terms {
                        skinned = skin.deform(rest[v], bindings[v], displacedBy: FigureDeformation.displacement(terms, at: rest[v]))
                    } else {
                        skinned = skin.deform(rest[v], bindings[v])
                    }
                    let p = toFigure.apply(skinned)
                    finite = finite && p.x.isFinite && p.y.isFinite
                    out[v] = SIMD2<Float>(Float(p.x), Float(p.y))
                }
                placed.isDrawable = finite
                if finite { placed.crease = crease(part, out) }
            } else {
                let map = StripLayout.partToRest(part.box).then(skin.bone(part.rigid)).then(toFigure)
                for v in part.vertices {
                    let p = map.apply(Vec2(x: Double(local[v].x), y: Double(local[v].y)))
                    out[v] = SIMD2<Float>(Float(p.x), Float(p.y))
                }
                placed.map = map
                placed.isDrawable = [map.a, map.b, map.c, map.d, map.tx, map.ty].allSatisfy(\.isFinite)
                if let terms, let lattice = part.lattice {
                    var binding = FigureSkin.Binding()
                    binding.add(part.rigid, 1)
                    let corners: [SIMD2<Float>] = lattice.rest.map { r in
                        let p = toFigure.apply(skin.deform(r, binding, displacedBy: FigureDeformation.displacement(terms, at: r)))
                        return SIMD2<Float>(Float(p.x), Float(p.y))
                    }
                    placed.lattice = corners
                    placed.isDrawable = placed.isDrawable && corners.allSatisfy { $0.x.isFinite && $0.y.isFinite }
                }
            }
            result.append(placed)
        }
        return result
    }

    /// The start of the row of cells (along the bone) holding the part's first triangle squeezed under `creaseArea`, unless
    /// that is the first row: where the strips' two layers would meet (`WatercolorFigure`'s `joinedLayers`).
    private func crease(_ part: Part, _ out: UnsafeMutableBufferPointer<SIMD2<Float>>) -> Int? {
        let limit = Self.creaseArea * part.cellArea   // twice a triangle's area at the threshold
        var t = part.indices.lowerBound
        while t < part.indices.upperBound {
            let a = out[Int(indices[t])], b = out[Int(indices[t + 1])], c = out[Int(indices[t + 2])]
            let ab = b - a, ac = c - a
            if Double(ab.x) * Double(ac.y) - Double(ab.y) * Double(ac.x) < limit {
                let row = part.rowStarts.lastIndex { $0 <= t } ?? 0
                return row > 0 ? part.rowStarts[row] : nil
            }
            t += 3
        }
        return nil
    }

    /// One frame: `skin`'s vertices moved by `offset`, the parts with `attachments` (a part's file name to an attachment name),
    /// in `order` (a clip's draw order; nil, the rig's), deformed by a version 5 `deformation` (nil: none).
    func frame(_ skin: FigureSkin, attachments: [String: String] = [:], order: FigureClip.DrawOrder? = nil,
               offset: Vec2 = .zero, deformation: FigureDeformation? = nil) -> FigureMeshFrame {
        var positions = [SIMD2<Float>](repeating: .zero, count: vertexCount)
        let placed = positions.withUnsafeMutableBufferPointer { place(skin, offset: offset, deformation: deformation, into: $0) }
        var items: [FigureMeshFrame.Item] = parts.indices.map { k in
            let part = parts[k]
            let layers = placed[k].crease.map { [part.indices.lowerBound..<$0, $0..<part.indices.upperBound] } ?? [part.indices]
            return FigureMeshFrame.Item(part: part.part, meshPart: k, attachment: attachments[part.part.rawValue], map: placed[k].map,
                                        layers: layers, isDrawable: placed[k].isDrawable, lattice: placed[k].lattice)
        }
        if let order {
            let names = ArtSet.order(items.map(\.part.rawValue), order.moves)
            items = names.compactMap { name in items.first { $0.part.rawValue == name } }
        }
        return FigureMeshFrame(positions: positions, items: items)
    }
}

/// One frame of the figure as meshes (`FigureMesh`): every vertex in figure space and the parts to draw, back to front. Figure
/// space is `FigurePose`'s: PSD px, origin at the ground point under the figure's hip (the action stage: under where its root
/// is placed), x the way the figure faces, y down.
public struct FigureMeshFrame: Sendable, Equatable {
    /// One part to draw.
    public struct Item: Sendable, Equatable {
        public let part: FigurePart
        /// The part's mesh: `FigureMesh.parts[meshPart]`.
        public let meshPart: Int
        /// The art to draw, as `PartPose.attachment`: nil, the part's own image; `PartPose.hidden`, nothing; another name, that
        /// attachment's image.
        public var attachment: String?
        /// A rigid part's map from part space to figure space (what its one strip's transform is): an attachment whose image
        /// has a box of its own is drawn as a quad over that box with it. nil for a bending part.
        public var map: RigAffine?
        /// Its triangles in `FigureMesh.indices`, in draw order: one range, or two where the part folds this frame (a triangle
        /// squeezed under `FigureMesh.creaseArea`), split where the strips would split their layers. Drawn with normal
        /// ("over") blending, two ranges in turn are the same as one; the split is there for a renderer that composites a
        /// part's layers on their own, as `WatercolorFigure` does.
        public var layers: [Range<Int>]
        /// False when a joint is not finite: a vertex is not, and the part is not drawn (the strips skip such a strip).
        public var isDrawable: Bool
        /// A rigid part that a version 5 deformation bends this frame: its lattice's corners in figure space
        /// (`FigureMesh.Part.lattice`, the same order), drawn instead of its quad. nil otherwise.
        public var lattice: [SIMD2<Float>]? = nil

        /// Whether the part is hidden this frame.
        public var isHidden: Bool { attachment == PartPose.hidden }
        /// Whether the part folds over itself this frame.
        public var folds: Bool { layers.count > 1 }
        /// The attachment's art key (`<part>@<attachment>`), as `PartPose.attachmentKey`.
        public var attachmentKey: String? {
            guard let attachment, attachment != PartPose.hidden, !attachment.isEmpty else { return nil }
            return PartPose.attachmentKey(part, attachment)
        }
    }

    /// Every vertex of the mesh (`FigureMesh.vertexCount`), figure space, PSD px.
    public var positions: [SIMD2<Float>]
    /// The parts back to front, each once.
    public var items: [Item]

    public init(positions: [SIMD2<Float>], items: [Item]) {
        self.positions = positions
        self.items = items
    }
}

extension FigureRig {
    /// The current frame as mesh vertices: what `pose()` draws in strips.
    public func meshFrame(_ mesh: FigureMesh = .standard) -> FigureMeshFrame {
        mesh.frame(FigureSkin(joints: skeleton(), flex: parameters.flex, skeleton: body.skeleton))
    }

    /// `frame` (two walks blended) as mesh vertices: what `pose(_:)` draws in strips.
    public func meshFrame(_ frame: FigureRigFrame, mesh: FigureMesh = .standard) -> FigureMeshFrame {
        mesh.frame(FigureSkin(joints: frame.joints, flex: frame.flex, skeleton: frame.body.skeleton))
    }
}

extension FigureRigFrame {
    /// The skeleton as mesh vertices: what `pose(stripTolerance:)` draws in strips (every part its own art, the rig's order; a
    /// posture change's blend).
    public func meshFrame(_ mesh: FigureMesh = .standard) -> FigureMeshFrame {
        mesh.frame(FigureSkin(joints: joints, flex: flex, skeleton: body.skeleton))
    }
}

extension FigureActionPlayer {
    /// The figure now as mesh vertices: what `pose()` draws in strips (the same skeleton, attachments and draw order).
    public func meshFrame(_ mesh: FigureMesh = .standard) -> FigureMeshFrame {
        Self.meshFrame(interpolated(), flex: parameters.flex, mesh: mesh, skeleton: skeleton)
    }

    /// The hand-over to `rig`'s walk as mesh vertices: what `pose(handingOverTo:weight:)` draws in strips.
    public func meshFrame(handingOverTo rig: FigureRig, weight: Double, mesh: FigureMesh = .standard) -> FigureMeshFrame {
        let (frame, flex) = handOver(to: rig, weight: weight)
        return Self.meshFrame(frame, flex: flex, mesh: mesh, skeleton: skeleton)
    }

    /// A frame as mesh vertices, as `pose(_:flex:layout:)` draws it in strips (its version 5 deformation included).
    static func meshFrame(_ frame: PlayerFrame, flex: Double, mesh: FigureMesh, offset: Vec2 = .zero, skeleton: RigSkeleton) -> FigureMeshFrame {
        let skin = FigureSkin(joints: frame.joints, flex: flex, hairRotation: frame.hairRotation, tuftRotation: frame.tuftRotation,
                              skeleton: skeleton)
        return mesh.frame(skin, attachments: frame.attachments(.firstPSD), order: frame.drawOrder, offset: offset,
                          deformation: FigureDeformation(frame.deform))
    }
}

extension FigureActionStage {
    /// The figure at the latest time as mesh vertices, placed on the ground as `pose()` places its strips.
    public func meshFrame(_ mesh: FigureMesh = .standard) -> FigureMeshFrame {
        withEngineNow { (p: FigureActionPlayer) -> FigureMeshFrame in
            let at: (x: Double, y: Double) = FigureGround.point(along: offset(of: p), slopeDegrees: p.slopeDegrees)
            return FigureActionPlayer.meshFrame(p.interpolated(), flex: p.parameters.flex, mesh: mesh, offset: Vec2(x: at.x, y: at.y),
                                                skeleton: p.skeleton)
        }
    }
}
