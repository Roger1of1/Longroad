import Foundation

/// A pose as the clip format's channels (FORMAT.md, "Skeleton"): root and hip translation, the shoulders' offsets and one
/// rotation per other bone, in lab units and degrees, in the lab's `RIG_CHANNELS` order.
struct ChannelPose: Sendable, Equatable {
    static let count = 26
    static let rootX = 0, rootY = 1, hipX = 2, hipY = 3, pelvis = 4, chest = 5, neck = 6, head = 7
    static func shoulderX(_ side: Int) -> Int { 8 + 5 * side }
    static func shoulderY(_ side: Int) -> Int { 9 + 5 * side }
    static func upperArm(_ side: Int) -> Int { 10 + 5 * side }
    static func forearm(_ side: Int) -> Int { 11 + 5 * side }
    static func hand(_ side: Int) -> Int { 12 + 5 * side }
    static func thigh(_ side: Int) -> Int { 18 + 4 * side }
    static func shin(_ side: Int) -> Int { 19 + 4 * side }
    static func foot(_ side: Int) -> Int { 20 + 4 * side }
    static func toe(_ side: Int) -> Int { 21 + 4 * side }

    /// The channel index of a bone's channel, or nil when the bone does not have it.
    static func index(_ bone: FigureClip.Bone, _ channel: FigureClip.Channel) -> Int? {
        guard bone.channels.contains(channel) else { return nil }
        let first = firstChannel[bone]!
        return channel == .y ? first + 1 : first
    }

    /// Each channel's bone (for masks).
    static let bone: [FigureClip.Bone] = FigureClip.Bone.allCases.flatMap { b in b.moves ? [b, b] : [b] }

    private static let firstChannel: [FigureClip.Bone: Int] = {
        var map: [FigureClip.Bone: Int] = [:]
        var next = 0
        for b in FigureClip.Bone.allCases {
            map[b] = next
            next += b.moves ? 2 : 1
        }
        return map
    }()

    var values = [Double](repeating: 0, count: count)

    subscript(_ channel: Int) -> Double {
        get { values[channel] }
        set { values[channel] = newValue }
    }
}

/// A foot on its support as the walk's stance model has it (the lab's contact): the flat-heel point (where the heel would
/// touch if the sole were flat) and the roll from the support's angle (+ toes up, turning about the heel; − heel up, turning
/// about the ball with the toe flat).
struct FootContact: Sendable, Equatable {
    var x: Double
    var y: Double
    var roll: Double
}

/// The action player's kinematics (the lab's `kin`) on one body's skeleton `K`: channels to joints and back, foot contacts, and
/// IK that blends angles so bone lengths never change. Lab space; `tangent` is the ground's slope (the ground is y = x ·
/// tangent). One pointer: a player makes one wherever it needs one (`FigureActionPlayer.kin`).
struct ClipKinematics: Sendable {
    let K: RigSkeleton

    init(_ skeleton: RigSkeleton) {
        K = skeleton
    }

    /// The reference figure's.
    static let reference = ClipKinematics(.reference)

    /// Direction a → b from straight up, + forward (degrees).
    static func angleUp(_ a: Vec2, _ b: Vec2) -> Double { atan2(b.x - a.x, b.y - a.y) / RigMath.degree }
    /// Direction a → b from straight down, + forward (degrees).
    static func angleDown(_ a: Vec2, _ b: Vec2) -> Double { atan2(b.x - a.x, a.y - b.y) / RigMath.degree }
    /// An angle difference in [−180, 180).
    static func wrap(_ d: Double) -> Double {
        (d.truncatingRemainder(dividingBy: 360) + 540).truncatingRemainder(dividingBy: 360) - 180
    }

    /// Forward kinematics (the lab's `kin.fk`): the joints of a channel pose. The scarf is left empty (the player hangs it on
    /// the final pose), the legs miss nothing and the arms do not bow.
    func forward(_ p: ChannelPose, tangent: Double) -> LabJoints {
        typealias C = ChannelPose
        let rootX = p[C.rootX]
        let hip = Vec2(x: rootX + p[C.hipX], y: rootX * tangent + p[C.rootY] + p[C.hipY])
        let l1 = p[C.pelvis], l2 = l1 + p[C.chest], l3 = l2 + p[C.neck], headAngle = l3 + p[C.head]
        let spineMid = hip + RigMath.up(l1, K.pelvis), neck = spineMid + RigMath.up(l2, K.chest)
        let headBase = neck + RigMath.up(l3, K.neck), head = headBase + RigMath.up(headAngle, K.headLength)
        let chest = RigSkeleton.Frame(origin: spineMid, tip: neck)
        let legs = Sides(0, 1).map { i -> LabJoints.Leg in
            let th = p[C.thigh(i)], sh = th - p[C.shin(i)], knee = hip + RigMath.down(th, K.thigh)
            return LabJoints.Leg(knee: knee, ankle: knee + RigMath.down(sh, K.shin), pitch: sh + p[C.foot(i)], toe: p[C.toe(i)], miss: 0)
        }
        let arms = Sides(0, 1).map { i -> LabJoints.Arm in
            let local = K.shoulderLocal[i], drawn = K.arms[i]
            let shoulder = chest.point(a: local.x + p[C.shoulderY(i)], b: local.y - p[C.shoulderX(i)])
            let a0 = p[C.upperArm(i)] - l2, a1 = a0 + p[C.forearm(i)], a2 = a1 + p[C.hand(i)]
            let elbow = shoulder + RigMath.down(a0, drawn.upperArm), wrist = elbow + RigMath.down(a1, drawn.forearm)
            return LabJoints.Arm(shoulder: shoulder, elbow: elbow, wrist: wrist, hand: wrist + RigMath.down(a2, K.hand), bow: 0)
        }
        return LabJoints(hip: hip, spineMid: spineMid, neck: neck, headBase: headBase, head: head, headAngle: headAngle,
                         legs: legs, arms: arms, tail: [], tailAngles: [], groundY: rootX * tangent, phase: 0, originX: rootX, tangent: tangent)
    }

    /// The channels of any joints (the lab's `kin.decompose`), with the root at `rootX` on the ground: the walk's and the
    /// stand's poses decompose exactly, so procedural motion and clips blend bone by bone.
    func decompose(_ j: LabJoints, rootX: Double, tangent: Double) -> ChannelPose {
        typealias C = ChannelPose
        var p = ChannelPose()
        p[C.rootX] = rootX
        p[C.rootY] = 0
        p[C.hipX] = j.hip.x - rootX
        p[C.hipY] = j.hip.y - rootX * tangent
        let l1 = Self.angleUp(j.hip, j.spineMid), l2 = Self.angleUp(j.spineMid, j.neck)
        let l3 = Self.angleUp(j.neck, j.headBase), headAngle = Self.angleUp(j.headBase, j.head)
        p[C.pelvis] = l1
        p[C.chest] = l2 - l1
        p[C.neck] = l3 - l2
        p[C.head] = headAngle - l3
        let chest = RigSkeleton.Frame(origin: j.spineMid, tip: j.neck)
        for i in 0...1 {
            let leg = j.legs[i], th = Self.angleDown(j.hip, leg.knee), sh = Self.angleDown(leg.knee, leg.ankle)
            p[C.thigh(i)] = th
            p[C.shin(i)] = Self.wrap(th - sh)
            p[C.foot(i)] = Self.wrap(leg.pitch - sh)
            p[C.toe(i)] = leg.toe
            let arm = j.arms[i], local = chest.local(arm.shoulder), rest = K.shoulderLocal[i]
            p[C.shoulderX(i)] = rest.y - local.b
            p[C.shoulderY(i)] = local.a - rest.x
            let a0 = Self.angleDown(arm.shoulder, arm.elbow), a1 = Self.angleDown(arm.elbow, arm.wrist), a2 = Self.angleDown(arm.wrist, arm.hand)
            p[C.upperArm(i)] = a0 + l2
            p[C.forearm(i)] = Self.wrap(a1 - a0)
            p[C.hand(i)] = Self.wrap(a2 - a1)
        }
        return p
    }

    /// A foot in the air turns about a pivot that moves smoothly from the ball to the heel within a band of degrees around
    /// flat (0 itself excepted), so a roll crossing 0 while it changes moves the ankle with no break in its velocity (the lab's
    /// `PIVOT_BAND`, `PIVOT_LIFT`, `pivotWidth`): the band grows from 0 with the flat-heel point on the ground (a foot on the
    /// ground pivots on its heel or its ball exactly, as before) to `pivotBand` degrees at `pivotLift` units above it.
    static let pivotBand = 15.0

    /// The band's width at `lift` above the ground; full at the skeleton's `pivotLift` (0.06 units on the reference, scaled by
    /// another body's legs).
    func pivotWidth(lift: Double) -> Double { lift > 0 ? Self.pivotBand * RigMath.smoother(lift / K.pivotLift) : 0 }

    /// The ankle's offset from the flat-heel point at `roll` for a band of width `w` (0: the heel or the ball as before), and the
    /// toe's bend (the lab's `footOffset`).
    func footOffset(_ roll: Double, support th: Double, width w: Double) -> (offset: Vec2, toe: Double) {
        let pitch = th + roll
        let along = Vec2(x: cos(th * RigMath.degree), y: sin(th * RigMath.degree)) * (K.heel + K.ball)
        if roll == 0 || !(abs(roll) < w) {
            if roll >= 0 { return (RigMath.rotate(Vec2(x: K.heel, y: K.ankleHeight), pitch), 0) }
            return (along + RigMath.rotate(Vec2(x: -K.ball, y: K.ankleHeight), pitch), -roll)
        }
        let s = RigMath.smoother((roll + w) / (2 * w))
        let h = RigMath.rotate(Vec2(x: K.heel, y: K.ankleHeight), pitch), b = along + RigMath.rotate(Vec2(x: -K.ball, y: K.ankleHeight), pitch)
        return (Vec2(x: b.x + (h.x - b.x) * s, y: b.y + (h.y - b.y) * s), -roll * (1 - s))
    }

    /// The foot for a contact on a support of angle `th` (degrees) (the lab's `footFromContact`); `tangent`: the ground's.
    func foot(_ c: FootContact, support th: Double, ground tangent: Double) -> WalkSolver.Foot {
        let pitch = th + c.roll, heel = Vec2(x: c.x, y: c.y)
        let w = c.roll != 0 ? pivotWidth(lift: c.y - c.x * tangent) : 0
        if abs(c.roll) < w {
            let f = footOffset(c.roll, support: th, width: w)
            return WalkSolver.Foot(ankle: heel + f.offset, pitch: pitch, toe: f.toe)
        }
        if c.roll >= 0 {
            return WalkSolver.Foot(ankle: heel + RigMath.rotate(Vec2(x: K.heel, y: K.ankleHeight), pitch), pitch: pitch, toe: 0)
        }
        let ball = heel + Vec2(x: cos(th * RigMath.degree), y: sin(th * RigMath.degree)) * (K.heel + K.ball)
        return WalkSolver.Foot(ankle: ball + RigMath.rotate(Vec2(x: -K.ball, y: K.ankleHeight), pitch), pitch: pitch, toe: -c.roll)
    }

    /// A leg's contact on a support of angle `th` (the lab's `contactOf`); `tangent`: the ground's. On the ground as before; in
    /// the air the band depends on the contact being found, so eight steps of fixed-point iteration from the pivot outside the
    /// band find it (within 0.003 px of the contact the foot was made from).
    func contact(_ leg: LabJoints.Leg, support th: Double, ground tangent: Double) -> FootContact {
        let roll = leg.pitch - th
        var h: Vec2
        if roll >= 0 {
            h = leg.ankle - RigMath.rotate(Vec2(x: K.heel, y: K.ankleHeight), leg.pitch)
        } else {
            let ball = leg.ankle - RigMath.rotate(Vec2(x: -K.ball, y: K.ankleHeight), leg.pitch)
            h = ball - Vec2(x: cos(th * RigMath.degree), y: sin(th * RigMath.degree)) * (K.heel + K.ball)
        }
        if roll != 0 && abs(roll) < pivotWidth(lift: h.y - h.x * tangent) {
            for _ in 0..<8 { h = leg.ankle - footOffset(roll, support: th, width: pivotWidth(lift: h.y - h.x * tangent)).offset }
        }
        return FootContact(x: h.x, y: h.y, roll: roll)
    }

    /// Leg `i` towards `foot` with weight `w` (the lab's `legTo`): the IK's thigh and shin angles blend with the FK ones; the
    /// knee always bends forward.
    func leg(_ j: inout LabJoints, _ i: Int, to foot: WalkSolver.Foot, weight w: Double, soft: Double) {
        let leg = j.legs[i], s = RigMath.twoBoneIK(root: j.hip, target: foot.ankle, K.thigh, K.shin, bend: 1, soft: soft)
        let th0 = Self.angleDown(j.hip, leg.knee), sh0 = Self.angleDown(leg.knee, leg.ankle)
        let th = th0 + Self.wrap(Self.angleDown(j.hip, s.mid) - th0) * w, sh = sh0 + Self.wrap(Self.angleDown(s.mid, s.end) - sh0) * w
        let knee = j.hip + RigMath.down(th, K.thigh), ankle = knee + RigMath.down(sh, K.shin)
        j.legs[i] = LabJoints.Leg(knee: knee, ankle: ankle, pitch: RigMath.lerp(leg.pitch, foot.pitch, w),
                                  toe: RigMath.lerp(leg.toe, foot.toe, w), miss: (ankle - foot.ankle).length * w)
    }

    /// Arm `i`'s wrist towards `target` with weight `w` (the lab's `armTo`): the elbow takes the solution nearer the FK elbow,
    /// or (version 2, `fold`) the one whose forearm folds forward (as a positive `farm.rot`) or back; the hand keeps its angle
    /// to the forearm.
    func arm(_ j: inout LabJoints, _ i: Int, to target: Vec2, weight w: Double, soft: Double, fold: FigureClip.Fold? = nil) {
        let arm = j.arms[i], drawn = K.arms[i]
        let s: (mid: Vec2, end: Vec2)
        if let fold {
            let s1 = RigMath.twoBoneIK(root: arm.shoulder, target: target, drawn.upperArm, drawn.forearm, bend: 1, soft: soft)
            let m = s1.mid - arm.shoulder, e = s1.end - s1.mid
            let counterclockwise = m.x * e.y - m.y * e.x > 0
            s = counterclockwise == (fold == .forward)
                ? s1 : RigMath.twoBoneIK(root: arm.shoulder, target: target, drawn.upperArm, drawn.forearm, bend: -1, soft: soft)
        } else {
            let s1 = RigMath.twoBoneIK(root: arm.shoulder, target: target, drawn.upperArm, drawn.forearm, bend: 1, soft: soft)
            let s2 = RigMath.twoBoneIK(root: arm.shoulder, target: target, drawn.upperArm, drawn.forearm, bend: -1, soft: soft)
            s = (s1.mid - arm.elbow).length <= (s2.mid - arm.elbow).length ? s1 : s2
        }
        let a00 = Self.angleDown(arm.shoulder, arm.elbow), a10 = Self.angleDown(arm.elbow, arm.wrist), a20 = Self.angleDown(arm.wrist, arm.hand)
        let a0 = a00 + Self.wrap(Self.angleDown(arm.shoulder, s.mid) - a00) * w, a1 = a10 + Self.wrap(Self.angleDown(s.mid, s.end) - a10) * w
        let elbow = arm.shoulder + RigMath.down(a0, drawn.upperArm), wrist = elbow + RigMath.down(a1, drawn.forearm)
        j.arms[i] = LabJoints.Arm(shoulder: arm.shoulder, elbow: elbow, wrist: wrist,
                                  hand: wrist + RigMath.down(a1 + Self.wrap(a20 - a10), K.hand), bow: arm.bow)
    }

    /// Version 2 (the lab's `armReach`): arm `i` towards `target` with weight `w`, generalising `arm`: `hand` lands the hand's
    /// end (0.2 past the wrist) instead of the wrist; `rot` (degrees from straight down, + forward, in the world) sets the
    /// hand's angle, blended by `w`; without it the hand keeps its angle to the forearm; `fold` fixes the elbow's side.
    func reach(_ j: inout LabJoints, _ i: Int, to target: Vec2, weight w: Double, soft: Double, hand: Bool, rot: Double?,
                      fold: FigureClip.Fold?) {
        let start = j.arms[i]
        let a20 = Self.angleDown(start.wrist, start.hand), a10 = Self.angleDown(start.elbow, start.wrist)
        var wristTarget = target
        if hand, let rot {
            wristTarget = target - RigMath.down(rot, K.hand)
        } else if hand {
            // The hand turns with the forearm, so find the wrist whose hand lands on the target.
            for _ in 0..<4 {
                var trial = j
                arm(&trial, i, to: wristTarget, weight: 1, soft: soft, fold: fold)
                wristTarget = target - (trial.arms[i].hand - trial.arms[i].wrist)
            }
        }
        arm(&j, i, to: wristTarget, weight: w, soft: soft, fold: fold)
        if let rot {
            let b = j.arms[i], h0 = Self.angleDown(b.elbow, b.wrist) + Self.wrap(a20 - a10), h = h0 + Self.wrap(rot - h0) * w
            j.arms[i].hand = b.wrist + RigMath.down(h, K.hand)
        }
    }

    /// The folds (degrees, either way) over which a clip's bow fades out (`bowRoom`).
    static let bowFold: ClosedRange<Double> = 95...115

    /// The share of its bow arm `a` keeps (15 November 2026; the lab's `bowRoom`): a folded arm does not bow. The bow (the
    /// follow-through's `bow`, up to 0.06 units, drawn by the flex) bends a limb's drawn curve sideways at its middle; on an arm
    /// folded past about 115 degrees that middle lies in the fold and the bowed curve crosses itself there, so the sleeve's strips
    /// tear open as the arm swings (the older man's far arm as his yawning hand comes down, 364 px of hole on Home; the reference's
    /// near arm as the seated yawn's hand goes back to its knee on the steepest tier, 153 px); a fast swing at a fixed fold tears
    /// nowhere below about 115 degrees and does from about 120, and tears nowhere with the bow off. All of it up to `bowFold`'s
    /// lower bound, none from its upper bound.
    static func bowRoom(_ a: LabJoints.Arm) -> Double {
        let u = a.elbow - a.shoulder, v = a.wrist - a.elbow
        let fold: Double = abs(atan2(u.x * v.y - u.y * v.x, u.x * v.x + u.y * v.y)) / RigMath.degree
        guard fold > bowFold.lowerBound else { return 1 }
        return 1 - RigMath.smoother((fold - bowFold.lowerBound) / (bowFold.upperBound - bowFold.lowerBound))
    }

    // MARK: A hand resting on a leg

    /// What a hand resting on a leg may ask of its arm (14 November 2026, "the seat is broken for the grown-up"): the upper arm no
    /// further back of straight down than `maxElbowBack` degrees and the elbow no sharper than `minElbowAngle`. A target on the thigh
    /// was authored on the child; on a body whose thigh is long beside its trunk, and on a slope that turns the thigh up towards the
    /// chest (the seat's knees rise with the ground), the knee comes so near the shoulder that the two-bone arm folds shut and throws
    /// its elbow out behind the back, level with the shoulder (the grown-up from 5 degrees up: the elbow 56 to 90 degrees back of down
    /// at 26 to 40 degrees, the wrist 0.11 to 0.28 of the arm's length from the shoulder; the older man on 18 degrees at 29 to 37
    /// degrees): the strips of a limb folded that far fan out at the elbow and the shoulder, a yellow hood behind the shoulder, a
    /// fringe on the sleeve, an arm that reads as a broken one. The child's seat is within both limits (its steepest, on 18 degrees,
    /// is 53 degrees back and 45 degrees of elbow), so it is as it was. (The elbow's floor was tried at 44, 48 and 52 degrees: the
    /// older man's far arm, which `sit_ground_up` holds on its knee for the first 0.4 s while the back leans, fans out at the
    /// elbow below some 50 degrees, up to 420 hole px for about four frames at 40, and 9 px at 52; but at 52 the seat's look up
    /// and look around on 18 degrees pop the near hand by 50 px in a frame, where the arm's reachable carries are not one
    /// stretch. Held at 40; the rise's far hand is the other lane's key.)
    static let maxElbowBack = 56.0
    static let minElbowAngle = 40.0
    /// The most the elbow of a hand resting on a leg or below the shoulder may lie in front of straight down (degrees; `resting(onLeg:)`
    /// and `opened`): 75 leaves it 15 degrees under the shoulder's level. Past it the far arm's upper arm stood up level with the neck
    /// while its hand crossed to the knee that had come up (the grown-up in the lowering at 6.2 s, 14 November 2026: the arm folded
    /// shut with the elbow thrown forward and up, then its hand popped 1.5 lab units in one frame), where only a push back of down
    /// had been limited. The hand is carried down the shin instead, smoothly.
    static let maxElbowFront = 75.0

    /// The hips' heights (lab units over the ground, on the reference's leg) between which a figure goes from seated to standing:
    /// at `seated` and under the seat's rules apply fully, from `standing` up not at all (a walk and a run never go under). One
    /// pair, named (20 November 2026, the outside review's F-16): `seatedShare(_:)` here, the coat's hang (`FigureSkin`, on the
    /// height as it is, not scaled by the body's leg) and the seated hip's height in the retargeting (`ClipRetarget`, on the
    /// reference's authored heights); the lab's rig.js has the same numbers.
    static let seatedHips: (seated: Double, standing: Double) = (0.5, 1.7)

    /// How seated `j` is, 0 standing to 1 on the ground, by its hips' height over the ground under them against the body's leg
    /// (the thresholds are the reference's; a body of another size scales them, the lab's `RT.k`).
    func seatedShare(_ j: LabJoints) -> Double {
        let body = K.leg / RigSkeleton.reference.leg
        return 1 - RigMath.ramp((j.hip.y - (j.groundY + j.tangent * (j.hip.x - j.originX))) / body, Self.seatedHips.seated, Self.seatedHips.standing)
    }

    /// How far the arm `i` that reaches `point` (as `reach` does, with `hand`, `rot` and `fold`) is inside the limits, in degrees
    /// (negative: outside): the elbow's angle over its floor (`minElbowAngle`), the upper arm's turn back of straight down under
    /// its ceiling (`maxElbowBack`) and forward of it under `maxElbowFront`. Continuous in the point. The one measure
    /// `resting(onLeg:)` and `opened` hold a hand to (written twice until 20 November 2026, the outside review's F-18).
    func armLimitMargin(_ point: Vec2, arm i: Int, hand: Bool, rot: Double?, fold: FigureClip.Fold?, soft: Double, _ j: LabJoints) -> Double {
        var trial = j
        reach(&trial, i, to: point, weight: 1, soft: soft, hand: hand, rot: rot, fold: fold)
        let a = trial.arms[i], upper = a.shoulder - a.elbow, fore = a.wrist - a.elbow, e = a.elbow - a.shoulder   // y up
        let cosElbow = upper.dot(fore) / max(upper.length * fore.length, 1e-9)
        let angle = acos(max(-1, min(1, cosElbow))) / RigMath.degree
        let back = atan2(-e.x, -e.y) / RigMath.degree   // 0 straight down, 90 level behind, negative forward of down
        return min(angle - Self.minElbowAngle, Self.maxElbowBack - back, back + Self.maxElbowFront)
    }

    /// `target`, a hand's goal in a leg's space (`thigh0`, `shin0`, `thigh1`, `shin1`), kept where the arm `i` that reaches it (as
    /// `reach` will, with the same `hand`, `rot` and `fold`) stays within those limits: otherwise the target is carried round the
    /// knee until it lies along the shin, then down the shin (at most its length), the way a hand resting on a raised knee comes to
    /// rest on the shin when the knee is too near the chest. The least carry that holds the limits; none for a target that already
    /// does (every pose of the child), so the carry grows from nothing as the slope steepens and no pose pops. About proportions
    /// only: the bones' lengths and the body's own knee, shin and shoulder. The legs are solved before the hands, so `j` has the knee
    /// and the ankle. Other spaces: `target`. Only as the hips come down (`share`, as `opened`'s: 0 from 1.7 lab units of hip height
    /// up, 1 under 0.5, on the reference's leg), since the merge of 17 November 2026: a standing figure's hands on its knees (the
    /// recovering stand's `hands_on_knees_once`, bent over) were carried round the knee, the palms off the thighs and a 50 px pop.
    ///
    /// On a downhill (Go's −6 degrees since SceneEngine 3.14.0, 2 December 2026) the way runs straight from the target to the same
    /// end, down the front of the shin. There the grown-up's knee drops away from his chest, and round the knee the limits held on
    /// a stretch that opened and closed as he breathed (its best point from 8 degrees inside them to 16 outside), so the least carry
    /// jumped between that stretch and the shin: his hands 86 and 119 px in one frame. Along the straight way the margin rises from
    /// the target and crosses zero once in every pose of his seat (sitting down, resting and standing up, on −3 and −6 degrees), so
    /// the carry moves with the pose and his hands rest near his knees. Level ground and uphill keep the way round the knee.
    func resting(onLeg target: Vec2, space: FigureClip.Space, arm i: Int, hand: Bool, rot: Double?, fold: FigureClip.Fold?, soft: Double,
                 _ j: LabJoints) -> Vec2 {
        let leg: LabJoints.Leg
        switch space {
        case .thigh0, .shin0: leg = j.legs.near
        case .thigh1, .shin1: leg = j.legs.far
        default: return target
        }
        let share = seatedShare(j)
        guard share > 0 else { return target }
        func margin(_ point: Vec2) -> Double { armLimitMargin(point, arm: i, hand: hand, rot: rot, fold: fold, soft: soft, j) }
        guard margin(target) < 0 else { return target }
        let thigh = leg.knee - j.hip, shin = leg.ankle - leg.knee
        guard thigh.length > 1e-9, shin.length > 1e-9 else { return target }
        let turn = atan2(thigh.cross(shin), thigh.dot(shin)) / RigMath.degree   // from the thigh's direction to the shin's
        let offset = target - leg.knee, along = shin.normalized
        func carried(_ m: Double) -> Vec2 {   // 0...1: round the knee; 1...2: down the shin
            leg.knee + RigMath.rotate(offset, turn * min(m, 1)) + along * (max(m - 1, 0) * shin.length)
        }
        let straight = j.tangent < 0, end = carried(2)   // a downhill: the straight way
        func way(_ m: Double) -> Vec2 { straight ? RigMath.lerp(target, end, m / 2) : carried(m) }
        // The least carry that holds the limits: the first of 60 steps along the way that does, then bisected between it and the step
        // before, so it moves continuously within a stretch of poses (a bisection over the whole way found a far root where the
        // margin is not monotone, an 80 px pop of the hand in the seat's look around on 18 degrees).
        var low = 0.0, high = 2.0
        var found = false
        for step in 1...60 {
            let m = Double(step) / 30
            if margin(way(m)) >= 0 { low = Double(step - 1) / 30; high = m; found = true; break }
        }
        guard found else { return RigMath.lerp(target, end, share) }
        for _ in 0..<20 {
            let mid = 0.5 * (low + high)
            if margin(way(mid)) < 0 { low = mid } else { high = mid }
        }
        return RigMath.lerp(target, way(high), share)
    }

    /// A hand below its shoulder keeps its elbow below it too (14 November 2026: Roger, "it still looks like a puppet"; the lead's
    /// "the elbow that rises behind the back"). Seated on the ground or crouching, the near hand crosses close to the shoulder on its
    /// way from the ground behind him to his knee (and back as he rises), and a two-bone arm whose hand is that near the shoulder
    /// folds shut with the elbow thrown out behind the back level with the shoulder or above it: a yellow slab above the shoulder
    /// line (the grown-up in the lowering at 2.4 to 3.0 s, the older man's spikes behind the head). Same limits as `resting(onLeg:)`
    /// (the elbow no more than `maxElbowBack` degrees back of down, no sharper than `minElbowAngle`); when the arm that reaches
    /// `target` would break them the hand rests further out along the line from the shoulder, the least that holds them (the first of
    /// 30 steps, then bisected: continuous), and the more so the nearer the hips are to the ground (`share`: 0 from 1.7 lab units
    /// of hip height up, so every action on the feet is as it was, to 1 under 0.5). Only a hand whose target is below the shoulder.
    func opened(_ target: Vec2, arm i: Int, hand: Bool, rot: Double?, fold: FigureClip.Fold?, soft: Double, _ j: LabJoints) -> Vec2 {
        let share = seatedShare(j)
        let shoulder = j.arms[i].shoulder
        guard share > 0, target.y < shoulder.y else { return target }
        func margin(_ point: Vec2) -> Double { armLimitMargin(point, arm: i, hand: hand, rot: rot, fold: fold, soft: soft, j) }
        guard margin(target) < 0 else { return target }
        let line = target - shoulder, length = K.arms[i].upperArm + K.arms[i].forearm
        guard line.length > 1e-9 else { return target }
        let most = max(1, length / line.length)
        func pushed(_ m: Double) -> Vec2 { shoulder + line * m }
        var low = 1.0, high = most
        var found = false
        for step in 1...30 {
            let m = 1 + (most - 1) * Double(step) / 30
            if margin(pushed(m)) >= 0 { low = 1 + (most - 1) * Double(step - 1) / 30; high = m; found = true; break }
        }
        guard found else { return RigMath.lerp(target, pushed(most), share) }
        for _ in 0..<20 {
            let mid = 0.5 * (low + high)
            if margin(pushed(mid)) < 0 { low = mid } else { high = mid }
        }
        return RigMath.lerp(target, pushed(high), share)
    }

    // MARK: Rig v2: bone spaces and the look-at

    /// A bone's start and end joints (the lab's `boneEnds`), for the version 2 bone spaces.
    static func boneEnds(_ space: FigureClip.Space, _ j: LabJoints) -> (Vec2, Vec2)? {
        switch space {
        case .pelvis: (j.hip, j.spineMid)
        case .chest: (j.spineMid, j.neck)
        case .neck: (j.neck, j.headBase)
        case .head: (j.headBase, j.head)
        case .thigh0: (j.hip, j.legs.near.knee)
        case .thigh1: (j.hip, j.legs.far.knee)
        case .shin0: (j.legs.near.knee, j.legs.near.ankle)
        case .shin1: (j.legs.far.knee, j.legs.far.ankle)
        case .uarm0: (j.arms.near.shoulder, j.arms.near.elbow)
        case .uarm1: (j.arms.far.shoulder, j.arms.far.elbow)
        case .farm0: (j.arms.near.elbow, j.arms.near.wrist)
        case .farm1: (j.arms.far.elbow, j.arms.far.wrist)
        case .hand0: (j.arms.near.wrist, j.arms.near.hand)
        case .hand1: (j.arms.far.wrist, j.arms.far.hand)
        case .root, .ground, .seat: nil
        }
    }

    /// The same bone as drawn (the lab's `REST_BONE_J`).
    func restBoneEnds(_ space: FigureClip.Space) -> (Vec2, Vec2)? {
        switch space {
        case .pelvis: (K.restHip, K.restMid)
        case .chest: (K.restMid, K.restNeck)
        case .neck: (K.restNeck, K.restHeadBase)
        case .head: (K.restHeadBase, K.restHead)
        case .thigh0: (K.restHip, K.restKnees.near)
        case .thigh1: (K.restHip, K.restKnees.far)
        case .shin0: (K.restKnees.near, K.restAnkles.near)
        case .shin1: (K.restKnees.far, K.restAnkles.far)
        case .uarm0: (K.arms.near.shoulder, K.arms.near.elbow)
        case .uarm1: (K.arms.far.shoulder, K.arms.far.elbow)
        case .farm0: (K.arms.near.elbow, K.arms.near.wrist)
        case .farm1: (K.arms.far.elbow, K.arms.far.wrist)
        case .hand0: (K.arms.near.wrist, K.restHandEnd(0))
        case .hand1: (K.arms.far.wrist, K.restHandEnd(1))
        case .root, .ground, .seat: nil
        }
    }

    /// A bone space's frame (the lab's `boneFrame`): origin at the bone's start, y along it, x square to it towards its front
    /// (forward for the spine and the head when upright, forward for a limb hanging down).
    static func boneFrame(_ space: FigureClip.Space, _ j: LabJoints) -> Axes? {
        guard let (s, e) = Self.boneEnds(space, j) else { return nil }
        let u = (e - s).normalized
        let upright = space == .pelvis || space == .chest || space == .neck || space == .head
        return Axes(origin: s, u: u, f: upright ? Vec2(x: u.y, y: -u.x) : Vec2(x: -u.y, y: u.x))
    }

    /// The bone's world rotation from the drawn pose (degrees, counterclockwise +; the lab's `boneTurn`).
    func boneTurn(_ space: FigureClip.Space, _ j: LabJoints) -> Double {
        guard let (s, e) = Self.boneEnds(space, j), let (rs, re) = restBoneEnds(space) else { return 0 }
        return Self.wrap(atan2(e.y - s.y, e.x - s.x) / RigMath.degree - atan2(re.y - rs.y, re.x - rs.x) / RigMath.degree)
    }

    /// The eye for a pose of the head (the lab's `eyeAt`).
    func eye(headBase: Vec2, headAngle: Double) -> Vec2 {
        Axes(headBase, angle: headAngle).point(x: K.eyeLocal.x, y: K.eyeLocal.y)
    }

    /// The gaze's elevation for a head angle, degrees, + up (the lab's `gazeOf`).
    func gaze(_ headAngle: Double) -> Double { K.restHeadAngle - headAngle }

    /// The head look-at on the channels `p` (the lab's `lookAt`; pitch only, a side view cannot turn the head): the neck and
    /// the head turn so the gaze from the eye passes through the world point `target`, the head's axis kept within the look's
    /// range of the chest's, the neck taking its share of the turn; then the turn is applied with weight `w`. Returns the weight
    /// used (lower for a target behind the face), the elevation still missing at full weight (degrees, + the target is higher)
    /// and whether the eyes look up.
    func look(_ p: inout ChannelPose, neck neckPoint: Vec2, at target: Vec2, weight w: Double) -> (weight: Double, error: Double, eyesUp: Bool) {
        typealias C = ChannelPose
        let range = K.look
        let l2 = p[C.pelvis] + p[C.chest]
        var n = p[C.neck], h = p[C.head], used = w, error = 0.0
        for k in 0..<3 {
            let l3 = l2 + n, headAngle = l3 + h, e = eye(headBase: neckPoint + RigMath.up(l3, K.neck), headAngle: headAngle)
            let phi = atan2(target.y - e.y, target.x - e.x) / RigMath.degree
            if k == 0 { used = w * (1 - RigMath.smoother((abs(phi) - range.behind.0) / (range.behind.1 - range.behind.0))) }
            let q = RigMath.clamp(phi, -range.behind.0, range.behind.0)
            let want = RigMath.clamp(K.restHeadAngle - q, l2 + range.up, l2 + range.down), d = want - headAngle
            n += range.neck * d
            h += (1 - range.neck) * d
            error = q - gaze(want)
        }
        if used > 0 {
            p[C.neck] += (n - p[C.neck]) * used
            p[C.head] += (h - p[C.head]) * used
        }
        return (used, error, error > range.eyeUp)
    }

    /// The head's joints from the channels after a change to `neck.rot` or `head.rot` (the lab's `headFromChannels`).
    func headFromChannels(_ j: inout LabJoints, _ p: ChannelPose) {
        typealias C = ChannelPose
        let l1 = p[C.pelvis], l2 = l1 + p[C.chest], l3 = l2 + p[C.neck], headAngle = l3 + p[C.head]
        j.headBase = j.neck + RigMath.up(l3, K.neck)
        j.head = j.headBase + RigMath.up(headAngle, K.headLength)
        j.headAngle = headAngle
    }

    /// A frame for IK target spaces (the lab's `axes`): origin, up axis `u` at `angle` from straight up, forward axis `f`
    /// (`u` turned a quarter clockwise; +x when upright).
    struct Axes: Sendable, Equatable {
        let o: Vec2
        let u: Vec2
        let f: Vec2

        init(_ origin: Vec2, angle: Double) {
            o = origin
            u = RigMath.up(angle, 1)
            f = Vec2(x: u.y, y: -u.x)
        }

        init(origin: Vec2, u: Vec2, f: Vec2) {
            o = origin
            self.u = u
            self.f = f
        }

        func point(x: Double, y: Double) -> Vec2 { o + (f * x + u * y) }

        func local(_ p: Vec2) -> (x: Double, y: Double) {
            let d = p - o
            return (d.dot(f), d.dot(u))
        }
    }
}
