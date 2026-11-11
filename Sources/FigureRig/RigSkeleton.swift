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
    }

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
    /// head's space scales by it on another body.
    let headSize: Double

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
        hold = character?.holds.map { h in
            Hold(tip: Self.rest(h.tip), stand: h.stand.map { $0 * RigMath.degree }, walk: h.walk.map { $0 * RigMath.degree })
        }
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
