import Foundation

// Format version 5: corrective deformations of the painted parts (clips/FORMAT.md, "Deform (v5)"; the lab's `latticeOffset`,
// `skinDeformed`, `deformFor` and `DEFORM_BONE` in lab/rig.js). A clip keys a small smooth correction of a part's drawn shape,
// fitted to the illustrator's sketch of a key pose (a sleeve bunching at a bent elbow, a hand's silhouette), and the player
// draws the in-betweens. Her pixels only move: each point of a part is displaced in its rest pose, in the part's own drawn
// frame, then skinned exactly as before, so the correction turns and bends with the bones. Nothing here runs for a frame
// without a deformation: every pose of versions 1 to 4 is drawn bit for bit as before.

/// A lattice over a box of the drawn art (PSD px, as the parts' boxes): `columns` × `rows` control points on a regular grid
/// whose first and last points sit on the box's corners (the format's `box` and `lattice`).
public struct DeformLattice: Sendable, Equatable {
    /// The format's limits: control points per side, and the largest control offset (PSD px; the lab's `DEFORM_LIMITS`).
    public static let sides = 2...16
    public static let largestOffset = 64.0

    public var x0: Double
    public var y0: Double
    public var x1: Double
    public var y1: Double
    public var columns: Int
    public var rows: Int

    public init(x0: Double, y0: Double, x1: Double, y1: Double, columns: Int, rows: Int) {
        self.x0 = x0
        self.y0 = y0
        self.x1 = x1
        self.y1 = y1
        self.columns = columns
        self.rows = rows
    }

    /// The uniform cubic B-spline (the lab's `deformKernel`): 2/3 − t² + |t|³/2 within 1, (2 − |t|)³/6 within 2, else 0.
    static func kernel(_ t: Double) -> Double {
        let a = abs(t)
        if a < 1 { return 2.0 / 3 - a * a + a * a * a / 2 }
        if a < 2 { return (2 - a) * (2 - a) * (2 - a) / 6 }
        return 0
    }

    /// The offset (PSD px, x right, y down) at the rest point (`x`, `y`) (PSD px) of one shape's control offsets (row by row
    /// from the box's top left, `columns × rows` of them): smooth (C2), never larger than the largest control offset, zero two
    /// grid steps outside the box (the lab's `latticeOffset`).
    public func offset(_ offsets: [DeformOffset], x: Double, y: Double) -> DeformOffset {
        let u = (x - x0) / (x1 - x0) * Double(columns - 1), v = (y - y0) / (y1 - y0) * Double(rows - 1)
        guard u.isFinite, v.isFinite, offsets.count == columns * rows else { return DeformOffset(dx: 0, dy: 0) }
        let fu = u.rounded(.down), fv = v.rounded(.down)
        // Far outside the box every kernel is 0; the bounds below would also overflow Int there.
        guard fu > -4, fv > -4, fu < Double(columns + 4), fv < Double(rows + 4) else { return DeformOffset(dx: 0, dy: 0) }
        let i0 = max(0, Int(fu) - 1), i1 = min(columns - 1, Int(fu) + 2), j0 = max(0, Int(fv) - 1), j1 = min(rows - 1, Int(fv) + 2)
        var dx = 0.0, dy = 0.0
        guard i0 <= i1, j0 <= j1 else { return DeformOffset(dx: 0, dy: 0) }
        for j in j0...j1 {
            let wy = Self.kernel(v - Double(j))
            if wy == 0 { continue }
            for i in i0...i1 {
                let w = wy * Self.kernel(u - Double(i))
                if w == 0 { continue }
                let o = offsets[j * columns + i]
                dx += w * o.dx
                dy += w * o.dy
            }
        }
        return DeformOffset(dx: dx, dy: dy)
    }
}

/// A control offset, PSD px (x right, y down, as the art is drawn).
public struct DeformOffset: Sendable, Equatable {
    public var dx: Double
    public var dy: Double

    public init(dx: Double, dy: Double) {
        self.dx = dx
        self.dy = dy
    }
}

extension FigureClip {
    /// Version 5: a part's corrective deformation (`deform.<part>`): its lattice and its shapes, each keyed by a weight track.
    public struct Deform: Sendable, Equatable {
        /// One shape: `lattice.columns × lattice.rows` control offsets and the weight (0…1) it is drawn with over time,
        /// sampled like any numeric channel (easings, `tin`/`tout`, the clip's cyclic seam).
        public struct Shape: Sendable, Equatable {
            public var name: String
            public var offsets: [DeformOffset]
            public var weight: [Key]

            public init(name: String, offsets: [DeformOffset], weight: [Key]) {
                self.name = name
                self.offsets = offsets
                self.weight = weight
            }
        }

        public var lattice: DeformLattice
        /// By name, in name order.
        public var shapes: [Shape]

        public init(lattice: DeformLattice, shapes: [Shape]) {
            self.lattice = lattice
            self.shapes = shapes.sorted { $0.name < $1.name }
        }
    }

    /// The names `deform` may use: the first PSD's parts and the step 2 slots (the lab's `CLIP_SWAP_KEYS`).
    public static let deformNames: Set<String> = Set(FigurePart.allCases.map(\.rawValue)).union(FigureSlot.allCases.map(\.rawValue))

    /// Version 5: the bone a part is drawn on, where that bone lags with `overlap`, so a part's deformation keeps time with it
    /// (the lab's `DEFORM_BONE`).
    static let deformBone: [String: Bone] = [
        "farm_near": .farm0, "hand_near": .hand0, "farm_far": .farm1, "hand_far": .hand1, "neck": .neck, "face": .head, "eye_hi": .head,
        "features": .head, "eye": .head, "mouth": .head, "hair": .head, "hair_tuft_back": .head, "hair_tuft_front": .head,
    ]
}

/// One weighted shape of a part's deformation in a frame (the lab's `[L, offsets, weight]`).
struct DeformTerm: Sendable, Equatable {
    let lattice: DeformLattice
    let offsets: [DeformOffset]
    var weight: Double
}

/// A frame's deformations in the first PSD's parts (the lab's `deformFor(deform, 'v1')`): a part of that name draws its own;
/// the slots' `pelvis` and `chest` are the first PSD's `torso` (the same PSD pixels); other slot names are not drawn.
struct FigureDeformation: Sendable, Equatable {
    var parts: [FigurePart: [DeformTerm]]

    /// nil for a frame without a deformation, or one whose deformations the first PSD does not draw.
    init?(_ deform: [String: [DeformTerm]]?) {
        guard let deform, !deform.isEmpty else { return nil }
        var parts: [FigurePart: [DeformTerm]] = [:]
        for name in deform.keys.sorted() {
            let part: FigurePart? = FigurePart(rawValue: name) ?? (name == "pelvis" || name == "chest" ? .torso : nil)
            guard let part, let terms = deform[name]?.filter({ $0.weight > 0 }), !terms.isEmpty else { continue }
            parts[part, default: []] += terms
        }
        guard !parts.isEmpty else { return nil }
        self.parts = parts
    }

    /// The rest-pose displacement (lab units) of the rest point `p` (lab space) by `terms`: the weighted lattice offsets.
    static func displacement(_ terms: [DeformTerm], at p: Vec2) -> Vec2 {
        let x = p.x * RigSkeleton.unit, y = -p.y * RigSkeleton.unit
        var ox = 0.0, oy = 0.0
        for term in terms {
            let o = term.lattice.offset(term.offsets, x: x, y: y)
            ox += term.weight * o.dx
            oy += term.weight * o.dy
        }
        return Vec2(x: ox / RigSkeleton.unit, y: -oy / RigSkeleton.unit)
    }
}

extension FigureSkin {
    /// Where the rest point `p` (lab space) of a part lands when its rest point is first moved by `displacement` (lab units; a
    /// version 5 deformation): the moved point skinned with `binding`'s bone weights and, on a limb, the curve's segment of the
    /// unmoved point (the lab's `skinDeformed`).
    func deform(_ p: Vec2, _ binding: Binding, displacedBy displacement: Vec2) -> Vec2 {
        let moved = p + displacement
        var b = binding
        if let c = binding.curve { b.curve = Self.place(c.chain, c.segment, moved, skeleton) }
        return deform(moved, b)
    }
}

extension FigureActionPlayer {
    /// Version 5: the parts' deformations now, as `pose()` draws them (by the clip's part or slot names: each shape's weight
    /// with the instance's), or nil while none weighs anything.
    public var deformWeights: [String: [Double]]? {
        current.deform.map { $0.mapValues { $0.map(\.weight) } }
    }
}
