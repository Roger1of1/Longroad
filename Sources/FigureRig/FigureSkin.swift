import Foundation

/// The bones the parts follow (the lab's `bones(J)`).
enum BoneID: Int, CaseIterable, Sendable {
    case pelvis, chest, torso, neck, head
    case thighNear, thighFar, shinNear, shinFar, footNear, footFar, toeNear, toeFar
    case upperArmNear, upperArmFar, forearmNear, forearmFar, handNear, handFar
    case tail0, tail1, tail2, tailRigid
    /// The hair's follow-through: the head's map turned about the crown (`FigureSkin.hairPivot`) by the action player's
    /// hair rotation; the head's own map without it.
    case hair
    /// Rig v2: the shoulder cap (the lab's `cap0`), at the near shoulder, turned with the chest plus `RigSkeleton.capGain` of
    /// the upper arm's turn against the chest; and the hair tufts (`tuft0` back, `tuft1` front), the head's map turned about
    /// each tuft's root by the action player's tuft rotation.
    case shoulderCap, tuftBack, tuftFront
    /// Rig v2, a skirt's legs (the lab's `skirtF`, `skirtB`, `skirtFL`, `skirtBL`; `SlotSkin.skirtBinding`): the thigh whose knee
    /// is ahead along the pelvis's forward direction and the thigh behind, each the two thighs' maps blended by how far one knee is
    /// ahead of the other (`skirtCross`), the one behind turned to hang from the hip unturned as the hip flexes (`skirtSit`); and the
    /// same for the hem below the knees, each leg's thigh map turned towards its shin's as the hip flexes (`skirtHang`).
    case skirtFront, skirtBack, skirtFrontHem, skirtBackHem
    /// A held prop (the cane): the near hand's bone, or (the older man down on the ground) its own line from the shoulder to the ground (`LabJoints.cane`).
    case cane
    /// A skirt's top (the lab's `skirtT`): the pelvis's map, squeezed like the hung coat when that is (`FigureSkin.init`), so the cloth under
    /// the belt keeps its order down to the hung coat; the pelvis's own map otherwise.
    case skirtTop

    static func thigh(_ side: Int) -> BoneID { side == 0 ? .thighNear : .thighFar }
    static func shin(_ side: Int) -> BoneID { side == 0 ? .shinNear : .shinFar }
    static func foot(_ side: Int) -> BoneID { side == 0 ? .footNear : .footFar }
    static func toe(_ side: Int) -> BoneID { side == 0 ? .toeNear : .toeFar }
    static func upperArm(_ side: Int) -> BoneID { side == 0 ? .upperArmNear : .upperArmFar }
    static func forearm(_ side: Int) -> BoneID { side == 0 ? .forearmNear : .forearmFar }
    static func hand(_ side: Int) -> BoneID { side == 0 ? .handNear : .handFar }
}

/// The smooth limb curves (round 5): hip–knee–ankle, shoulder–elbow–wrist and hip–mid-spine–neck.
enum ChainID: Int, CaseIterable, Sendable {
    case legNear, legFar, armNear, armFar, torso

    /// The chain's three joints at rest on the skeleton `K` (lab space).
    func rest(_ K: RigSkeleton) -> (Vec2, Vec2, Vec2) {
        switch self {
        case .legNear: return (K.restHip, K.restKnees.near, K.restAnkles.near)
        case .legFar: return (K.restHip, K.restKnees.far, K.restAnkles.far)
        case .armNear: return (K.arms.near.shoulder, K.arms.near.elbow, K.arms.near.wrist)
        case .armFar: return (K.arms.far.shoulder, K.arms.far.elbow, K.arms.far.wrist)
        case .torso: return (K.restHip, K.restMid, K.restNeck)
        }
    }
}

/// A smooth curve through a limb's three posed joints (the lab's `makeChain`): two Hermite segments sampled at `samples`
/// points each, with tangents and arc length. A part point at distance `along` down its rest bone and `offset` from the bone
/// maps to the same share of the posed curve's arc, `offset` off it along the curve's normal.
struct LimbCurve {
    static let samples = 20

    private var points: [Vec2] = []
    private var tangents: [Vec2] = []
    private var arc: [Double] = []
    private let firstArc: Double
    private let totalArc: Double
    private let restLengths: (Double, Double)

    init(rest: (Vec2, Vec2, Vec2), posed p: (Vec2, Vec2, Vec2), bow: Double) {
        let n = Self.samples
        let middleTangent = (p.2 - p.0) * 0.5
        points.reserveCapacity(2 * n + 1)
        for i in 0...n { points.append(RigMath.hermite(p.0, p.1, p.1 - p.0, middleTangent, Double(i) / Double(n))) }
        for i in 1...n { points.append(RigMath.hermite(p.1, p.2, middleTangent, p.2 - p.1, Double(i) / Double(n))) }
        let last = points.count - 1
        if bow != 0 {
            let t = Self.tangents(points)
            for i in 0...last {
                let normal = Vec2(x: -t[i].y, y: t[i].x)
                points[i] = points[i] + normal * (bow * sin(Double.pi * Double(i) / Double(last)))
            }
        }
        tangents = Self.tangents(points)
        arc = [0]
        arc.reserveCapacity(last + 1)
        for i in 1...last { arc.append(arc[i - 1] + (points[i] - points[i - 1]).length) }
        firstArc = arc[n]
        totalArc = arc[last]
        restLengths = ((rest.1 - rest.0).length, (rest.2 - rest.1).length)
    }

    private static func tangents(_ points: [Vec2]) -> [Vec2] {
        let last = points.count - 1
        return (0...last).map { (points[min(last, $0 + 1)] - points[max(0, $0 - 1)]).normalized }
    }

    /// The posed point for a rest point on `segment` (0: root to middle joint, 1: middle to end). Not finite when a joint is
    /// not: no point, and the strip it would place is not drawn.
    func point(segment: Int, along: Double, offset: Double) -> Vec2 {
        let s = segment == 0 ? along / restLengths.0 * firstArc : firstArc + along / restLengths.1 * (totalArc - firstArc)
        guard s.isFinite, totalArc.isFinite, offset.isFinite else { return Vec2(x: .nan, y: .nan) }
        let last = points.count - 1
        let base: Vec2, tangent: Vec2
        if s <= 0 {
            tangent = tangents[0]
            base = points[0] + tangent * s
        } else if s >= totalArc {
            tangent = tangents[last]
            base = points[last] + tangent * (s - totalArc)
        } else {
            var i = min(last - 1, Int((s / totalArc * Double(last)).rounded(.down)))
            while i > 0 && arc[i] > s { i -= 1 }
            while i < last - 1 && arc[i + 1] < s { i += 1 }
            let span = arc[i + 1] - arc[i]
            let f = (s - arc[i]) / (span != 0 ? span : 1e-9)
            base = RigMath.lerp(points[i], points[i + 1], f)
            tangent = RigMath.lerp(tangents[i], tangents[i + 1], f).normalized
        }
        return Vec2(x: base.x - tangent.y * offset, y: base.y + tangent.x * offset)
    }
}

/// How each part follows the skeleton (the lab's `PARTS`) and the posed bones and curves for one frame.
struct FigureSkin {
    /// Back to front, as the lab draws them (`lab/rig.js`, `PARTS` and `CLIP_PARTS`): far arm and leg, near leg, neck, torso,
    /// the scarf's tail, near hand and arm, head, the scarf's collar. The head's parts keep the PSD's order: the eye white under
    /// the features (pupils, lids and brows); drawn over them until 29 October 2026, it covered most of the pupil while walking.
    /// The tail is behind the near arm since 9 November 2026: it hangs down the back (`ScarfModel`), where the near arm swings
    /// in front of it (the PSD drew it over the arm, streaming back above it).
    static let drawOrder: [FigurePart] = [
        .handFar, .forearmFar, .upperArmFar, .shinFar, .thighFar, .shoeFar, .shinNear, .thighNear, .shoeNear, .neck, .torso,
        .scarfTail, .handNear, .upperArmNear, .forearmNear, .face, .eyeHighlight, .features, .hair, .scarfCollar,
    ]

    /// A skirt's legs (the lab's `SKIRT_CROSS`, `SKIRT_HANG`): how far one knee is ahead of the other (a share of the thigh's length,
    /// either side) over which the front and back thighs trade places, and the hip's flexion (degrees) over which the hem turns from
    /// hanging on the thigh to hanging from the knee along the shin.
    ///
    /// The trade must span the knees' own travel as they pass (26 November 2026, Roger on TestFlight: the grown-up "shakes and
    /// stutters" as he walks). It was 0.08 lab units: the grown-up's knees pass at about 10 units a second, so the coat's front and
    /// back changed thighs within a 240 Hz step, while the two thighs swung opposite ways. Each edge of the coat then reversed in
    /// one step: its back hem corner came forward 100 PSD px in a 30 fps frame and went back 32 px in the next, twice a stride
    /// (the lab's kink measure on the coat 31 to 73 over the walk and the run, on the legs' own meshes 8 to 14). Over 0.8 of the
    /// thigh (1.0 units on him) the trade is a smooth function of the stride: the coat measures 7 to 8, and a full stride still
    /// opens it as wide as before (`BodyMotionTests`, `CoatTests`).
    static let skirtCross = 0.8
    /// The longest tail of a seated coat lying on the ground behind the hip (lab units; the lab's `SKIRT_TAIL`), how far the coat's front
    /// edge may open from its back (radians, 12 degrees on top of the 34 the coat is cut with; `SKIRT_FLARE`), the hips' height over the coat's length between which that
    /// limit comes in (`SKIRT_CLAMP`; a run's hips stay above 1.35), and the turn of the thigh past it over which the front then joins the hanging coat (`SKIRT_FOLLOW`).
    static let skirtTail = 0.25
    /// The skirt is drawn over the hip part under this squeeze of the coat (1: it hangs whole, 0: the hem at the hips).
    static let skirtOver = 0.5
    static let skirtFlare = 12 * RigMath.degree
    static let skirtClamp = (from: 1.1, to: 1.33)
    static let skirtFollow = 25 * RigMath.degree
    /// The hip flexion (degrees, `SKIRT_DROP`) over which, in the descent and the rise, the back of the coat comes to hang from the hip.
    static let skirtDrop = (from: 15.0, to: 60.0)
    /// The flexion of the smaller of the two hips (degrees, `SKIRT_BOTH`) over which the coat counts as lowered whatever the hips' height: both thighs up (the
    /// hands on the knees); a steep slope's walk bends the smaller to 52.
    static let skirtBoth = (from: 60.0, to: 80.0)
    /// How far under the ground (lab units, `SKIRT_DIP`) the coat's hem may go before the coat hangs from the hip to keep it above (from), and where it
    /// hangs whole (to); what is left lifts the coat.
    static let skirtDip = (from: 0.04, to: 0.3)
    static let skirtHang = (from: 40.0, to: 80.0)
    /// The hip's flexion (degrees, the lab's `SKIRT_SIT`) over which the coat's back turns from the thigh behind to hanging from
    /// the hip (its rest pose carried with the hip, unturned): seated or crouching it hangs down instead of folding over the hips.
    static let skirtSit = (from: 45.0, to: 105.0)

    /// Bend zones, lab units: knee, elbow, waist and the scarf's joints (in tail segments).
    static let kneeZone = 0.22
    static let elbowZone = 0.16
    static let spineZone = 0.45
    static let tailZone = 0.12

    /// A part's rest point (lab space) as the deformation reads it: the bones it blends (weights summing to 1) and, for a
    /// limb, its place on the limb's curve.
    struct Binding: Sendable {
        /// Up to four bones (as `BoneID` raw values) with positive weights (the scarf's tail blends three, a skirt's hem at the
        /// knees four); `count` of them are used, and `total` is their weights' sum.
        private(set) var bones: (Int, Int, Int, Int) = (0, 0, 0, 0)
        private(set) var weights: (Double, Double, Double, Double) = (0, 0, 0, 0)
        private(set) var count = 0
        private(set) var total = 0.0
        var curve: CurvePlace?

        init(curve: CurvePlace? = nil) {
            self.curve = curve
        }

        /// Adds a bone, unless its weight is 0 or less (the lab skips those) or four are bound already (no rule binds more).
        mutating func add(_ bone: BoneID, _ weight: Double) {
            guard weight > 0, count < 4 else { return }
            switch count {
            case 0: bones.0 = bone.rawValue; weights.0 = weight
            case 1: bones.1 = bone.rawValue; weights.1 = weight
            case 2: bones.2 = bone.rawValue; weights.2 = weight
            default: bones.3 = bone.rawValue; weights.3 = weight
            }
            count += 1
            total += weight
        }
    }

    /// A point's place on a limb curve: the segment, the distance along its rest bone and the offset from it (lab units).
    struct CurvePlace: Sendable {
        let chain: ChainID
        let segment: Int
        let along: Double
        let offset: Double
    }

    /// The bone a part follows rigidly, and whether it bends (blends bones near its joints, the lab's mesh).
    static func rigidBone(_ part: FigurePart) -> BoneID {
        switch part {
        case .handFar: .handFar
        case .handNear: .handNear
        case .forearmFar: .forearmFar
        case .forearmNear: .forearmNear
        case .upperArmFar: .upperArmFar
        case .upperArmNear: .upperArmNear
        case .shinFar: .shinFar
        case .shinNear: .shinNear
        case .thighFar: .thighFar
        case .thighNear: .thighNear
        case .shoeFar: .footFar
        case .shoeNear: .footNear
        case .neck: .neck
        case .torso: .torso
        case .face, .features, .eyeHighlight, .hair: .head
        case .scarfTail: .tailRigid
        case .scarfCollar: .chest
        }
    }

    static func bends(_ part: FigurePart) -> Bool {
        switch part {
        case .handFar, .handNear, .neck, .face, .features, .eyeHighlight, .hair, .scarfCollar: false
        default: true
        }
    }

    /// The rest bone of a bending part's own segment on the skeleton `K`, PSD px (y down): its tiles are laid along it.
    static func restAxis(_ part: FigurePart, _ K: RigSkeleton) -> (from: Vec2, to: Vec2)? {
        func m(_ name: String) -> Vec2 { K.landmark(name) }
        switch part {
        case .thighNear: return (m("hip"), m("kneeN"))
        case .thighFar: return (m("hip"), m("kneeF"))
        case .shinNear: return (m("kneeN"), m("ankleN"))
        case .shinFar: return (m("kneeF"), m("ankleF"))
        case .upperArmNear: return (m("shoulderN"), m("elbowN"))
        case .upperArmFar: return (m("shoulderF"), m("elbowF"))
        case .forearmNear: return (m("elbowN"), m("wristN"))
        case .forearmFar: return (m("elbowF"), m("wristF"))
        case .torso: return (m("hip"), m("neckBase"))
        case .shoeNear: return (m("heelN"), m("toeN"))
        case .shoeFar: return (m("heelF"), m("toeF"))
        case .scarfTail: return (m("scarfKnot"), m("scarfTip"))
        default: return nil
        }
    }

    /// Distance of `p` along the bone `s → e` from `s` (the lab's `along`).
    private static func along(_ p: Vec2, _ s: Vec2, _ e: Vec2) -> Double { (p - s).dot((e - s).normalized) }

    /// The place of the rest point `p` (lab space) on segment `segment` of `chain`'s rest bones on the skeleton `K` (the lab's
    /// `chainParam`).
    static func place(_ chain: ChainID, _ segment: Int, _ p: Vec2, _ K: RigSkeleton) -> CurvePlace {
        let rest = chain.rest(K)
        let a = segment == 0 ? rest.0 : rest.1, b = segment == 0 ? rest.1 : rest.2
        let direction = (b - a).normalized, d = p - a
        return CurvePlace(chain: chain, segment: segment, along: d.dot(direction), offset: direction.cross(d))
    }

    /// The lab's mesh weights and curve place for a rest point `p` (lab space) of a bending part, on the skeleton `K`.
    static func binding(_ part: FigurePart, at p: Vec2, _ K: RigSkeleton) -> Binding {
        func pair(_ a: BoneID, _ b: BoneID, _ w: Double, curve: CurvePlace?) -> Binding {
            var binding = Binding(curve: curve)
            binding.add(a, 1 - w)
            binding.add(b, w)
            return binding
        }
        func onCurve(_ chain: ChainID, _ segment: Int) -> CurvePlace { place(chain, segment, p, K) }
        switch part {
        case .forearmFar, .forearmNear:
            let side = part == .forearmNear ? 0 : 1, arm = K.arms[side]
            let w = RigMath.ramp(-along(p, arm.elbow, arm.wrist), -elbowZone, elbowZone)
            return pair(.forearm(side), .upperArm(side), w, curve: onCurve(side == 0 ? .armNear : .armFar, 1))
        case .upperArmFar, .upperArmNear:
            let side = part == .upperArmNear ? 0 : 1, arm = K.arms[side]
            let w = RigMath.ramp(along(p, arm.shoulder, arm.elbow) - arm.upperArm, -elbowZone, elbowZone)
            return pair(.upperArm(side), .forearm(side), w, curve: onCurve(side == 0 ? .armNear : .armFar, 0))
        case .shinFar, .shinNear:
            let side = part == .shinNear ? 0 : 1
            let w = RigMath.ramp(-along(p, K.restKnees[side], K.restAnkles[side]), -kneeZone, kneeZone)
            return pair(.shin(side), .thigh(side), w, curve: onCurve(side == 0 ? .legNear : .legFar, 1))
        case .thighFar, .thighNear:
            let side = part == .thighNear ? 0 : 1
            let w = RigMath.ramp(along(p, K.restHip, K.restKnees[side]) - (K.restKnees[side] - K.restHip).length, -kneeZone, kneeZone)
            return pair(.thigh(side), .shin(side), w, curve: onCurve(side == 0 ? .legNear : .legFar, 0))
        case .shoeFar, .shoeNear:
            // Round 4: the shoe beyond the ball bends with the toe (on push-off the toe stays on the ground and the shoe creases).
            let side = part == .shoeNear ? 0 : 1, angle = K.restFootAngle[side] * RigMath.degree
            let d = (p - K.restBall[side]).dot(Vec2(x: cos(angle), y: sin(angle)))
            return pair(.foot(side), .toe(side), RigMath.ramp(d, -0.04, 0.05), curve: nil)
        case .torso:
            let w = RigMath.ramp(along(p, K.restHip, K.restNeck) - K.pelvis, -spineZone, spineZone)
            return pair(.pelvis, .chest, w, curve: onCurve(.torso, along(p, K.restHip, K.restNeck) < K.pelvis ? 0 : 1))
        case .scarfTail:
            let t = along(p, K.restTailPoints[0], K.restTailPoints[3]) / K.tailLength * 3   // 0…3
            var binding = Binding()
            for i in 0..<3 {
                let lo = i == 0 ? -9 : Double(i), hi = i == 2 ? 9 : Double(i + 1), z = tailZone * 3
                let w = (i == 0 ? 1 : RigMath.ramp(t, lo - z, lo + z)) * (i == 2 ? 1 : 1 - RigMath.ramp(t, hi - z, hi + z))
                if w > 1e-4 { binding.add(i == 0 ? .tail0 : i == 1 ? .tail1 : .tail2, w) }
            }
            return binding
        default:
            var binding = Binding()
            binding.add(rigidBone(part), 1)
            return binding
        }
    }

    /// The line the hair's tiles are laid along on the skeleton `K` (PSD px): from the hair's pivot down through the hair's box
    /// (`RigSkeleton.hairAxis`).
    static func hairAxis(_ K: RigSkeleton) -> (from: Vec2, to: Vec2)? { K.hairAxis }

    /// The lab's `hairMesh` weights: points near the crown (the skeleton's `hairPivot`) follow the head, points far from it the
    /// hair bone.
    static func hairBinding(at p: Vec2, _ K: RigSkeleton) -> Binding {
        let w = RigMath.ramp((p - K.hairPivot).length, 0.15, 0.75)
        var binding = Binding()
        binding.add(.head, 1 - w)
        binding.add(.hair, w)
        return binding
    }

    // MARK: - One frame

    let joints: LabJoints
    let flex: Double
    /// Whether the hair turns against the head this frame (a clip asking for its follow-through): otherwise the hair bone is
    /// the head's, and a layout that bends the hair draws it as one rigid strip (`StripLayout.placed`).
    let hairTurns: Bool
    /// The body's skeleton the bones are posed from.
    let skeleton: RigSkeleton
    private(set) var bones: [RigAffine] = []
    /// Whether a long coat's skirt is drawn over the hip part (the pelvis's image), not under it: once the coat is squeezed to a band on
    /// the ground (the seat, the crouch), the band covers the hip part's lower edge, so no seam of the two shows the trousers behind
    /// (the lab's skin has no draw order: `StripLayout.slotPose` moves the skirt).
    private(set) var skirtOverHip = false
    private(set) var curves: [LimbCurve] = []

    /// The posed bones and curves for `joints` on the body whose skeleton is `skeleton` (the lab's `bones(J)` and `chains(J)`).
    /// `hairRotation`: the action player's hair follow-through, degrees counterclockwise about the crown (the lab's
    /// `J.hairRot`); `tuftRotation` the same for the hair tufts (back, front; the lab's `J.tuftRot`).
    init(joints j: LabJoints, flex: Double, hairRotation: Double = 0, tuftRotation: Sides<Double> = Sides(0, 0), skeleton K: RigSkeleton) {
        joints = j
        self.flex = flex
        hairTurns = hairRotation != 0 && !hairRotation.isNaN
        skeleton = K
        func bone(_ r0: Vec2, _ r1: Vec2, _ p0: Vec2, _ p1: Vec2, stretch: Bool) -> RigAffine {
            RigAffine.bone(restStart: r0, restEnd: r1, start: p0, end: p1, stretch: stretch)
        }
        var b = [RigAffine](repeating: .identity, count: BoneID.allCases.count)
        b[BoneID.pelvis.rawValue] = bone(K.restHip, K.restMid, j.hip, j.spineMid, stretch: true)
        b[BoneID.chest.rawValue] = bone(K.restMid, K.restNeck, j.spineMid, j.neck, stretch: true)
        b[BoneID.torso.rawValue] = bone(K.restHip, K.restNeck, j.hip, j.neck, stretch: true)
        b[BoneID.neck.rawValue] = bone(K.restNeck, K.restHeadBase, j.neck, j.headBase, stretch: false)
        b[BoneID.head.rawValue] = bone(K.restHeadBase, K.restHeadBase + RigMath.up(K.restHeadAngle, K.headLength), j.headBase, j.head, stretch: false)
        let head = b[BoneID.head.rawValue]
        if hairTurns {
            let c = head.apply(K.hairPivot), k = cos(hairRotation * RigMath.degree), s = sin(hairRotation * RigMath.degree)
            b[BoneID.hair.rawValue] = head.then(RigAffine(a: k, b: s, c: -s, d: k, tx: c.x - k * c.x + s * c.y, ty: c.y - s * c.x - k * c.y))
        } else {
            b[BoneID.hair.rawValue] = head
        }
        // Rig v2: the shoulder cap, from the drawn pose (the arm's angle read in [−100°, 260°), so an arm overhead does not
        // wrap), and the hair tufts.
        let chestAngle = ClipKinematics.angleUp(j.spineMid, j.neck), near = j.arms.near
        let upperArm = ((ClipKinematics.angleDown(near.shoulder, near.elbow) + chestAngle + 100).truncatingRemainder(dividingBy: 360) + 360)
            .truncatingRemainder(dividingBy: 360) - 100
        let capTurn = -(chestAngle - K.restChestAngle) + K.capGain * (upperArm - K.restUpperArmNear)
        let restShoulder = K.arms.near.shoulder, across = Vec2(x: 1, y: 0)
        b[BoneID.shoulderCap.rawValue] = bone(restShoulder, restShoulder + across, near.shoulder, near.shoulder + RigMath.rotate(across, capTurn), stretch: false)
        for (side, id) in [(0, BoneID.tuftBack), (1, BoneID.tuftFront)] {
            let turn = tuftRotation[side]
            if turn != 0 && !turn.isNaN {
                let c = head.apply(K.tuftRoots[side]), k = cos(turn * RigMath.degree), s = sin(turn * RigMath.degree)
                b[id.rawValue] = head.then(RigAffine(a: k, b: s, c: -s, d: k, tx: c.x - k * c.x + s * c.y, ty: c.y - s * c.x - k * c.y))
            } else {
                b[id.rawValue] = head
            }
        }
        for side in 0...1 {
            let leg = j.legs[side], knee = K.restKnees[side], ankle = K.restAnkles[side], foot = K.restFootAngle[side]
            b[BoneID.thigh(side).rawValue] = bone(K.restHip, knee, j.hip, leg.knee, stretch: true)
            b[BoneID.shin(side).rawValue] = bone(knee, ankle, leg.knee, leg.ankle, stretch: true)
            b[BoneID.foot(side).rawValue] = bone(ankle, RigMath.direction(ankle, foot, 0.3), leg.ankle, RigMath.direction(leg.ankle, leg.pitch, 0.3), stretch: false)
            let restBall = K.restBall[side], ball = leg.ankle + RigMath.rotate(Vec2(x: K.ball, y: -K.ankleHeight), leg.pitch)
            b[BoneID.toe(side).rawValue] = bone(restBall, RigMath.direction(restBall, foot, 0.2), ball, RigMath.direction(ball, leg.pitch + leg.toe, 0.2), stretch: false)
            let drawn = K.arms[side], arm = j.arms[side]
            b[BoneID.upperArm(side).rawValue] = bone(drawn.shoulder, drawn.elbow, arm.shoulder, arm.elbow, stretch: false)
            b[BoneID.forearm(side).rawValue] = bone(drawn.elbow, drawn.wrist, arm.elbow, arm.wrist, stretch: false)
            let forearm = (drawn.wrist - drawn.elbow).length
            b[BoneID.hand(side).rawValue] = bone(drawn.wrist, drawn.wrist + (drawn.wrist - drawn.elbow), arm.wrist,
                                                 arm.wrist + (arm.hand - arm.wrist).normalized * forearm, stretch: false)
        }
        // The held prop: the near hand's map, or (the older man down on the ground, `RigSkeleton.plantSeated`) a rigid turn of the
        // drawn prop that puts its drawn wrist at the handle's point and its tip at the tip on the ground.
        var cane = b[BoneID.handNear.rawValue]
        if K.hold != nil, let line = j.cane {
            let turn = atan2(line.tip.y - line.grip.y, line.tip.x - line.grip.x) - K.propDirection
            let g0 = K.arms.near.wrist, ca = cos(turn), sa = sin(turn)
            cane = RigAffine(a: ca, b: sa, c: -sa, d: ca, tx: line.grip.x - (ca * g0.x - sa * g0.y), ty: line.grip.y - (sa * g0.x + ca * g0.y))
        }
        b[BoneID.cane.rawValue] = cane
        // Rig v2, a skirt's legs (the lab's `bones`): the two thighs' maps blended by how far the near knee is ahead of the far
        // one along the pelvis's forward direction (the one behind turned to hang from the hip as its hip flexes), and for the hem each
        // thigh's map turned towards its shin's as the hip flexes.
        let up = (j.spineMid - j.hip).normalized, forward = Vec2(x: up.y, y: -up.x)
        let thighLength = ((K.restKnees.near - K.restHip).length + (K.restKnees.far - K.restHip).length) / 2
        let cross = Self.skirtCross * thighLength
        let ahead = RigMath.ramp((j.legs.near.knee - j.legs.far.knee).dot(forward), -cross, cross)
        let flexion = [0, 1].map { side -> Double in
            let d = j.legs[side].knee - j.hip
            return atan2(d.dot(forward), -d.dot(up)) / RigMath.degree
        }
        let hem = [0, 1].map { side -> RigAffine in
            b[BoneID.thigh(side).rawValue].mixed(b[BoneID.shin(side).rawValue], RigMath.ramp(flexion[side], Self.skirtHang.from, Self.skirtHang.to))
        }
        // the rest pose carried with the hip, unturned: hanging
        let hung = RigAffine(a: 1, b: 0, c: 0, d: 1, tx: j.hip.x - K.restHip.x, ty: j.hip.y - K.restHip.y)
        // The coat seated is cloth on the ground, not a board (14 November 2026; the lab's `bones`): when the hips come near the ground
        // (`hipHeight` under the coat's length `skirtHem`, a little more on a slope) the hung coat is one band from the hip to the
        // ground. It is squeezed vertically (`squeeze`) about a point under the belt (`skirtDepth` of the thigh below the hip, or half
        // the hips' height when that is lower) until its hem lies on the ground line, the hem's slope following the ground's
        // (`follow`), and its back is drawn in towards the hip (a tail of at most `skirtTail` behind it: the coat lying on the ground
        // behind him, blunt). Above that, and in a walk or a run, it is the rest pose carried with the hip, unturned, as before.
        let hipHeight = j.hip.y - (j.groundY + j.tangent * (j.hip.x - j.originX))
        var overHip = false
        var hungFront = hung, hungBack = hung, hungBackHem = hung, skirtTop = b[BoneID.pelvis.rawValue]
        if K.skirtHem > 0 {
            let coat = K.skirtHem, reach = abs(j.tangent) * max(K.skirtFront, K.skirtBack)
            let follow = reach > 1e-9 ? 1 - RigMath.clamp((hipHeight - coat) / reach, 0, 1) : (hipHeight < coat ? 1 : 0)
            let pivot = min(SlotSkin.skirtDepth * thighLength, 0.5 * max(hipHeight, 0))
            let squeeze = RigMath.clamp((hipHeight - pivot) / (coat - pivot), 0, 1)
            overHip = squeeze < Self.skirtOver
            if follow > 0 || squeeze < 1 {
                let tail = 1 - (1 - min(1, Self.skirtTail / K.skirtBack)) * RigMath.ramp(1 - squeeze, 0, 0.5)   // the whole tail once the coat is half squeezed
                func pooled(_ width: Double) -> RigAffine {
                    let slant = follow * j.tangent * width
                    return RigAffine(a: width, b: slant, c: 0, d: squeeze, tx: j.hip.x - width * K.restHip.x,
                                     ty: j.hip.y - pivot * (1 - squeeze) - squeeze * K.restHip.y - slant * K.restHip.x)
                }
                hungFront = pooled(1)
                hungBack = pooled(1)
                hungBackHem = pooled(tail)
                if squeeze < 1 {   // the pelvis's map after the same squeeze of the rest pose
                    let m = skirtTop, shift = K.restHip.y * (1 - squeeze)   // about the hip: the top row stays under the belt
                    skirtTop = RigAffine(a: m.a, b: m.b, c: m.c * squeeze, d: m.d * squeeze, tx: m.tx + m.c * shift, ty: m.ty + m.d * shift)
                }
            }
        }
        // A long coat is cloth, not a board on the thigh (14 November 2026, the grown-up's seat: the front rode up the raised thigh and
        // ballooned past the knee, the hem broke into shards in the lowering and the rise, a dark ellipse of the thigh's top showed under
        // a straight cut of the hip part). Once the hips are down towards the ground (`seated`: 0 above 1.7 lab units, 1 under 0.5: a
        // walk and a run never go there) the front and the hem stop following the thigh and the shin and hang from the hip too, the
        // same hung map as the back, so the whole skirt is one piece, never torn between a front and a back that hang differently:
        // seated, a short band of coat from the hips to the ground over the thigh's top, the legs coming out of its front.
        // (On the height as it is, not scaled by the body's leg as `ClipKinematics.seatedShare` scales it: scaling it would move the
        // grown-up's coat, an output change left for a lane of its own; the outside review's F-16, 20 November 2026.)
        let seated = 1 - RigMath.ramp(hipHeight, ClipKinematics.seatedHips.seated, ClipKinematics.seatedHips.standing)
        // In the descent and the rise (`lowered`: the hips under `skirtClamp` of the coat's length) the back, with its hem, hangs from the
        // hip as soon as its thigh comes up (`skirtDrop`), or the knees' band between the back and the hem tears (the hem would go to the
        // shin, the back stay on the thigh); in a walk and a run (`lowered` 0) it is as it was.
        let lowered = K.skirtHem > 0 ? max(1 - RigMath.ramp(hipHeight, Self.skirtClamp.from * K.skirtHem, Self.skirtClamp.to * K.skirtHem),
                                           RigMath.ramp(min(flexion[0], flexion[1]), Self.skirtBoth.from, Self.skirtBoth.to)) : 0
        let asBefore = [0, 1].map { max(RigMath.ramp(flexion[$0], Self.skirtSit.from, Self.skirtSit.to), seated) }
        let hangs = [0, 1].map { max(asBefore[$0], RigMath.ramp(flexion[$0], Self.skirtDrop.from, Self.skirtDrop.to)) }
        // the back's share of the hung coat, and its hem's the same where `lowered` is 1, so the knees' band holds
        let hangBack = [0, 1].map { asBefore[$0] + lowered * (hangs[$0] - asBefore[$0]) }
        let hangHem = [0, 1].map { seated + lowered * (hangs[$0] - seated) }
        let back = [0, 1].map { b[BoneID.thigh($0).rawValue].mixed(hungBack, hangBack[$0]) }
        let front = [0, 1].map { side in b[BoneID.thigh(side).rawValue].mixed(hungFront, seated) }
        let hemFront = [0, 1].map { hem[$0].mixed(hungFront, seated) }, hemBack = [0, 1].map { hem[$0].mixed(hungBackHem, hangHem[$0]) }
        var skirtFront = front[1].mixed(front[0], ahead)
        var skirtBack = back[0].mixed(back[1], ahead)
        var skirtFrontHem = hemFront[1].mixed(hemFront[0], ahead)
        var skirtBackHem = hemBack[0].mixed(hemBack[1], ahead)
        // The coat's flare (14 November 2026, the crouch; the lab's `bones`): the cloth between its front edge and its back is only so
        // wide, so the front edge follows the thigh only until it has turned `skirtFlare` from the back; further the coat's front (its
        // hem with it, or the two would tear apart at the knees) hangs from the hip at that flare, over `skirtFollow` of the thigh's turn
        // past it, and the thigh and the knee come out through the front of the coat (the legs are drawn before the skirt). Only in the
        // descent and the rise, the hips under `skirtClamp` of the coat's length (a walk or a run keeps its stride's wide opening).
        if K.skirtHem > 0 {
            let gate = lowered
            if gate > 0 {
                func turn(_ m: RigAffine) -> Double { atan2(-m.c, m.d) }
                let turnBack = turn(skirtBack), excess = turn(skirtFront) - turnBack - Self.skirtFlare
                if excess > 0 {
                    // the hung front turned about the hip to the flare
                    let angle = turnBack + Self.skirtFlare, cs = cos(angle), sn = sin(angle), r = hungFront, o = j.hip
                    let flared = RigAffine(a: cs * r.a - sn * r.b, b: sn * r.a + cs * r.b, c: cs * r.c - sn * r.d, d: sn * r.c + cs * r.d,
                                           tx: o.x + cs * (r.tx - o.x) - sn * (r.ty - o.y), ty: o.y + sn * (r.tx - o.x) + cs * (r.ty - o.y))
                    let share = gate * RigMath.ramp(excess, 0, Self.skirtFollow)
                    skirtFrontHem = skirtFrontHem.mixed(flared, share)
                    skirtFront = skirtFront.mixed(flared, share)
                }
            }
        }
        // The hem never goes under the ground (14 November 2026; the lab's `bones`): where it would (a leg behind in a crouch, a seat on a
        // slope) the coat hangs from the hip as far as that takes (the hung coat's hem lies on the ground), and what is left, a few
        // hundredths, lifts the coat. The hem is sampled at 29 points across the skirt's width.
        if K.skirtHem > 0, lowered > 0, let box = K.skirtBox {
            let row = (0...28).map { i -> (point: Vec2, binding: Binding) in
                let point = StripLayout.rest(Vec2(x: box.width * Double(i) / 28, y: box.height), box: box)
                return (point, SlotSkin.skirtBinding(at: point, box: box, K))
            }
            func clearance() -> Double {
                var maps = b
                maps[BoneID.skirtTop.rawValue] = skirtTop
                maps[BoneID.skirtFront.rawValue] = skirtFront
                maps[BoneID.skirtBack.rawValue] = skirtBack
                maps[BoneID.skirtFrontHem.rawValue] = skirtFrontHem
                maps[BoneID.skirtBackHem.rawValue] = skirtBackHem
                var lowest = Double.infinity
                for sample in row {
                    let at = Self.blend(sample.point, sample.binding, maps)
                    lowest = min(lowest, at.y - (j.groundY + j.tangent * (at.x - j.originX)))
                }
                return lowest
            }
            var under = clearance()
            if under < 0 {
                let share = RigMath.ramp(-under, Self.skirtDip.from, Self.skirtDip.to)
                if share > 0 {
                    skirtFront = skirtFront.mixed(hungFront, share)
                    skirtFrontHem = skirtFrontHem.mixed(hungFront, share)
                    skirtBack = skirtBack.mixed(hungBack, share)
                    skirtBackHem = skirtBackHem.mixed(hungBackHem, share)
                    under = clearance()
                }
                if under < 0 {
                    func lifted(_ m: RigAffine) -> RigAffine { RigAffine(a: m.a, b: m.b, c: m.c, d: m.d, tx: m.tx, ty: m.ty - under) }
                    skirtTop = lifted(skirtTop)
                    skirtFront = lifted(skirtFront)
                    skirtBack = lifted(skirtBack)
                    skirtFrontHem = lifted(skirtFrontHem)
                    skirtBackHem = lifted(skirtBackHem)
                }
            }
        }
        b[BoneID.skirtTop.rawValue] = skirtTop
        b[BoneID.skirtFront.rawValue] = skirtFront
        b[BoneID.skirtBack.rawValue] = skirtBack
        b[BoneID.skirtFrontHem.rawValue] = skirtFrontHem
        b[BoneID.skirtBackHem.rawValue] = skirtBackHem
        let tailIDs: [BoneID] = [.tail0, .tail1, .tail2]
        for i in 0..<3 { b[tailIDs[i].rawValue] = bone(K.restTailPoints[i], K.restTailPoints[i + 1], j.tail[i], j.tail[i + 1], stretch: false) }
        let rigidTip = j.tail[0] + Vec2(x: cos(j.tailAngles[1]) * K.tailLength, y: sin(j.tailAngles[1]) * K.tailLength)
        b[BoneID.tailRigid.rawValue] = bone(K.restTailPoints[0], K.restTailPoints[3], j.tail[0], rigidTip, stretch: false)
        bones = b
        skirtOverHip = overHip

        curves = ChainID.allCases.map { chain in
            switch chain {
            case .legNear, .legFar:
                let leg = j.legs[chain == .legNear ? 0 : 1]
                return LimbCurve(rest: chain.rest(K), posed: (j.hip, leg.knee, leg.ankle), bow: 0)
            case .armNear, .armFar:
                let arm = j.arms[chain == .armNear ? 0 : 1]
                return LimbCurve(rest: chain.rest(K), posed: (arm.shoulder, arm.elbow, arm.wrist), bow: arm.bow * flex)
            case .torso:
                return LimbCurve(rest: chain.rest(K), posed: (j.hip, j.spineMid, j.neck), bow: 0)
            }
        }
    }

    func bone(_ id: BoneID) -> RigAffine { bones[id.rawValue] }

    /// Where the rest point `p` lands under `binding` on the maps `maps` (by bone raw value): the bones' blend, as `deform` without a limb curve.
    static func blend(_ p: Vec2, _ binding: Binding, _ maps: [RigAffine]) -> Vec2 {
        var x = 0.0, y = 0.0
        func add(_ bone: Int, _ w: Double) {
            let m = maps[bone]
            x += (m.a * p.x + m.c * p.y + m.tx) * w
            y += (m.b * p.x + m.d * p.y + m.ty) * w
        }
        add(binding.bones.0, binding.weights.0)
        if binding.count > 1 { add(binding.bones.1, binding.weights.1) }
        if binding.count > 2 { add(binding.bones.2, binding.weights.2) }
        if binding.count > 3 { add(binding.bones.3, binding.weights.3) }
        return Vec2(x: x / binding.total, y: y / binding.total)
    }

    /// Where the rest point `p` (lab space) of a part lands (lab space): its bones blended, then, on a limb, `flex` of the way
    /// onto the limb's curve (the lab's `skin` with mesh bending).
    func deform(_ p: Vec2, _ binding: Binding) -> Vec2 {
        // Unrolled over the (at most four) bones: this runs for every tile corner of every frame.
        let m0 = bones[binding.bones.0], w0 = binding.weights.0
        var x = (m0.a * p.x + m0.c * p.y + m0.tx) * w0, y = (m0.b * p.x + m0.d * p.y + m0.ty) * w0
        if binding.count > 1 {
            let m1 = bones[binding.bones.1], w1 = binding.weights.1
            x += (m1.a * p.x + m1.c * p.y + m1.tx) * w1
            y += (m1.b * p.x + m1.d * p.y + m1.ty) * w1
        }
        if binding.count > 2 {
            let m2 = bones[binding.bones.2], w2 = binding.weights.2
            x += (m2.a * p.x + m2.c * p.y + m2.tx) * w2
            y += (m2.b * p.x + m2.d * p.y + m2.ty) * w2
        }
        if binding.count > 3 {
            let m3 = bones[binding.bones.3], w3 = binding.weights.3
            x += (m3.a * p.x + m3.c * p.y + m3.tx) * w3
            y += (m3.b * p.x + m3.d * p.y + m3.ty) * w3
        }
        var result = Vec2(x: x / binding.total, y: y / binding.total)
        if let c = binding.curve, flex > 0 {
            let q = curves[c.chain.rawValue].point(segment: c.segment, along: c.along, offset: c.offset)
            result = RigMath.lerp(result, q, flex)
        }
        return result
    }
}
