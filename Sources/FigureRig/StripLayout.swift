import Foundation
import Synchronization

/// How the parts are cut into strips, and how a frame's strips are placed.
///
/// A rigid part (hands, neck, the head's four parts, the scarf's collar) is one strip that follows its bone.
///
/// A bending part (thighs, shins, upper arms, forearms, the torso's waist, the shoes at the ball and the scarf's tail) is
/// cut into square tiles in part space, laid along its rest bone: the bone runs down the tiles' rows when the part is drawn
/// more upright than level, across their columns otherwise. Source rects are axis-aligned in part space and the legs are
/// drawn at 35–45°, so a straight cut crosses a bending knee obliquely, and one affine map per long band cannot follow it:
/// the lab's deformation bends such a line by up to 35 px. Small tiles can, and only near a bend are small tiles needed. So
/// each frame starts from tiles of `unit × 2^levels` px (128) and splits a tile into four while its map would stray from the
/// lab's deformation by more than `tolerance` px, down to `unit` px (8). A straight stretch of limb stays in large tiles; a
/// fully bent knee gets 8–16 px tiles. The same joints always give the same tiles, so the result is deterministic.
///
/// A tile's map is the affine map closest (least squares) to the deformation at its four corners. It misses each corner by
/// a quarter of the tile's twist (how far the mapped corners are from a parallelogram), so two neighbours can disagree by
/// half of it; a tile also splits while that half exceeds `overlap` as the tile draws it (scaled by its least stretch, where
/// a bend compresses the paint). Each source rect reaches `overlap` px past its tile, so neighbours overlap and no gap opens;
/// a smallest tile that would still leave a sliver reaches further. Where the lab's deformation itself folds over (the
/// shoe's crease at a 60° push-off, the back of a fully bent knee) nothing is widened: the lab's triangles invert there too.
/// The map is a smooth function of the corners, so the strips move smoothly from frame to frame; a split changes the picture
/// by less than the tolerance.
///
/// **The shoes' crease** (4 November 2026, docs/research/2026-11-04-shoe-specks.md). A shoe blends its foot and toe bones over
/// about 22 px at the ball (`FigureSkin.binding`). At push-off the toe bends up to 60° against the foot, so across that band the
/// deformation turns by about h/22 per px (h: the height above the ball, up to 50 px on the instep): the instep folds over
/// itself. A tile's map reaches past the tile by its margin and by the renderer's seam overlap (0.5 pt, more in part space
/// the more the map squeezes the tile), and across the fold that reach carries the instep's paint off the shoe: the 7–15 stray
/// pixels a walk showed at each push-off. So in a frame where a shoe creases (a tile's map keeps under `StripPose.creaseArea` of
/// its area, `PartPose.creases`), the shoe is cut again with tiles down to `creaseUnit` px, and its tiles reach past their sides
/// only as far as their seams need: half their twist (at least `creaseReach` unless the crease squeezes them), the tiles the fold
/// turns over (under `foldArea`) not at all, and those come first in the crease's layer, so that their unpainted corners replace
/// nothing. The renderer then draws the shoe without its seam overlap. Every other frame, and every other part, is cut as
/// before, bit for bit.
///
/// **The limbs' folds** (9 November 2026, the run cycle and the ground seat). A thigh, shin, upper arm or forearm bent far past
/// the walk's knee (the run's knee at 110–120° in mid-swing, the seated knees, hips and elbows) folds over itself the same way at
/// the joint: tiles there turn over (their maps mirror the paint) or stretch several times. Reaching past its tile across the
/// fold, a strip there carried paint off the limb (a frayed dark spike at the knee's front, specks on the sleeve) and its
/// unpainted margin over its neighbours' paint, which it replaces in the layer (holes up to some 180 px in a seated thigh). So a
/// frame where a limb's tile turns over (`StripPose.turnArea`, `PartPose.creases`) is cut and drawn as a creasing shoe's: tiles
/// down to `creaseUnit`, reaching only as far as their seams need and at most `foldReach`, the turned-over ones first in the
/// fold's layer, no seam overlap. The walk's limbs never turn a tile over (its knee squeezes the back of the thigh to 5 % of its
/// area at most), so the walk, the stand and the stretch are cut as before, bit for bit (`LimbFoldTests`).
///
/// Measured over a settled cycle of seven walks (`StripTests`): about 270 strips a pose (262 before the shoes' crease cut; the
/// normal walk, set C: 190–295), within 3.7 px of the lab's deformation (its own 22-px mesh strays up to 5 px from it), no seam
/// left open.
struct StripLayout: Sendable {
    /// The smallest tile's side (px), and how many times the largest may split (the largest is `unit × 2^levels`).
    static let unit = 8.0
    static let defaultLevels = 4
    /// The shoes' lattice step (px): the smallest tile of a frame where a shoe creases. Their tiles are cut at `unit` in every
    /// other frame, and the largest stays `unit × 2^levels`.
    static let creaseUnit = 4.0
    /// How far (px) a tile of a creasing shoe reaches past its sides at least (more where its twist needs it to meet its
    /// neighbours), unless the crease squeezes it under `StripPose.creaseArea`.
    static let creaseReach = 1.0
    /// How far (px) a tile of a folding limb reaches past its sides at most (`foldsAtJoint`): reaching further across a fold, a
    /// tile carries paint off the limb, or its unpainted margin over the paint.
    static let foldReach = 2.0
    /// The default split tolerance (px).
    static let defaultTolerance = 2.0
    /// The least overlap (px) a tile's source reaches past its sides.
    static let minimumOverlap = 2.0
    /// A tile whose map keeps less than this share of its area (or mirrors it) lies in a fold of the deformation.
    static let foldArea = 0.1

    /// "Is any of this rect painted": prefix sums over the part's painted cells.
    struct PaintIndex: Sendable {
        private let columns: Int
        private let rows: Int
        private let sums: [Int32]
        /// Every rect counts as painted (a rigid part's lattice for a version 5 deformation, which also holds attachments
        /// whose images reach past the part's own paint).
        private var everywhere = false

        /// Paint everywhere.
        static let everywhere: PaintIndex = {
            var index = PaintIndex(PaintMask(columns: 0, rows: 0, hex: ""))
            index.everywhere = true
            return index
        }()

        init(_ mask: PaintMask) {
            columns = mask.columns
            rows = mask.rows
            var sums = [Int32](repeating: 0, count: (columns + 1) * (rows + 1))
            for r in 0..<rows {
                for c in 0..<columns {
                    let here: Int32 = mask.isPainted(column: c, row: r) ? 1 : 0
                    sums[(r + 1) * (columns + 1) + c + 1] = here + sums[r * (columns + 1) + c + 1]
                        + sums[(r + 1) * (columns + 1) + c] - sums[r * (columns + 1) + c]
                }
            }
            self.sums = sums
        }

        /// Whether a painted cell meets the part-space rect.
        func anyPaint(_ rect: RigRect) -> Bool {
            if everywhere { return rect.width > 0 && rect.height > 0 }
            let cell = FigureRigArt.paintCell
            let c0 = max(0, Int((rect.x / cell).rounded(.down))), c1 = min(columns, Int(((rect.x + rect.width) / cell).rounded(.up)))
            let r0 = max(0, Int((rect.y / cell).rounded(.down))), r1 = min(rows, Int(((rect.y + rect.height) / cell).rounded(.up)))
            guard c0 < c1, r0 < r1 else { return false }
            let w = columns + 1
            return sums[r1 * w + c1] - sums[r0 * w + c1] - sums[r1 * w + c0] + sums[r0 * w + c0] > 0
        }
    }

    /// A lattice's corners: each one's rest point (lab space) and its binding to bones and curve.
    ///
    /// A pose reads a few hundred of a body's sixty thousand, which weigh 8 MB. A figure that moves asks frame after frame, so all of
    /// them are worked out when it first does, once, and kept (`all`). A still (`StripLayout.keepsCorners` false) works out the ones
    /// it reads and keeps none. The widget draws stills alone, and the system ends a widget at some 30 MB: until 28 December 2026
    /// every body it had drawn a pool of shadow under had cost it 15.
    final class Corners: Sendable {
        /// Every corner of a lattice, in its order.
        final class Table: Sendable {
            let restPoints: [Vec2]
            let bindings: [FigureSkin.Binding]

            fileprivate init(count: Int, _ work: (Int) -> (rest: Vec2, binding: FigureSkin.Binding)) {
                var restPoints: [Vec2] = []
                var bindings: [FigureSkin.Binding] = []
                restPoints.reserveCapacity(count)
                bindings.reserveCapacity(count)
                for index in 0..<count {
                    let corner = work(index)
                    restPoints.append(corner.rest)
                    bindings.append(corner.binding)
                }
                self.restPoints = restPoints
                self.bindings = bindings
            }
        }

        private let count: Int
        private let work: @Sendable (Int) -> (rest: Vec2, binding: FigureSkin.Binding)
        private let table = Mutex<Table?>(nil)

        init(count: Int, _ work: @escaping @Sendable (Int) -> (rest: Vec2, binding: FigureSkin.Binding)) {
            self.count = count
            self.work = work
        }

        /// The corner at `index`, worked out now.
        func corner(_ index: Int) -> (rest: Vec2, binding: FigureSkin.Binding) { work(index) }

        /// All of them, worked out the first time and kept.
        var all: Table {
            table.withLock { known in
                if let known { return known }
                let made = Table(count: count, work)
                known = made
                return made
            }
        }

        /// Whether they are all worked out and kept.
        var areKept: Bool { table.withLock { $0 != nil } }
    }

    /// What a lattice lays out: one of the first PSD's parts, or (rig v2) one image of a step 2 slot, `slot` or
    /// `slot.attachment`.
    enum Piece: Sendable, Equatable {
        case part(FigurePart)
        case slotImage(FigureSlot, String)
    }

    /// A part's tile lattice: corner (i, j) sits `i` units along the bone and `j` across from `origin`. A rigid part has none.
    struct Part: Sendable {
        let piece: Piece
        /// The bone a rigid part follows.
        let rigid: BoneID
        let box: RigRect
        let axis: PaintAxis
        /// The lattice's size in units: along the bone and across it.
        let along: Int
        let across: Int
        /// The largest tiles that hold paint.
        let roots: [Leaf]
        let paint: PaintIndex?
        let origin: Vec2
        /// Its corners (index `i × (across + 1) + j`); nil for a rigid part.
        let corners: Corners?
        /// The part-space rect a tile's source may cover: nil, the image's box (a rigid part's lattice for a deformation reaches
        /// `rigidReach` past it).
        var bounds: RigRect? = nil
        /// The lattice step (px): `StripLayout.unit`, or `creaseUnit` for a shoe or a limb.
        var unit = StripLayout.unit
        /// A shoe bending at the ball: its frames that crease are cut again finer and meet without reach (`StripLayout`).
        var creases = false
        /// A limb bending at its joint: its frames that turn a tile over are cut again finer and meet without reach (`StripLayout`,
        /// "The limbs' folds").
        var folds = false

        var bends: Bool { paint != nil }
        var cornerCount: Int { (along + 1) * (across + 1) }
        /// The first PSD's part it lays out, or nil for a step 2 image.
        var part: FigurePart? { if case .part(let p) = piece { p } else { nil } }
        /// The smallest tile (lattice units) of an ordinary frame: `StripLayout.unit` px.
        var smallest: Int { max(1, Int((StripLayout.unit / unit).rounded())) }

        /// The part-space point of lattice corner (i, j).
        func point(_ i: Int, _ j: Int) -> Vec2 {
            let a = Double(i) * unit, c = Double(j) * unit
            return axis == .rows ? Vec2(x: origin.x + c, y: origin.y + a) : Vec2(x: origin.x + a, y: origin.y + c)
        }

        /// The part-space rect of the tile at (i, j) spanning `size` units, reaching `margin` px past it, inside the image.
        func rect(_ i: Int, _ j: Int, _ size: Int, margin: Double) -> RigRect {
            let p0 = point(i, j), p1 = point(i + size, j + size)
            let b = bounds ?? RigRect(x: 0, y: 0, width: box.width, height: box.height)
            let x0 = max(b.x, min(p0.x, p1.x) - margin), x1 = min(b.x + b.width, max(p0.x, p1.x) + margin)
            let y0 = max(b.y, min(p0.y, p1.y) - margin), y1 = min(b.y + b.height, max(p0.y, p1.y) + margin)
            return RigRect(x: x0, y: y0, width: max(0, x1 - x0), height: max(0, y1 - y0))
        }
    }

    /// A tile: its low corner and size in lattice units.
    struct Leaf: Sendable, Equatable {
        let i: Int
        let j: Int
        let size: Int
        /// How far (px) the tile's source reaches past it: the layout's overlap, or more for a smallest tile that would
        /// otherwise leave a sliver (a sharp crease, like a shoe's at push-off).
        var margin = 0.0
    }

    let tolerance: Double
    /// How far (px) each tile's source rect reaches past its sides: `minimumOverlap`, or the tolerance when larger, so a
    /// coarser layout still leaves no gap.
    let overlap: Double
    let levels: Int
    /// The hair bends with the action player's follow-through (the lab's `hairMesh`): tiles blending the head and the hair
    /// bone, in a frame where the hair turns against the head (`FigureSkin.hairTurns`; since 9 November 2026 only when a clip
    /// asks for it). Otherwise, and in the walk, it is one rigid strip on the head.
    let hairBends: Bool
    /// The first PSD's parts (the reference figure); empty for a body drawn in its own slots.
    let parts: [Part]
    /// A body drawn in its own step 2 slots (`FigureBody`, not the reference): its slots' lattices, which `pose(_:)` places
    /// instead of `parts`; nil for the reference.
    let bodySlots: [SlotSkin.Slot]?
    /// Whether every corner of its lattices is worked out at the first frame and kept (`Corners`): a figure that moves. False for a
    /// still, which cuts one frame. The strips are the same, bit for bit.
    let keepsCorners: Bool
    /// Tiles to place instead of cutting afresh (`placing(_:)`): the bending first-PSD parts it holds are placed from them; nil,
    /// every part is cut for its frame.
    var given: FigureTiling?

    /// `tolerance`: how far (px) a tile's map may stray from the lab's deformation before the tile splits (at least 0.25);
    /// `levels`: how many times the largest tile may split; `hairBends`, `keepsCorners`: see the properties; `body`: whose art it cuts
    /// (the reference's 20 parts, or another body's slots).
    init(tolerance: Double = StripLayout.defaultTolerance, levels: Int = StripLayout.defaultLevels, hairBends: Bool = false,
         keepsCorners: Bool = true, body: FigureBody = .reference) {
        self.tolerance = max(0.25, tolerance)
        overlap = max(Self.minimumOverlap, self.tolerance)
        self.levels = max(0, levels)
        self.hairBends = hairBends
        self.keepsCorners = keepsCorners
        if let lattices = body.slots {
            parts = []
            if self.levels == Self.defaultLevels {
                bodySlots = hairBends ? lattices.bendingHair : lattices.rigidHair
            } else {
                bodySlots = SlotSkin.layOut(levels: self.levels, hairBends: hairBends, art: body.art, skeleton: body.skeleton)
            }
        } else if self.levels == Self.defaultLevels {
            parts = hairBends ? Self.defaultPartsBendingHair : Self.defaultParts
            bodySlots = nil
        } else {
            parts = Self.layOut(levels: self.levels, hairBends: hairBends)
            bodySlots = nil
        }
    }

    /// Whether it cuts a body drawn in its own slots.
    var drawsSlots: Bool { bodySlots != nil }

    /// The lattices depend only on the art, the levels and the hair; the reference's default ones are built once (another
    /// body's, with the body: `FigureBody.slots`). Only the hair's own differ where it bends, so the two sets share the others.
    private static let defaultParts = layOut(levels: defaultLevels, hairBends: false)
    private static let defaultPartsBendingHair = defaultParts.map {
        $0.part == .hair ? layOut(FigurePart.hair, levels: defaultLevels, hairBends: true) : $0
    }

    private static func layOut(levels: Int, hairBends: Bool) -> [Part] {
        FigureSkin.drawOrder.map { layOut($0, levels: levels, hairBends: hairBends) }
    }

    /// A part-space point (PSD px from the part's top-left) in lab space.
    static func rest(_ part: Vec2, box: RigRect) -> Vec2 { RigSkeleton.rest(Vec2(x: box.x + part.x, y: box.y + part.y)) }

    /// Part space to lab space, as a map.
    static func partToRest(_ box: RigRect) -> RigAffine {
        let u = RigSkeleton.unit
        return RigAffine(a: 1 / u, b: 0, c: 0, d: -1 / u, tx: box.x / u, ty: -box.y / u)
    }

    /// One of the first PSD's parts, on the reference's skeleton (only the reference is drawn in them).
    private static func layOut(_ part: FigurePart, levels: Int, hairBends: Bool) -> Part {
        let hair = hairBends && part == .hair, K = RigSkeleton.reference
        let bone = FigureSkin.bends(part) || hair ? (hair ? FigureSkin.hairAxis(K) : FigureSkin.restAxis(part, K)) : nil
        return layOut(.part(part), rigid: FigureSkin.rigidBone(part), box: FigureRigArt.box(part), axis: bone, levels: levels,
                      mask: { FigureRigArt.paint(part) },
                      binding: { hair ? FigureSkin.hairBinding(at: $0, K) : FigureSkin.binding(part, at: $0, K) })
    }

    /// A lattice: one strip on `rigid` without a bending `bone` (PSD px, the line the tiles are laid along); else tiles over
    /// the painted cells of `mask`, each corner bound by `binding`.
    static func layOut(_ piece: Piece, rigid: BoneID, box: RigRect, axis bone: (from: Vec2, to: Vec2)?, levels: Int,
                       mask paintMask: () -> PaintMask, binding: @escaping @Sendable (Vec2) -> FigureSkin.Binding) -> Part {
        guard let bone else {
            return Part(piece: piece, rigid: rigid, box: box, axis: .rows, along: 0, across: 0, roots: [], paint: nil, origin: .zero,
                        corners: nil)
        }
        let direction = bone.to - bone.from
        let axis: PaintAxis = abs(direction.y) >= abs(direction.x) ? .rows : .columns
        let mask = paintMask()
        let cell = FigureRigArt.paintCell
        let alongCells = mask.extent(along: axis)!, acrossCells = mask.extent(across: axis, alongCells: alongCells)!
        let alongFirst = Double(alongCells.lowerBound) * cell, alongLast = Double(alongCells.upperBound + 1) * cell
        let acrossFirst = Double(acrossCells.lowerBound) * cell, acrossLast = Double(acrossCells.upperBound + 1) * cell
        // A shoe's and a limb's lattice steps `creaseUnit` px, one level deeper, so that its largest tile is the same.
        let creases = Self.creasesAtBall(rigid)
        let folds = Self.foldsAtJoint(rigid)
        let step = creases || folds ? creaseUnit : unit
        let deeper = Int((unit / step).rounded()).trailingZeroBitCount
        let base = 1 << (levels + deeper), baseSide = step * Double(base)
        let along = base * Int(((alongLast - alongFirst) / baseSide).rounded(.up))
        let across = base * Int(((acrossLast - acrossFirst) / baseSide).rounded(.up))
        let origin = axis == .rows ? Vec2(x: acrossFirst, y: alongFirst) : Vec2(x: alongFirst, y: acrossFirst)
        let paint = PaintIndex(mask)
        let grid = Part(piece: piece, rigid: rigid, box: box, axis: axis, along: along, across: across, roots: [], paint: paint,
                        origin: origin, corners: nil, unit: step, creases: creases, folds: folds)
        var roots: [Leaf] = []
        for i in stride(from: 0, to: along, by: base) {
            for j in stride(from: 0, to: across, by: base) where paint.anyPaint(grid.rect(i, j, base, margin: 0)) {
                roots.append(Leaf(i: i, j: j, size: base))
            }
        }
        return Part(piece: piece, rigid: rigid, box: box, axis: axis, along: along, across: across, roots: roots, paint: paint,
                    origin: origin, corners: corners(of: grid, binding), unit: step, creases: creases, folds: folds)
    }

    /// The corners of `grid`, each bound by `binding`.
    private static func corners(of grid: Part, _ binding: @escaping @Sendable (Vec2) -> FigureSkin.Binding) -> Corners {
        let row = grid.across + 1
        return Corners(count: grid.cornerCount) { index in
            let point = rest(grid.point(index / row, index % row), box: grid.box)
            return (point, binding(point))
        }
    }

    /// Whether a part on `rigid` that bends is a shoe creasing at the ball (`FigureSkin.binding`): a foot bone.
    static func creasesAtBall(_ rigid: BoneID) -> Bool { rigid == .footNear || rigid == .footFar }

    /// Whether a part on `rigid` that bends is a limb folding at its joint: a thigh, shin, upper arm or forearm bone.
    static func foldsAtJoint(_ rigid: BoneID) -> Bool {
        switch rigid {
        case .thighNear, .thighFar, .shinNear, .shinFar, .upperArmNear, .upperArmFar, .forearmNear, .forearmFar: true
        default: false
        }
    }

    // MARK: - Version 5: lattices for deformed rigid parts

    /// How far (PSD px) a rigid part's lattice for a deformation reaches past the part's box: the attachments' images reach up
    /// to 16 px past it (`hand_near@hold`), and the lattice covers them all.
    static let rigidReach = 24.0

    /// A rigid part's lattice for frames that deform it (a version 5 deformation bends what is otherwise one strip): tiles over
    /// the part's box and `rigidReach` past it, every tile kept, each corner on the part's bone.
    static func rigidLattice(_ part: FigurePart, levels: Int) -> Part {
        if levels == defaultLevels, let known = defaultRigidLattices[part] { return known }
        return makeRigidLattice(part, levels: levels)
    }

    private static let defaultRigidLattices: [FigurePart: Part] = Dictionary(uniqueKeysWithValues: FigurePart.allCases
        .filter { !FigureSkin.bends($0) }.map { ($0, makeRigidLattice($0, levels: defaultLevels)) })

    private static func makeRigidLattice(_ part: FigurePart, levels: Int) -> Part {
        let box = FigureRigArt.box(part), pad = rigidReach
        let bounds = RigRect(x: -pad, y: -pad, width: box.width + 2 * pad, height: box.height + 2 * pad)
        let base = 1 << levels, baseSide = unit * Double(base)
        let along = base * Int((bounds.height / baseSide).rounded(.up)), across = base * Int((bounds.width / baseSide).rounded(.up))
        let origin = Vec2(x: bounds.x, y: bounds.y)
        var roots: [Leaf] = []
        for i in stride(from: 0, to: along, by: base) {
            for j in stride(from: 0, to: across, by: base) { roots.append(Leaf(i: i, j: j, size: base)) }
        }
        var binding = FigureSkin.Binding()
        binding.add(FigureSkin.rigidBone(part), 1)
        let bound = binding
        let grid = Part(piece: .part(part), rigid: FigureSkin.rigidBone(part), box: box, axis: .rows, along: along, across: across,
                        roots: [], paint: .everywhere, origin: origin, corners: nil, bounds: bounds)
        return Part(piece: .part(part), rigid: FigureSkin.rigidBone(part), box: box, axis: .rows, along: along, across: across,
                    roots: roots, paint: .everywhere, origin: origin, corners: corners(of: grid) { _ in bound }, bounds: bounds)
    }

    // MARK: - One frame

    /// The frame's strips for every part, back to front: the reference's 20 parts, or a body's own slots (each with its
    /// default image; `PartPose.image`).
    func pose(_ skin: FigureSkin) -> FigurePose {
        if drawsSlots { return FigurePose(slotPose(skin, attachments: [:], order: nil)) }
        return FigurePose(parts: parts.map { strips(for: $0, skin) })
    }

    /// The frame's strips with a version 5 deformation: the parts it deforms are cut afresh against the deformed rest points
    /// (a rigid part on its `rigidLattice`), the others as `pose(_:)` cuts them, bit for bit. nil: `pose(_:)`. A body drawn in
    /// its own slots is never deformed (a lattice is fitted to one painting's pixels; the player drops it on another body).
    func pose(_ skin: FigureSkin, deformation: FigureDeformation?) -> FigurePose {
        guard let deformation, !drawsSlots else { return pose(skin) }
        return FigurePose(parts: parts.map { layout in
            guard let part = layout.part, let terms = deformation.parts[part], !terms.isEmpty else { return strips(for: layout, skin) }
            let lattice = layout.bends ? layout : Self.rigidLattice(part, levels: levels)
            var corners = CornerCache(lattice, skin, skin.joints.toFigure, keeps: keepsCorners, deform: terms)
            let strips = leaves(lattice, &corners).map { leaf in
                StripPose(source: lattice.rect(leaf.i, leaf.j, leaf.size, margin: leaf.margin), transform: place(leaf, lattice, &corners))
            }
            return PartPose(part: part, strips: strips)
        })
    }

    /// One part's strips: one for a rigid part; for a bending one, the frame's tiles in order along the bone.
    func strips(for layout: Part, _ skin: FigureSkin) -> PartPose {
        PartPose(part: layout.part!, strips: placed(layout, skin))
    }

    /// A lattice's strips this frame (a first-PSD part's or a step 2 image's).
    func placed(_ layout: Part, _ skin: FigureSkin) -> [StripPose] {
        let toFigure = skin.joints.toFigure
        guard layout.bends && !Self.stillHair(layout, skin) else {
            let map = Self.partToRest(layout.box).then(skin.bone(layout.rigid)).then(toFigure)
            let whole = RigRect(x: 0, y: 0, width: layout.box.width, height: layout.box.height)
            return [StripPose(source: whole, transform: map)]
        }
        var corners = CornerCache(layout, skin, toFigure, keeps: keepsCorners)
        let given: [Leaf]? = layout.part.flatMap { self.given?.leaves($0, levels: levels) }
        return (given ?? leaves(layout, &corners)).map { leaf in
            StripPose(source: layout.rect(leaf.i, leaf.j, leaf.size, margin: leaf.margin), transform: place(leaf, layout, &corners))
        }
    }

    /// The frame's tiles of every bending first-PSD part, cut afresh: what `pose(_:)` places.
    func tiling(_ skin: FigureSkin) -> FigureTiling {
        let toFigure = skin.joints.toFigure
        var entries: [FigureTiling.Entry] = []
        for layout in parts where layout.bends && !Self.stillHair(layout, skin) {
            guard let part = layout.part else { continue }
            var corners = CornerCache(layout, skin, toFigure, keeps: keepsCorners)
            entries.append(FigureTiling.Entry(part: part, leaves: leaves(layout, &corners)))
        }
        return FigureTiling(entries: entries, levels: levels)
    }

    /// Whether `layout` is the first PSD's hair laid out to bend in a frame where it does not turn against the head: one
    /// rigid strip then (its tiles would all be the head's map).
    static func stillHair(_ layout: Part, _ skin: FigureSkin) -> Bool { layout.part == .hair && !skin.hairTurns }

    /// This layout placing `tiling`'s tiles for the bending parts it holds (a tiling made with other `levels` is ignored),
    /// and cutting the others afresh.
    func placing(_ tiling: FigureTiling) -> StripLayout {
        var layout = self
        layout.given = tiling
        return layout
    }

    /// The frame's tiles of one bending part, in order along the bone (as `strips(for:_:)` places them).
    func leaves(for layout: Part, _ skin: FigureSkin) -> [Leaf] {
        var corners = CornerCache(layout, skin, skin.joints.toFigure, keeps: keepsCorners)
        return leaves(layout, &corners)
    }

    private func leaves(_ layout: Part, _ corners: inout CornerCache) -> [Leaf] {
        guard let paint = layout.paint else { return [] }
        var leaves: [Leaf] = []
        for root in layout.roots { split(root, layout, paint, layout.smallest, &corners, &leaves) }
        // A shoe that creases this frame, or a limb that folds: cut again down to `creaseUnit` px, its tiles meeting without
        // reach (see the type's notes). Whether it creases or folds is read from the strips' own maps, as `PartPose.creases`
        // reads it.
        let bound: Double? = layout.creases ? StripPose.creaseArea : layout.folds ? StripPose.turnArea : nil
        if let bound, leaves.contains(where: { area(of: $0, layout, &corners) < bound }) {
            var fine: [Leaf] = []
            for root in layout.roots { split(root, layout, paint, 1, &corners, &fine) }
            fine.sort { $0.i != $1.i ? $0.i < $1.i : $0.j < $1.j }
            let areas = fine.map { area(of: $0, layout, &corners) }
            if areas.contains(where: { $0 < bound }), let crease = areas.firstIndex(where: { $0 < StripPose.creaseArea }) {
                // Each tile reaches as far as its twist needs to meet its neighbours (at least `creaseReach`, unless the
                // crease squeezes it); a tile the fold turns over, not at all.
                for k in fine.indices {
                    let need = seamNeed(fine[k], layout, &corners)
                    let margin: Double = areas[k] < Self.foldArea ? 0 : areas[k] < StripPose.creaseArea ? need : max(Self.creaseReach, need)
                    // A folding limb's tile reaches at most `foldReach` (its twist there can ask for several times that).
                    fine[k].margin = layout.folds ? min(margin, Self.foldReach) : margin
                }
                // The tiles the fold turns over come first in the crease's layer (which starts at the first squeezed tile,
                // `FigureDrawing.joinedLayers`): drawn after their neighbours, their unpainted corners would replace the
                // neighbours' paint there (each strip replaces what lies under it in a layer).
                let rest = fine[crease...].indices
                fine[crease...] = ArraySlice(rest.filter { areas[$0] < Self.foldArea }.map { fine[$0] }
                    + rest.filter { areas[$0] >= Self.foldArea }.map { fine[$0] })
            }
            return fine
        }
        return leaves.sorted { $0.i != $1.i ? $0.i < $1.i : $0.j < $1.j }
    }

    /// The share of its area a tile's map keeps: its strip's `areaScale`, bit for bit.
    private func area(of leaf: Leaf, _ layout: Part, _ corners: inout CornerCache) -> Double {
        let m = place(leaf, layout, &corners)
        return m.a * m.d - m.b * m.c
    }

    /// How far (px) a tile must reach past its sides to meet its neighbours: half its twist, as the tile draws it.
    private func seamNeed(_ leaf: Leaf, _ layout: Part, _ corners: inout CornerCache) -> Double {
        let s = leaf.size, side = Double(s) * layout.unit
        let f00 = corners(leaf.i, leaf.j), f01 = corners(leaf.i, leaf.j + s)
        let f10 = corners(leaf.i + s, leaf.j), f11 = corners(leaf.i + s, leaf.j + s)
        let twist = (f00 - f10 - f01 + f11).length
        let stretch = min(((f10 - f00) + (f11 - f01)).length, ((f01 - f00) + (f11 - f10)).length) / (2 * side)
        return twist / 2 / max(min(1, stretch), 0.25)
    }

    /// The corners mapped into figure space this frame, each computed once.
    struct CornerCache {
        let layout: Part
        let skin: FigureSkin
        let toFigure: RigAffine
        /// Version 5: the part's deformation this frame, or nil.
        let deform: [DeformTerm]?
        /// Every corner of the lattice, where they are kept; nil, each is worked out when it is read (a still).
        private let kept: Corners.Table?
        private let stride: Int
        /// Not yet mapped: x is NaN.
        private var placed: [Vec2]

        /// `keeps`: the layout's `keepsCorners`. `layout` is a lattice, not one rigid strip: it has corners.
        init(_ layout: Part, _ skin: FigureSkin, _ toFigure: RigAffine, keeps: Bool, deform: [DeformTerm]? = nil) {
            self.layout = layout
            self.skin = skin
            self.toFigure = toFigure
            self.deform = deform
            kept = keeps ? layout.corners?.all : nil
            stride = layout.across + 1
            placed = [Vec2](repeating: Vec2(x: .nan, y: 0), count: layout.cornerCount)
        }

        mutating func callAsFunction(_ i: Int, _ j: Int) -> Vec2 {
            let key = i * stride + j
            let known = placed[key]
            if !known.x.isNaN { return known }
            let mapped = toFigure.apply(skinned(key))
            placed[key] = mapped
            return mapped
        }

        /// The corner at `key` where this frame's skeleton takes it (lab space).
        private func skinned(_ key: Int) -> Vec2 {
            if let kept { return skinned(kept.restPoints[key], kept.bindings[key]) }
            let corner = layout.corners!.corner(key)
            return skinned(corner.rest, corner.binding)
        }

        private func skinned(_ rest: Vec2, _ binding: FigureSkin.Binding) -> Vec2 {
            guard let deform else { return skin.deform(rest, binding) }
            return skin.deform(rest, binding, displacedBy: FigureDeformation.displacement(deform, at: rest))
        }
    }

    /// Splits `tile` while its map would stray from the lab's deformation by more than the tolerance, or while two
    /// neighbours could part by more than the overlap covers, down to `smallest` lattice units; collects the leaves.
    private func split(_ tile: Leaf, _ layout: Part, _ paint: PaintIndex, _ smallest: Int, _ corners: inout CornerCache,
                       _ leaves: inout [Leaf]) {
        let s = tile.size
        let f00 = corners(tile.i, tile.j), f01 = corners(tile.i, tile.j + s)
        let f10 = corners(tile.i + s, tile.j), f11 = corners(tile.i + s, tile.j + s)
        let twist = (f00 - f10 - f01 + f11).length
        // The overlap covers `overlap` source px, which a compressed tile draws smaller: scale it by the tile's least stretch.
        let side = Double(s) * layout.unit
        let stretch = min(((f10 - f00) + (f11 - f01)).length, ((f01 - f00) + (f11 - f10)).length) / (2 * side)
        let covered = twist / 2 <= overlap * min(1, stretch)
        if s > smallest {
            var needsSplit = twist / 4 > tolerance || !covered
            if !needsSplit {
                // The map takes the tile's centre to the corners' mean; the deformation may bend away from it.
                let centre = corners(tile.i + s / 2, tile.j + s / 2)
                needsSplit = (centre - (f00 + f01 + f10 + f11) * 0.25).length > tolerance
            }
            if needsSplit {
                let h = s / 2
                for quarter in 0..<4 {
                    let child = Leaf(i: tile.i + (quarter >> 1) * h, j: tile.j + (quarter & 1) * h, size: h)
                    if paint.anyPaint(layout.rect(child.i, child.j, h, margin: 0)) {
                        split(child, layout, paint, smallest, &corners, &leaves)
                    }
                }
                return
            }
        }
        // A smallest tile that still leaves a sliver reaches further, unless the deformation folds it over or squeezes it below
        // `foldArea` of its area (the lab's linear foot-and-toe blend turns the shoe's crease inside out at a 60° push-off; the
        // lab's own triangles invert there too).
        let along = (f10 - f00) + (f11 - f01), across = (f01 - f00) + (f11 - f10)
        let area = along.cross(across) * (layout.axis == .rows ? -1 : 1) / (4 * side * side)
        let folded = area < Self.foldArea
        var leaf = tile
        leaf.margin = covered || folded ? overlap : max(overlap, twist / 2 / max(stretch, 0.25))
        leaves.append(leaf)
    }

    /// The tile's map: the affine map closest to the deformation at its four corners (least squares). For a square that is
    /// the mean of each pair of opposite edges, with the tile's centre on the corners' mean.
    private func place(_ leaf: Leaf, _ layout: Part, _ corners: inout CornerCache) -> RigAffine {
        let s = leaf.size, side = Double(s) * layout.unit
        let f00 = corners(leaf.i, leaf.j), f01 = corners(leaf.i, leaf.j + s)
        let f10 = corners(leaf.i + s, leaf.j), f11 = corners(leaf.i + s, leaf.j + s)
        let along = ((f10 - f00) + (f11 - f01)) * (0.5 / side)
        let across = ((f01 - f00) + (f11 - f10)) * (0.5 / side)
        let mean = (f00 + f01 + f10 + f11) * 0.25
        let low = layout.point(leaf.i, leaf.j), high = layout.point(leaf.i + s, leaf.j + s)
        let centre = (low + high) * 0.5
        // Where part space's x and y go: along and across the bone, by the part's axis.
        let (xImage, yImage) = layout.axis == .rows ? (across, along) : (along, across)
        return RigAffine(
            a: xImage.x, b: xImage.y, c: yImage.x, d: yImage.y,
            tx: mean.x - xImage.x * centre.x - yImage.x * centre.y, ty: mean.y - xImage.y * centre.x - yImage.y * centre.y
        )
    }
}
