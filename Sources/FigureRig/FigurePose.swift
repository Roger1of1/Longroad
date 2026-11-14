import Foundation

/// The figure's pose for one frame: the painted parts from the illustrator's PSD, each placed by the code skeleton (D-UI-13; the
/// parts lab on `claude/character-parts-lab`). The rig produces it, `SceneRendering` draws it.
///
/// Coordinates are in art units, the PSD's pixels:
/// - **Part space:** a part image's pixels, origin at its top-left, at the PSD's scale (the bundled images may be smaller; the
///   renderer scales).
/// - **Figure space:** origin at the ground point under the figure's hip, for every pose source (`FigureOrigin`), the point the
///   renderer puts on the scene's ground line; x points the way the figure walks (to the right on screen), y points down. The
///   ground through the origin is tilted by the slope the pose was made for.
public struct FigurePose: Sendable, Equatable {
    /// Back to front: the renderer draws them in this order.
    public var parts: [PartPose]

    public init(parts: [PartPose]) {
        self.parts = parts
    }
}

/// One painted part in a frame.
public struct PartPose: Sendable, Equatable {
    public var part: FigurePart
    /// One strip for a rigid part; several along a limb that bends, each a slice of the part image with its own placement. Strips
    /// may overlap by a pixel or two so that no seam shows between them.
    public var strips: [StripPose]
    /// The art to draw, from a clip's part swap or a blink (clips/FORMAT.md, "Part swaps"; the action player sets it, the walk
    /// never does): nil, the part's own image; `PartPose.hidden` ("none"), nothing; any other name, the attachment painted
    /// on the same PSD canvas, `art/attachments/<part>@<name>.png` (in the part's box, or in a box of its own placed by the
    /// part's strip map). A renderer without that attachment draws the part's own image.
    public var attachment: String?
    /// A body drawn in its own step 2 slots (a `FigureBody` other than the reference): the image this part draws, a key of the
    /// body's art (`slot` or `slot.attachment`, as `eye.open`, `chest`; its box is the art's), with `part` the first PSD's part
    /// the slot stands for (the pelvis and the chest for the torso, the eye and the mouth for the features; `FigureSlot.part`)
    /// and `attachment` only `hidden` or nil. Nil for the reference's parts: the part's own image or its attachment.
    public var image: String?

    /// The attachment name that hides a part.
    public static let hidden = "none"

    public init(part: FigurePart, strips: [StripPose], attachment: String? = nil, image: String? = nil) {
        self.part = part
        self.strips = strips
        self.attachment = attachment
        self.image = image
    }

    /// Whether the part is hidden this frame.
    public var isHidden: Bool { attachment == Self.hidden }

    /// Whether the part creases this frame: a shoe (which bends at the ball) in several strips, one of them squeezed under
    /// `StripPose.creaseArea` of its area (at push-off its instep folds over), or (9 November 2026) a limb (thigh, shin, upper
    /// arm, forearm) in several strips, one of them turned over (under `StripPose.turnArea`: the run's knee in mid-swing, the
    /// seated knees and elbows). Its strips then reach past their tiles only as far as their seams need (`StripLayout`, "The
    /// shoes' crease", "The limbs' folds"), and a renderer draws them without a seam overlap of its own: reaching further across
    /// the fold, a strip carries the paint off the part, or its unpainted margin over the paint (docs/research/2026-11-04-shoe-specks.md,
    /// docs/research/2026-11-09-run-cycle.md).
    public var creases: Bool {
        guard strips.count > 1 else { return false }
        switch part {
        case .shoeNear, .shoeFar: return strips.contains { $0.areaScale < StripPose.creaseArea }
        case .thighNear, .thighFar, .shinNear, .shinFar, .upperArmNear, .upperArmFar, .forearmNear, .forearmFar:
            return strips.contains { $0.areaScale < StripPose.turnArea }
        default: return false
        }
    }
}

/// A slice of a part image and where it lands.
public struct StripPose: Sendable, Equatable {
    /// The slice, in part space.
    public var source: RigRect
    /// Part space to figure space.
    public var transform: RigAffine

    public init(source: RigRect, transform: RigAffine) {
        self.source = source
        self.transform = transform
    }

    /// The share of its slice's area the strip's map keeps (its determinant): 1 where the part only turns and moves, less where
    /// the deformation squeezes the paint, negative where it folds it over (the shoe's crease at a 60° push-off, the back of a
    /// fully bent knee; `StripLayout` counts a tile under 0.1 as folded). Where it is small, strips from either side of the
    /// fold overlap on screen with different pixels, which neighbouring strips elsewhere never do.
    public var areaScale: Double {
        transform.a * transform.d - transform.b * transform.c
    }

    /// A strip squeezed under this share of its area lies in a crease, or next to one as it opens: a renderer splits its part's
    /// layer there (SceneRendering's `FigureDrawing.joinedLayers`, `FigureMesh.creaseArea`), and a shoe with one creases
    /// (`PartPose.creases`).
    public static let creaseArea = 0.3

    /// A limb's strip whose map keeps less than this share of its area turns the paint over: its limb folds (`PartPose.creases`).
    /// The walk's limbs keep at least 5 % (the back of the near thigh at the knee); the run's knee and elbows and the seated ones
    /// turn tiles over.
    public static let turnArea = 0.0
}

/// A rectangle in art units.
public struct RigRect: Sendable, Equatable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}

/// An affine map in the `CGAffineTransform` convention: x′ = a·x + c·y + tx, y′ = b·x + d·y + ty. Kept free of CoreGraphics so the
/// rig builds and tests on Linux.
public struct RigAffine: Sendable, Equatable {
    public var a: Double
    public var b: Double
    public var c: Double
    public var d: Double
    public var tx: Double
    public var ty: Double

    public init(a: Double, b: Double, c: Double, d: Double, tx: Double, ty: Double) {
        self.a = a
        self.b = b
        self.c = c
        self.d = d
        self.tx = tx
        self.ty = ty
    }

    public static let identity = RigAffine(a: 1, b: 0, c: 0, d: 1, tx: 0, ty: 0)

    public func apply(x: Double, y: Double) -> (x: Double, y: Double) {
        (a * x + c * y + tx, b * x + d * y + ty)
    }
}

/// The parts cut from the illustrator's PSD (`examples/character-parts-lab/art/parts.json` on `claude/character-parts-lab`). The raw
/// value is the part's file name there; "near" is the side towards the viewer, "far" the side away.
public enum FigurePart: String, CaseIterable, Sendable {
    case thighFar = "thigh_far"
    case shinFar = "shin_far"
    case shoeFar = "shoe_far"
    case upperArmFar = "uarm_far"
    case forearmFar = "farm_far"
    case handFar = "hand_far"
    case torso
    case neck
    case scarfTail = "scarf_tail"
    case face
    case features
    case eyeHighlight = "eye_hi"
    case hair
    case scarfCollar = "scarf_collar"
    case thighNear = "thigh_near"
    case shinNear = "shin_near"
    case shoeNear = "shoe_near"
    case upperArmNear = "uarm_near"
    case forearmNear = "farm_near"
    case handNear = "hand_near"
}
