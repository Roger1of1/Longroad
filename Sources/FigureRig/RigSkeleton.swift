import Foundation

/// The skeleton measured from a body's art (the lab's "Skeleton measured from the art"), in lab space: 1 unit = `unit` PSD px
/// (about the reference's thigh), y up. The rest pose is the pose the illustrator drew, so a part posed at rest lands where it is
/// in the PSD.
///
/// One per body (`FigureBody`): `reference` is the first PSD's (the figure the clips and walks are written for), and its numbers
/// are the ones this type always had, computed by the same expressions. Another body (an age or build imported in the parts lab,
/// `characters/<id>/`; docs/handoffs/characters.md) is measured as the lab's `createRig` measures an art with `character`: its
/// thigh is the reference's (1 unit) times the ratio of the drawn thighs, `kb` (its leg over the reference's) scales the stand's
/// feet and sway, the hand, the walk's lengths and the player's steps, the waist, the eye, the crown, the hair's pivot and the
/// tufts' roots come from its own landmarks when it has them, and `restLean` keeps the lean it is drawn with against the
/// reference's drawing (a stoop). A final class: one pointer wherever a pose is made, so no large value is copied on a stack.
final class RigSkeleton: Sendable {
    /// PSD px per lab unit (every body: the units are the reference's).
    static let unit = 240.0

    /// A PSD point (px, y down) in lab space.
    static func rest(_ psd: Vec2) -> Vec2 { Vec2(x: psd.x / unit, y: -psd.y / unit) }

    /// The reference figure's skeleton (the first PSD, `FigureRigArt`).
    static let reference = RigSkeleton(landmarks: FigureRigArt.Landmark.byName, character: nil)

    /// What another body is measured against and how it stands (character.json; the lab's `ART.character`).
    struct Character: Sendable {
        /// The reference figure's landmarks (PSD px), which the body is measured against.
        let reference: [String: Vec2]
        /// The stand's hip height as a share of the leg (character.json `stand.hipHeight`), or nil: the reference's 0.975.
        let standHip: Double?
        /// The lean the body stands with against the reference's drawing, per spine bone (pelvis, chest, neck; degrees, +
        /// forward; character.json `stand.lean`), or nil: measured from the drawing.
        let standLean: [Double]?
        /// A prop held in the near hand (character.json `holds`): its tip in the drawing (PSD px) and the arm's pose against the
        /// chest, standing and walking (degrees: the drawn upper arm, forearm and hand turned, + counterclockwise), or nil.
        var holds: (tip: Vec2, stand: [Double], walk: [Double])? = nil
        /// The held prop's step (character.json `holds.plant`), or nil: version 1, the prop held in one pose.
        var plant: Plant? = nil
        /// Whether the far arm keeps its drawn pose against the chest in the walk and the stand (character.json `arms.far`
        /// "still"; the default "swing" swings it with the walk).
        var farArmStill = false
        /// The bottom of a long coat's skirt image in the drawing (PSD y), or nil: how far its back hangs from the hip.
        var skirtBottom: Double? = nil
    }

    /// A held prop that steps (character.json `holds.plant`, version 2; the lab's `PLANT`, Roger of the older man, 11 November
    /// 2026: the front hand lifts the cane and walks with it). Its tip is a third contact of the walk: it lands with the heel
    /// strike of the leg `side` (0 near, 1 far), stays on its spot of the ground for `stance` of the cycle while the body moves
    /// over it, leaning from `tilt.landing` to `tilt.lift`, then lifts `lift` and swings one stride forward; `ahead` is where it
    /// stands ahead of the hip in the stance's middle. Standing, it stands `standAhead` ahead of the stand's root at the lean
    /// `standTilt`. Lengths in lab units, angles in radians (+ forward: the tip ahead of the hand).
    struct Plant: Sendable {
        let side: Int
        let stance: Double
        let ahead: Double
        let lift: Double
        let tilt: (landing: Double, lift: Double)
        let standAhead: Double
        let standTilt: Double
    }

    /// Where a planted prop's tip is meant to be (the lab's `plantPlan`): `x` along the ground (lab space), `lift` above the
    /// ground there, the prop leaning `tilt` (radians, + forward).
    struct PlantPlan: Sendable, Equatable {
        var x: Double
        var lift: Double
        var tilt: Double
    }

    /// The planted arm (the lab's `PLANT_REACH`, `PLANT_SOFT`, `PLANT_BAND`): past `plantReach − plantSoft` of the arm's length
    /// from the shoulder, the grip's lean eases towards the prop in line with the shoulder; the arm's reach softens from
    /// `plantReach`; the arm fades into version 1's as the shoulder comes nearer the tip than the prop less the reach (over
    /// `plantBand`, lab units). (Until 15 November 2026 it also faded into version 1's as the grip came within 0.2 of the arm of the
    /// shoulder, over 0.1 of the arm: sitting on the ground the shoulder crossed that band in three or four frames and the hand jumped
    /// up to 157 PSD px. The hand now lets go of the prop as the hips sink, `propShares`, before the shoulder comes near the grip.)
    static let plantReach = 0.96
    static let plantSoft = 0.05
    static let plantBand = 0.15

    /// The held prop put down as the figure sits on the ground and taken up as it rises (the lab's `HAND_RELEASE`, `CANE_LAY`,
    /// `CANE_SEAT`, `CANE_LIFT`, `CANE_TURN`, `CANE_BEHIND`, `CANE_LEAN`; 15 November 2026), by the hips' height above the ground
    /// (lab units): the hand lets go over `handRelease` (from below the walk's and every standing clip's lowest hips, 2.22, to before
    /// the shoulder comes down past the planted grip, which it passes with the hips between 1.0 and 1.4 on every slope tier); the
    /// prop goes from its plan to where it is laid over `caneLay` (linear), lifted `caneLift` straight off its spot within the first
    /// and the last `caneTurn` of the way, so a tip on the ground never slides; laid, its tip stands `caneBehind` behind where the
    /// ground seat's hips rest (`caneSeat` × `kb` behind the figure's ground point, which the ground seat does not move) and its top
    /// leans `caneLean` in towards the back.
    static let handRelease = (low: 1.5, high: 2.05)
    static let caneLay = (low: 0.5, high: 2.05)
    static let caneSeat = 0.55
    static let caneLift = 0.25
    static let caneTurn = 0.15
    static let caneBehind = 0.65
    static let caneLean = 5 * RigMath.degree

    /// A prop the body holds in its near hand (the lab's `HOLD`, `holdArm`): while it holds it, the near arm keeps one pose
    /// against the chest whatever the walk or a clip does with it (the drawn upper arm, forearm and hand, each turned by the
    /// pose's angle, as the chest turns from the drawing; the stand's pose, the walk's while walking, blended by the walk's
    /// share), the prop drawn rigidly with the hand, and when the prop's tip would go under the ground the hand with the prop
    /// turns forward about the wrist until the tip is on it.
    struct Hold: Sendable {
        /// The prop's tip in the drawing, lab space.
        let tip: Vec2
        /// The pose against the chest, standing and walking: the upper arm's, the forearm's and the hand's turn (radians).
        let stand: [Double]
        let walk: [Double]
        /// Its step (version 2), or nil.
        let plant: Plant?
    }

    /// The landmarks the skeleton was measured from (PSD px, y down).
    let landmarks: [String: Vec2]
    /// Whether this is the reference figure's skeleton.
    let isReference: Bool

    let thigh: Double
    let shin: Double
    let leg: Double
    /// The body's leg over the reference's (1 for the reference): the stand's feet, the walk's lengths and the hand scale by it.
    let kb: Double

    // The foot, measured on the near shoe (the one that strikes with its heel) in its own sole frame.
    let footDirection: Vec2
    let footUp: Vec2
    let footLength: Double
    /// Heel to ankle along the sole, and the ankle's height above it.
    let heel: Double
    let ankleHeight: Double
    /// Ankle to the ball along the sole (three quarters of the foot, or the landmark `ballN`).
    let ball: Double

    let restHip: Vec2
    let restNeck: Vec2
    let restHeadBase: Vec2
    let torsoLength: Double
    /// Hip to the waist (mid-spine) and the waist to the neck: 0.47 and 0.53 of the torso, or from the landmark `waist`.
    let pelvis: Double
    let chest: Double
    let restMid: Vec2
    let neck: Double
    let headLength = 0.25
    /// From the wrist to the hand's end, the palm (the lab's `HAND`): 0.2 units on the reference, scaled by `kb`.
    let hand: Double

    struct Arm: Sendable, Equatable {
        let shoulder: Vec2
        let elbow: Vec2
        let wrist: Vec2
        var upperArm: Double { (elbow - shoulder).length }
        var forearm: Double { (wrist - elbow).length }
    }
    /// The arms as drawn: near (0) and far (1).
    let arms: Sides<Arm>
    /// The legs as drawn: knee and ankle, near (0) and far (1).
    let restKnees: Sides<Vec2>
    let restAnkles: Sides<Vec2>

    /// A frame on a bone: origin `o`, `e1` along the bone, `e2` a quarter turn counterclockwise.
    struct Frame: Sendable, Equatable {
        let o: Vec2
        let e1: Vec2
        let e2: Vec2

        init(origin: Vec2, tip: Vec2) {
            o = origin
            e1 = (tip - origin).normalized
            e2 = Vec2(x: -e1.y, y: e1.x)
        }

        func local(_ p: Vec2) -> (a: Double, b: Double) {
            let d = p - o
            return (d.dot(e1), d.dot(e2))
        }

        func point(a: Double, b: Double) -> Vec2 { o + (e1 * a + e2 * b) }
    }

    /// The chest frame at rest: mid-spine towards the neck. Shoulders and the scarf's knot hang on it.
    let restChest: Frame
    /// Round 3: the art draws the far shoulder forward and low (that pose's perspective). In side view both shoulders share
    /// the near shoulder's point (the far one a little behind: 0.04 units, scaled by `kb`), or the far hand always seems to
    /// reach forward.
    let shoulderLocal: Sides<Vec2>
    let knotLocal: Vec2
    let restTailDirection: Vec2
    let tailLength: Double

    /// The lean (degrees) the spine's three joints share, hip / mid-spine / neck (round 2: more in the hips, so the whole body
    /// tips forward, and less in the neck, so the head does not poke).
    let leanSplit = (hip: 0.35, mid: 0.45, neck: 0.20)
    /// The share of the lean the head keeps (it cancels the rest, keeping the gaze level).
    let headKeep = 0.15
    /// The full lean at κ = 1, degrees.
    let spineMax = 40.0
    /// Round 2: no extra lean on top of the spec's lean.
    let artLean = 0.0
    /// The head angle drawn in the art: the head at the level body, Steady, walking.
    let restHeadAngle: Double
    /// The lean the body is drawn with against the reference's drawing (pelvis, chest, neck; degrees, + forward), which the
    /// stand and the walk keep (the lab's `REST_LEAN`): nil for the reference.
    let restLean: (pelvis: Double, chest: Double, neck: Double)?
    /// The prop it holds in its near hand, or nil (the reference, and every body without `holds`).
    let hold: Hold?
    /// The held prop from the grip (the drawn near wrist) to its tip, its length and its drawn direction (radians); the side the
    /// near elbow is drawn on (the two-bone solution's bend: +1 counterclockwise of shoulder → wrist). Zero without a prop.
    let prop: Vec2
    let propLength: Double
    let propDirection: Double
    let holdFold: Double
    /// Whether the far arm keeps its drawn pose against the chest in the walk and the stand (the lab's `FAR_STILL`).
    let farArmStill: Bool
    /// How far the coat's skirt hangs from the hip (lab units), or 0 without one: the back panel, hung from the hip when seated, is
    /// turned back about the hip until its hem is on the ground (`FigureSkin`).
    let skirtHem: Double
    /// The chest's direction as drawn (radians from +x; the lab's `REST_CHEST_DIR`): what the held arm's turn is measured from.
    let restChestDirection: Double

    // Rest geometry the parts follow (the lab's "Bones: rest (art) and posed").
    /// The rest foot direction (degrees, counterclockwise from +x), near and far.
    let restFootAngle: Sides<Double>
    /// The ball of each foot at rest.
    let restBall: Sides<Vec2>
    /// The scarf tail's rest centre line in three segments: knot, two joints, tip.
    let restTailPoints: [Vec2]

    static func angle(_ v: Vec2) -> Double { atan2(v.y, v.x) / RigMath.degree }

    // MARK: The stand (rig v2; the lab's `claude/rig-v2`, 30 October 2026)

    /// The standing feet's flat-heel points from the hip: the front foot, the back foot (the lab's `STAND_FEET`; the action
    /// player pins standing feet exactly there).
    let standFeet: (front: Double, back: Double)
    /// The stand's hip height as a share of the leg (the lab's `STAND_HIP`).
    let standHip: Double
    /// The stand's hip sway (units, over 7 s), its breath's lift (units) and how far the shoulder follows the arm's swing (units
    /// per degree): 0.03, 0.008 and 0.0012 on the reference, scaled by `kb`.
    let standSway: Double
    let standBreath: Double
    let shoulderFollow: Double
    /// A foot in the air turns about a pivot that moves from the ball to the heel; the band is full at this height above the
    /// ground (the lab's `PIVOT_LIFT`: 0.06 units, scaled by `kb`).
    let pivotLift: Double
    /// The chest's axis as drawn, degrees from straight up (the lab's `REST_CHEST`): the waist (mid-spine) to the neck base.
    let restChestAngle: Double
    /// The near upper arm as drawn against the chest (the lab's `REST_UARM0`): what the shoulder cap's turn is measured from.
    let restUpperArmNear: Double
    /// The shoulder cap follows this share of the upper arm's turn against the chest (the lab's `capGain`).
    let capGain = 0.5
    /// The eye: the pupil in the first PSD (PSD px 1000, 441), or the landmark `eye`, whose gaze is level when the head is at
    /// `restHeadAngle`.
    let restEye: Vec2
    /// The eye in the head's frame at rest (the lab's `EYE_LOCAL`).
    let eyeLocal: (x: Double, y: Double)
    /// The head look-at (the lab's `LOOK`): the neck's share of the turn, the head's range against the chest (degrees up,
    /// down), how far past the upper limit the eyes look up, and the angles from the face over which a target behind it fades.
    let look = (neck: 0.4, up: -55.0, down: 45.0, eyeUp: 8.0, behind: (100.0, 140.0))
    /// The hair tufts' roots (step 2 landmarks `tuftBack`, `tuftFront`; else points at the back and the front of the hair).
    let tuftRoots: Sides<Vec2>
    /// The waist's blend half-width (lab units): the step 2 pelvis and chest are rigid on their bones and blend across it.
    let waistZone = 0.06
    /// The bones as drawn (the lab's `REST_BONE_J`), for the bone spaces' turns: the arms from their own drawn shoulders.
    let restHead: Vec2
    /// Where the hair's follow-through turns: a point inside the top of the head (the landmark `hairPivot`; PSD px 940, 330 on
    /// the first PSD), lab space.
    let hairPivot: Vec2
    /// The line the hair's tiles are laid along (PSD px): from the hair's pivot 182 px down through the hair.
    let hairAxis: (from: Vec2, to: Vec2)
    /// The head's size, head base to crown (the landmark `crown`; PSD px 288 on the first PSD), lab units: a hand target in the
    /// head's space scales by it on another body without a face map (`faceMap`).
    let headSize: Double

    /// A face's turn, size and place against the reference's (the lab's `FACE_MAP`): the head's frame turned by `turn` (degrees,
    /// + forward) about its base and moved to `origin` (in the head's frame at rest) carries the reference's mouth and brow, scaled
    /// by `scale`, onto the body's.
    struct FaceMap: Sendable, Equatable {
        let turn: Double
        let scale: Double
        let origin: Vec2
    }

    /// The face a hand reaches for (15 November 2026), on a body whose landmarks and the reference's both have a `mouth` and a
    /// `brow`, or nil (the reference, and a body without them). Every body's head is assumed drawn on the reference's axis
    /// (`restHeadAngle`; no pivot gives it), but a face is not drawn alike on it: the older man's is painted turned down about 18
    /// degrees, so a hand target in the head's space scaled by the head's size alone put his yawning hand over his eye. On such a
    /// body the head's target space is the face's (`TargetSpaces.origin`) and the retarget scales the head's targets by the face's
    /// size (`ClipRetarget`).
    let faceMap: FaceMap?

    /// The mouth and the brow in the head's frame at rest (lab units), from landmarks (PSD px), or nil without them.
    static func face(_ m: [String: Vec2], restHeadAngle: Double) -> (mouth: Vec2, brow: Vec2)? {
        guard let base = m["headBase"], let mouth = m["mouth"], let brow = m["brow"] else { return nil }
        let axes = ClipKinematics.Axes(rest(base), angle: restHeadAngle)
        func local(_ p: Vec2) -> Vec2 {
            let l = axes.local(rest(p))
            return Vec2(x: l.x, y: l.y)
        }
        return (local(mouth), local(brow))
    }

    /// The map carrying the reference's face (`reference`) onto a body's (`own`), or nil if either has none.
    static func faceMap(own: (mouth: Vec2, brow: Vec2)?, reference: (mouth: Vec2, brow: Vec2)?) -> FaceMap? {
        guard let own, let reference else { return nil }
        let vr = reference.brow - reference.mouth, vb = own.brow - own.mouth
        let scale = vb.length / vr.length
        let turn = (atan2(vb.x, vb.y) - atan2(vr.x, vr.y)) / RigMath.degree
        let c = cos(turn * RigMath.degree), s = sin(turn * RigMath.degree)
        let m = reference.mouth * scale
        let origin = own.mouth - Vec2(x: m.x * c + m.y * s, y: -m.x * s + m.y * c)
        return FaceMap(turn: turn, scale: scale, origin: origin)
    }

    func restHandEnd(_ side: Int) -> Vec2 {
        let arm = arms[side]
        return arm.wrist + (arm.wrist - arm.elbow).normalized * hand
    }

    /// A body's skeleton from its landmarks (PSD px, by the lab's names); `character` nil measures the reference figure.
    init(landmarks m: [String: Vec2], character: Character?) {
        func rest(_ name: String) -> Vec2 { Self.rest(m[name]!) }
        landmarks = m
        isReference = character == nil
        // The legs: the reference's thigh is 1 unit; another body's is that times its drawn thighs over the reference's.
        func shinOf(_ l: [String: Vec2]) -> Double {
            func r(_ name: String) -> Vec2 { Self.rest(l[name]!) }
            return ((r("kneeN") - r("ankleN")).length + (r("kneeF") - r("ankleF")).length) / 2
        }
        func thighPixels(_ l: [String: Vec2]) -> Double {
            ((l["kneeN"]! - l["hip"]!).length + (l["kneeF"]! - l["hip"]!).length) / 2
        }
        if let character {
            thigh = thighPixels(m) / thighPixels(character.reference)
        } else {
            thigh = 1.0
        }
        let shin = shinOf(m), leg = thigh + shin
        self.shin = shin
        self.leg = leg
        let kb = character.map { leg / (1.0 + shinOf($0.reference)) } ?? 1
        self.kb = kb
        func scaled(_ value: Double) -> Double { character == nil ? value : value * kb }

        footDirection = (rest("toeN") - rest("heelN")).normalized
        footUp = Vec2(x: -footDirection.y, y: footDirection.x)
        footLength = (rest("toeN") - rest("heelN")).length
        heel = (rest("ankleN") - rest("heelN")).dot(footDirection)
        ankleHeight = (rest("ankleN") - rest("heelN")).dot(footUp)
        if m["ballN"] != nil {
            ball = (rest("ballN") - rest("heelN")).dot(footDirection) - heel
        } else {
            ball = 0.75 * footLength - heel
        }

        restHip = rest("hip")
        restNeck = rest("neckBase")
        restHeadBase = rest("headBase")
        torsoLength = (restNeck - restHip).length
        if m["waist"] != nil {
            pelvis = (rest("waist") - restHip).length
            chest = (restNeck - rest("waist")).length
            restMid = rest("waist")
        } else {
            pelvis = 0.47 * torsoLength
            chest = 0.53 * torsoLength
            restMid = restHip + (restNeck - restHip).normalized * pelvis
        }
        neck = (restHeadBase - restNeck).length
        hand = scaled(0.2)

        arms = Sides(
            Arm(shoulder: rest("shoulderN"), elbow: rest("elbowN"), wrist: rest("wristN")),
            Arm(shoulder: rest("shoulderF"), elbow: rest("elbowF"), wrist: rest("wristF"))
        )
        restKnees = Sides(rest("kneeN"), rest("kneeF"))
        restAnkles = Sides(rest("ankleN"), rest("ankleF"))

        restChest = Frame(origin: restMid, tip: restNeck)
        restChestDirection = atan2(restChest.e1.y, restChest.e1.x)
        let held = character?.holds.map { h in
            Hold(tip: Self.rest(h.tip), stand: h.stand.map { $0 * RigMath.degree }, walk: h.walk.map { $0 * RigMath.degree },
                 plant: character?.plant)
        }
        hold = held
        let hipY = rest("hip").y
        skirtHem = character?.skirtBottom.map { hipY - Self.rest(Vec2(x: 0, y: $0)).y } ?? 0
        let drawnNear = arms.near
        prop = held.map { $0.tip - drawnNear.wrist } ?? .zero
        propLength = held != nil ? prop.length : 0
        propDirection = held != nil ? atan2(prop.y, prop.x) : 0
        holdFold = (drawnNear.wrist - drawnNear.shoulder).cross(drawnNear.elbow - drawnNear.shoulder) > 0 ? 1 : -1
        farArmStill = character?.farArmStill ?? false
        let near = restChest.local(arms.near.shoulder)
        shoulderLocal = Sides(Vec2(x: near.a, y: near.b), Vec2(x: near.a, y: near.b - scaled(0.04)))
        let knot = restChest.local(rest("scarfKnot"))
        knotLocal = Vec2(x: knot.a, y: knot.b)
        restTailDirection = (rest("scarfTip") - rest("scarfKnot")).normalized
        tailLength = (rest("scarfTip") - rest("scarfKnot")).length

        restHeadAngle = (0.15 * spineMax + 2 + 5 * 0.3 + artLean) * headKeep - 3
        if let character {
            if let lean = character.standLean, lean.count == 3 {
                restLean = (lean[0], lean[1], lean[2])
            } else {
                let own = Self.drawnLean(m), reference = Self.drawnLean(character.reference)
                restLean = (own[0] - reference[0], own[1] - reference[1], own[2] - reference[2])
            }
        } else {
            restLean = nil
        }

        restFootAngle = Sides(Self.angle(rest("toeN") - rest("heelN")), Self.angle(rest("toeF") - rest("heelF")))
        let footBall = Vec2(x: ball, y: -ankleHeight)
        restBall = Sides(
            m["ballN"] != nil ? rest("ballN") : restAnkles.near + RigMath.rotate(footBall, restFootAngle.near),
            m["ballF"] != nil ? rest("ballF") : restAnkles.far + RigMath.rotate(footBall, restFootAngle.far)
        )
        let knotPoint = rest("scarfKnot"), direction = restTailDirection, length = tailLength
        restTailPoints = (0...3).map { knotPoint + direction * (length * Double($0) / 3) }

        standFeet = (scaled(0.08), scaled(-0.22))
        standHip = character?.standHip ?? 0.975
        standSway = scaled(0.03)
        standBreath = scaled(0.008)
        shoulderFollow = scaled(0.0012)
        pivotLift = scaled(0.06)
        restChestAngle = atan2(restNeck.x - restMid.x, restNeck.y - restMid.y) / RigMath.degree
        restUpperArmNear = atan2(arms.near.elbow.x - arms.near.shoulder.x, arms.near.shoulder.y - arms.near.elbow.y) / RigMath.degree
            + restChestAngle
        restEye = m["eye"].map(Self.rest) ?? Self.rest(Vec2(x: 1000, y: 441))
        eyeLocal = ClipKinematics.Axes(restHeadBase, angle: restHeadAngle).local(restEye)
        tuftRoots = Sides(
            m["tuftBack"].map(Self.rest) ?? Self.rest(Vec2(x: 850, y: 372)),
            m["tuftFront"].map(Self.rest) ?? Self.rest(Vec2(x: 1030, y: 330))
        )
        restHead = restHeadBase + RigMath.up(restHeadAngle, headLength)
        let pivot = m["hairPivot"] ?? Vec2(x: 940, y: 330)
        hairPivot = Self.rest(pivot)
        hairAxis = (pivot, Vec2(x: pivot.x, y: pivot.y + 182))
        headSize = (m["headBase"]!.y - (m["crown"]?.y ?? 288)) / Self.unit
        let headAngle: Double = restHeadAngle
        if let character {
            let own = Self.face(m, restHeadAngle: headAngle), reference = Self.face(character.reference, restHeadAngle: headAngle)
            faceMap = Self.faceMap(own: own, reference: reference)
        } else {
            faceMap = nil
        }
    }

    /// The lean a drawing's spine has, per bone (pelvis: hip to waist, chest: waist to neck base, neck: neck base to head base;
    /// degrees from straight up, + forward; the lab's `drawnLean`), from its landmarks (PSD px).
    static func drawnLean(_ m: [String: Vec2]) -> [Double] {
        func p(_ name: String) -> Vec2 { Vec2(x: m[name]!.x, y: -m[name]!.y) }
        let hip = p("hip"), neck = p("neckBase"), head = p("headBase")
        let mid = m["waist"] != nil ? p("waist") : hip + (neck - hip) * 0.47
        func a(_ from: Vec2, _ to: Vec2) -> Double { atan2(to.x - from.x, to.y - from.y) / RigMath.degree }
        return [a(hip, mid), a(mid, neck) - a(hip, mid), a(neck, head) - a(mid, neck)]
    }

    /// The held arm on the joints `j` (the lab's `holdArm`): with a prop held, the near arm's elbow, wrist and hand from its
    /// shoulder and the chest as they are, its bow cleared; `walk` the walk's share (0 the stand's pose, 1 the walk's),
    /// `tangent` the ground's slope (the ground is y = x × tangent). Without a prop `j` is unchanged.
    func holdArm(_ j: inout LabJoints, walk w: Double, tangent: Double) {
        guard let hold else { return }
        func turn(_ v: Vec2, _ a: Double) -> Vec2 {
            let c = cos(a), s = sin(a)
            return Vec2(x: v.x * c - v.y * s, y: v.x * s + v.y * c)
        }
        let t = atan2(j.neck.y - j.spineMid.y, j.neck.x - j.spineMid.x) - restChestDirection
        func pose(_ k: Int) -> Double { w != 0 ? RigMath.lerp(hold.stand[k], hold.walk[k], w) : hold.stand[k] }
        let drawn = arms.near, along = (drawn.wrist - drawn.elbow).normalized
        let upper = turn(drawn.elbow - drawn.shoulder, t + pose(0)), fore = turn(drawn.wrist - drawn.elbow, t + pose(1))
        let handDirection = turn(along, t + pose(2)), tip = turn(hold.tip - drawn.wrist, t + pose(2))
        let elbow = j.arms.near.shoulder + upper, wrist = elbow + fore
        func over(_ a: Double) -> Double {
            let q = wrist + turn(tip, a)
            return q.y - q.x * tangent
        }
        var tilt = 0.0
        if over(0) < 0 {
            // The smallest forward turn of the hand about the wrist that puts the tip on the ground: steps of 0.1 rad to the
            // first clear one (at most 3.2), then halving.
            var lo = 0.0, hi = 0.0
            var k = 0
            while k < 32 && over(hi) < 0 {
                lo = hi
                hi += 0.1
                k += 1
            }
            for _ in 0..<40 {
                let m = 0.5 * (lo + hi)
                if over(m) < 0 { lo = m } else { hi = m }
            }
            tilt = hi
        }
        j.arms.near.elbow = elbow
        j.arms.near.wrist = wrist
        j.arms.near.hand = wrist + turn(handDirection, tilt) * hand
        j.arms.near.bow = 0
    }

    /// How far a held prop is put down on the joints `j` (the lab's `propShares`): `hand`, the near arm's share that is the clips'
    /// again (eased over `handRelease`), and `cane`, how far the prop has gone from its plan to where it is laid (linear over
    /// `caneLay`); both 0 while the hips are high, by the hips' height above the ground on the way down and the same heights up.
    func propShares(_ j: LabJoints) -> (hand: Double, cane: Double) {
        guard hold != nil else { return (0, 0) }
        let height = j.hip.y - (j.groundY + j.tangent * (j.hip.x - j.originX))
        let hand = 1 - RigMath.ramp(height, Self.handRelease.low, Self.handRelease.high)
        let cane = RigMath.clamp((Self.caneLay.high - height) / (Self.caneLay.high - Self.caneLay.low), 0, 1)
        return (hand, cane)
    }

    /// Where the prop is while it is carried from the plan `q` to where it is laid, at the prop's share `u` (the lab's
    /// `carryPlan`): lifted straight off its spot, across to `caneBehind` behind where the ground seat's hips rest (`caneSeat` ×
    /// `kb` behind `rootX`, the figure's ground point) with the lean going from the plan's to the laid prop's, eased, then set
    /// straight down.
    func carryPlan(_ q: PlantPlan, rootX: Double, share u: Double) -> PlantPlan {
        let laid = rootX - Self.caneSeat * kb - Self.caneBehind
        let v = RigMath.smoother((u - Self.caneTurn) / (1 - 2 * Self.caneTurn))
        let lift = Self.caneLift * RigMath.smoother(u / Self.caneTurn) * RigMath.smoother((1 - u) / Self.caneTurn)
        return PlantPlan(x: RigMath.lerp(q.x, laid, v), lift: RigMath.lerp(q.lift, 0, v) + lift, tilt: RigMath.lerp(q.tilt, -Self.caneLean, v))
    }

    /// The near arm on the joints `j` blended from the held arm to `free` (what the clips and the walk gave it) by the hand's share,
    /// each segment turned the short way (the bones keep their lengths and the elbow its side; mixing the joints' places turned the
    /// elbow back as the hips sank on the steep tier), and the prop's share and the plan it is carried on kept for the parts
    /// (`j.caneDown`, `j.caneAt`; the lab's `releaseProp`).
    func releaseProp(_ j: inout LabJoints, free: LabJoints.Arm, shares: (hand: Double, cane: Double), carried: PlantPlan?) {
        guard shares.hand > 0 || shares.cane > 0 else { return }
        if shares.cane > 0, let carried {
            j.caneDown = shares.cane
            j.caneAt = carried
        }
        let w = shares.hand
        guard w > 0 else { return }
        let held = j.arms.near, s = held.shoulder
        func segment(_ p0: Vec2, _ p1: Vec2, _ q0: Vec2, _ q1: Vec2) -> Vec2 {
            let u = p1 - p0, v = q1 - q0, a = atan2(u.y, u.x), b = atan2(v.y, v.x)
            let angle = a + ScarfModel.wrapRadians(b - a) * w, length = RigMath.lerp(u.length, v.length, w)
            return Vec2(x: length * cos(angle), y: length * sin(angle))
        }
        let elbow = s + segment(s, held.elbow, free.shoulder, free.elbow)
        let wrist = elbow + segment(held.elbow, held.wrist, free.elbow, free.wrist)
        let hand = wrist + segment(held.wrist, held.hand, free.wrist, free.hand)
        j.arms.near = LabJoints.Arm(shoulder: s, elbow: elbow, wrist: wrist, hand: hand, bow: RigMath.lerp(held.bow, free.bow, w))
    }

    /// `v` turned counterclockwise by `a` radians (the lab's `rotR`).
    static func turned(_ v: Vec2, _ a: Double) -> Vec2 {
        let c = cos(a), s = sin(a)
        return Vec2(x: v.x * c - v.y * s, y: v.x * s + v.y * c)
    }

    /// Where a planted prop's tip is meant to be (the lab's `plantPlan`), or nil without one: walking, at the gait's `hipX` and
    /// `phase` with the stride `distance` (the tip stays where it landed while `hipX − distance × p` stays put, then swings
    /// forward one stride, lifted, with no speed at either end, its lean back to the landing's at the stance's rate); standing,
    /// ahead of the stand's root `hipX`.
    func plantPlan(walking: Bool, hipX: Double, phase: Double, distance d: Double) -> PlantPlan? {
        guard let plant = hold?.plant else { return nil }
        if !walking { return PlantPlan(x: hipX + plant.standAhead, lift: 0, tilt: plant.standTilt) }
        let p = (phase + (plant.side != 0 ? 0.5 : 0)).truncatingRemainder(dividingBy: 1), b = plant.stance
        let t0 = plant.tilt.landing, t1 = plant.tilt.lift
        let x = hipX - d * p + plant.ahead + 0.5 * d * b   // where it landed this cycle
        if p < b { return PlantPlan(x: x, lift: 0, tilt: t0 + (t1 - t0) * (p / b)) }
        let u = (p - b) / (1 - b), m = (t1 - t0) / b * (1 - b)
        return PlantPlan(x: x + d * RigMath.smoother(u), lift: plant.lift * RigMath.bump(u), tilt: RigMath.hermite(t1, t0, m, m, u))
    }

    /// The planted arm on the joints `j` (the lab's `plantArm`) for the plan `q`: version 1's arm (`holdArm` with the walk's
    /// share `w`) first; then, with a planted prop, the grip where the prop leaning by the plan's lean puts it over the tip's spot
    /// (the lean eased towards the prop in line with the shoulder as that grip goes past `far − plantSoft` of the arm), the arm by
    /// two-bone IK from the shoulder on its drawn side with its reach softened from `far` (a shoulder too far lifts the tip a
    /// little), the hand and the prop turned together to the lean; blended by angle with version 1's arm as the grip comes within
    /// `near` of the shoulder or the shoulder too near the tip.
    func plantArm(_ j: inout LabJoints, plan: PlantPlan?, walk w: Double, tangent: Double) {
        holdArm(&j, walk: w, tangent: tangent)
        guard hold?.plant != nil, let q = plan else { return }
        let drawn = arms.near, s = j.arms.near.shoulder, reach = drawn.upperArm + drawn.forearm
        let far = Self.plantReach * reach
        let tip = Vec2(x: q.x, y: q.x * tangent + q.lift), dv = tip - s, d = dv.length
        let length = propLength
        func grip(_ f: Double) -> Vec2 { Vec2(x: tip.x - length * sin(f), y: tip.y + length * cos(f)) }
        let r0 = (grip(q.tilt) - s).length
        let wp = RigMath.smoother((d - (length - far)) / Self.plantBand)
        guard wp > 0 else { return }
        // The lean that puts the grip nearest the shoulder (the prop in line with it).
        let g = atan2(dv.x, -dv.y), k = Self.plantSoft * reach, hi = far - k
        var f = q.tilt
        if r0 > hi {
            let e = r0 - hi
            f += ScarfModel.wrapRadians(g - f) * (e * e / (e * e + k * k))
        }
        let solved = RigMath.twoBoneIK(root: s, target: grip(f), drawn.upperArm, drawn.forearm, bend: holdFold, soft: Self.plantReach)
        let turn = f - Double.pi / 2 - propDirection, along = (drawn.wrist - drawn.elbow).normalized
        if wp >= 1 {
            j.arms.near.elbow = solved.mid
            j.arms.near.wrist = solved.end
            j.arms.near.hand = solved.end + Self.turned(along, turn) * hand
            return
        }
        // Partly planted: each segment's angle between version 1's and the planted arm's; the tip on or over the ground.
        func angle(_ v: Vec2) -> Double { atan2(v.y, v.x) }
        func mix(_ a: Double, _ b: Double) -> Double { a + ScarfModel.wrapRadians(b - a) * wp }
        let a = j.arms.near
        let upper = mix(angle(a.elbow - s), angle(solved.mid - s)), fore = mix(angle(a.wrist - a.elbow), angle(solved.end - solved.mid))
        let handTurn = mix(angle(a.hand - a.wrist), angle(along) + turn) - angle(along)
        let elbow = s + Vec2(x: drawn.upperArm * cos(upper), y: drawn.upperArm * sin(upper))
        let wrist = elbow + Vec2(x: drawn.forearm * cos(fore), y: drawn.forearm * sin(fore))
        let prop = self.prop
        func over(_ t: Double) -> Double {
            let p = wrist + Self.turned(prop, handTurn + t)
            return p.y - p.x * tangent
        }
        var tilt = 0.0
        if over(0) < -1e-9 {
            var lo = 0.0, hi = 0.0
            var k = 0
            while k < 32 && over(hi) < 0 {
                lo = hi
                hi += 0.1
                k += 1
            }
            for _ in 0..<40 {
                let m = 0.5 * (lo + hi)
                if over(m) < 0 { lo = m } else { hi = m }
            }
            tilt = hi
        }
        j.arms.near.elbow = elbow
        j.arms.near.wrist = wrist
        j.arms.near.hand = wrist + Self.turned(along, handTurn + tilt) * hand
    }

    /// The far arm as drawn from the shoulder `s` on a chest turned `t` radians from the drawing (the lab's `stillArm`): a body
    /// whose far arm is still walks and stands with it.
    func stillArm(shoulder s: Vec2, chestTurn t: Double) -> LabJoints.Arm {
        let drawn = arms.far
        let elbow = s + Self.turned(drawn.elbow - drawn.shoulder, t), wrist = elbow + Self.turned(drawn.wrist - drawn.elbow, t)
        return LabJoints.Arm(shoulder: s, elbow: elbow, wrist: wrist, hand: wrist + Self.turned((drawn.wrist - drawn.elbow).normalized, t) * hand, bow: 0)
    }

    /// The landmark `name` (PSD px), which every body has (`FigureBody` checks the required ones when it reads a body).
    func landmark(_ name: String) -> Vec2 { landmarks[name]! }

    /// `parameters` with the gait's lengths on this body's legs (the lab's `scaleWalk`: the step, the heel's bias and its slope,
    /// the swing's lift, the bob, the hip's softness and a run's reach in the air, times `kb`); the reference's are as given.
    func walking(_ parameters: WalkParameters) -> WalkParameters {
        guard !isReference else { return parameters }
        var p = parameters
        p.gait.stepLen *= kb
        p.gait.bias *= kb
        p.gait.biasSlope *= kb
        p.gait.lift *= kb
        p.gait.liftBase *= kb
        p.gait.bobAmp *= kb
        p.gait.hipSoft *= kb
        p.gait.airReach *= kb
        return p
    }
}

extension RigSkeleton: Equatable {
    /// One skeleton per body: equal when they are the same.
    static func == (a: RigSkeleton, b: RigSkeleton) -> Bool { a === b }
}
