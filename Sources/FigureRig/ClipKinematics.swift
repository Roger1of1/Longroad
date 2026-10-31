import Foundation

/// A pose as channels (FORMAT.md, "Skeleton"): root and hip translation, the shoulders' offsets and one angle per other bone,
/// each absolute in its parent's frame, so the walk's and the stand's poses decompose into the same channels and a clip blends
/// with them bone by bone.
struct ChannelPose: Sendable, Equatable {
    var values = [Double](repeating: 0, count: ClipChannel.count)

    subscript(channel: ClipChannel) -> Double {
        get { values[channel.rawValue] }
        set { values[channel.rawValue] = newValue }
    }
}

/// A foot on its support as the walk's stance model has it: the flat-heel point (where the heel would touch if the sole were
/// flat) and the roll from the support's angle (+ toes up, turning about the heel; − heel up, turning about the ball).
struct FootContact: Sendable, Equatable {
    var x: Double
    var y: Double
    var roll: Double
}

/// The action player's kinematics (the lab's `kin`: `fk`, `decompose`, `footFromContact`, `contactOf`, `legTo`, `armTo`), in
/// lab space on a ground of slope `slope` degrees.
struct ClipKinematics: Sendable {
    typealias K = RigSkeleton

    let slope: Double
    let tangent: Double

    init(slope: Double) {
        self.slope = slope
        tangent = tan(slope * RigMath.degree)
    }

    func groundY(_ x: Double) -> Double { x * tangent }

    /// Direction a → b from straight up, + forward (degrees).
    static func angleUp(_ a: Vec2, _ b: Vec2) -> Double { atan2(b.x - a.x, b.y - a.y) / RigMath.degree }
    /// Direction a → b from straight down, + forward (degrees).
    static func angleDown(_ a: Vec2, _ b: Vec2) -> Double { atan2(b.x - a.x, a.y - b.y) / RigMath.degree }
    /// An angle difference in [−180, 180).
    static func wrap(_ d: Double) -> Double {
        ((d.truncatingRemainder(dividingBy: 360)) + 540).truncatingRemainder(dividingBy: 360) - 180
    }

    /// Channels to joints. The scarf (`tail`) is left empty for `ClipScarf` to hang; `groundY` is the ground under the root.
    func joints(_ p: ChannelPose) -> LabJoints {
        let rootX = p[.rootX]
        let hip = Vec2(x: rootX + p[.hipX], y: groundY(rootX) + p[.rootY] + p[.hipY])
        let l1 = p[.pelvis], l2 = l1 + p[.chest], l3 = l2 + p[.neck], headAngle = l3 + p[.head]
        let spineMid = hip + RigMath.up(l1, K.pelvis), neck = spineMid + RigMath.up(l2, K.chest)
        let headBase = neck + RigMath.up(l3, K.neck), head = headBase + RigMath.up(headAngle, K.headLength)
        let chest = RigSkeleton.Frame(origin: spineMid, tip: neck)
        let legs = Sides(0, 1).map { i -> LabJoints.Leg in
            let th = p[.thigh(i)], sh = th - p[.shin(i)], knee = hip + RigMath.down(th, K.thigh)
            return LabJoints.Leg(knee: knee, ankle: knee + RigMath.down(sh, K.shin), pitch: sh + p[.foot(i)], toe: p[.toe(i)], miss: 0)
        }
        let arms = Sides(0, 1).map { i -> LabJoints.Arm in
            let local = K.shoulderLocal[i], drawn = K.arms[i]
            let shoulder = chest.point(a: local.x + p[.shoulderY(i)], b: local.y - p[.shoulderX(i)])
            let a0 = p[.uarm(i)] - l2, a1 = a0 + p[.farm(i)], a2 = a1 + p[.hand(i)]
            let elbow = shoulder + RigMath.down(a0, drawn.upperArm), wrist = elbow + RigMath.down(a1, drawn.forearm)
            return LabJoints.Arm(shoulder: shoulder, elbow: elbow, wrist: wrist, hand: wrist + RigMath.down(a2, 0.2), bow: 0)
        }
        return LabJoints(hip: hip, spineMid: spineMid, neck: neck, headBase: headBase, head: head, headAngle: headAngle,
                         legs: legs, arms: arms, tail: [], tailAngles: [], groundY: groundY(rootX), phase: 0, originX: rootX)
    }

    /// Joints (the walk's, the stand's) back to channels, with the root at `rootX`.
    func channels(_ j: LabJoints, rootX: Double) -> ChannelPose {
        var p = ChannelPose()
        p[.rootX] = rootX
        p[.rootY] = 0
        p[.hipX] = j.hip.x - rootX
        p[.hipY] = j.hip.y - groundY(rootX)
        let l1 = Self.angleUp(j.hip, j.spineMid), l2 = Self.angleUp(j.spineMid, j.neck)
        let l3 = Self.angleUp(j.neck, j.headBase), headAngle = Self.angleUp(j.headBase, j.head)
        p[.pelvis] = l1
        p[.chest] = l2 - l1
        p[.neck] = l3 - l2
        p[.head] = headAngle - l3
        let chest = RigSkeleton.Frame(origin: j.spineMid, tip: j.neck)
        for i in 0...1 {
            let leg = j.legs[i], th = Self.angleDown(j.hip, leg.knee), sh = Self.angleDown(leg.knee, leg.ankle)
            p[.thigh(i)] = th
            p[.shin(i)] = Self.wrap(th - sh)
            p[.foot(i)] = Self.wrap(leg.pitch - sh)
            p[.toe(i)] = leg.toe
            let arm = j.arms[i], local = chest.local(arm.shoulder), rest = K.shoulderLocal[i]
            p[.shoulderX(i)] = rest.y - local.b
            p[.shoulderY(i)] = local.a - rest.x
            let a0 = Self.angleDown(arm.shoulder, arm.elbow), a1 = Self.angleDown(arm.elbow, arm.wrist), a2 = Self.angleDown(arm.wrist, arm.hand)
            p[.uarm(i)] = a0 + l2
            p[.farm(i)] = Self.wrap(a1 - a0)
            p[.hand(i)] = Self.wrap(a2 - a1)
        }
        return p
    }

    /// The foot (ankle, pitch, toe) standing on `contact`, on a support of angle `support` (degrees).
    static func foot(_ c: FootContact, support th: Double) -> WalkSolver.Foot {
        let pitch = th + c.roll, heel = Vec2(x: c.x, y: c.y)
        if c.roll >= 0 {
            return WalkSolver.Foot(ankle: heel + RigMath.rotate(Vec2(x: K.heel, y: K.ankleHeight), pitch), pitch: pitch, toe: 0)
        }
        let ball = heel + Vec2(x: cos(th * RigMath.degree), y: sin(th * RigMath.degree)) * (K.heel + K.ball)
        return WalkSolver.Foot(ankle: ball + RigMath.rotate(Vec2(x: -K.ball, y: K.ankleHeight), pitch), pitch: pitch, toe: -c.roll)
    }

    /// Where a leg's foot stands, on a support of angle `support` (degrees).
    static func contact(_ leg: LabJoints.Leg, support th: Double) -> FootContact {
        let roll = leg.pitch - th
        if roll >= 0 {
            let h = leg.ankle - RigMath.rotate(Vec2(x: K.heel, y: K.ankleHeight), leg.pitch)
            return FootContact(x: h.x, y: h.y, roll: roll)
        }
        let ball = leg.ankle - RigMath.rotate(Vec2(x: -K.ball, y: K.ankleHeight), leg.pitch)
        let h = ball - Vec2(x: cos(th * RigMath.degree), y: sin(th * RigMath.degree)) * (K.heel + K.ball)
        return FootContact(x: h.x, y: h.y, roll: roll)
    }

    /// Leg `i` towards `foot` with weight `w`: the IK's thigh and shin angles blend with the FK ones, so the bones keep their
    /// lengths. The knee always bends forward.
    static func leg(_ j: inout LabJoints, _ i: Int, to foot: WalkSolver.Foot, weight w: Double, soft: Double) {
        let leg = j.legs[i], s = RigMath.twoBoneIK(root: j.hip, target: foot.ankle, K.thigh, K.shin, bend: 1, soft: soft)
        let th0 = angleDown(j.hip, leg.knee), sh0 = angleDown(leg.knee, leg.ankle)
        let th = th0 + wrap(angleDown(j.hip, s.mid) - th0) * w, sh = sh0 + wrap(angleDown(s.mid, s.end) - sh0) * w
        let knee = j.hip + RigMath.down(th, K.thigh), ankle = knee + RigMath.down(sh, K.shin)
        j.legs[i] = LabJoints.Leg(knee: knee, ankle: ankle, pitch: RigMath.lerp(leg.pitch, foot.pitch, w),
                                  toe: RigMath.lerp(leg.toe, foot.toe, w), miss: (ankle - foot.ankle).length * w)
    }

    /// Arm `i`'s wrist towards `target` with weight `w`; of the two solutions, the one whose elbow lies nearer the FK elbow.
    /// The hand keeps its angle to the forearm.
    static func arm(_ j: inout LabJoints, _ i: Int, to target: Vec2, weight w: Double, soft: Double) {
        let a = j.arms[i], drawn = K.arms[i]
        let s1 = RigMath.twoBoneIK(root: a.shoulder, target: target, drawn.upperArm, drawn.forearm, bend: 1, soft: soft)
        let s2 = RigMath.twoBoneIK(root: a.shoulder, target: target, drawn.upperArm, drawn.forearm, bend: -1, soft: soft)
        let s = (s1.mid - a.elbow).length <= (s2.mid - a.elbow).length ? s1 : s2
        let a00 = angleDown(a.shoulder, a.elbow), a10 = angleDown(a.elbow, a.wrist), a20 = angleDown(a.wrist, a.hand)
        let a0 = a00 + wrap(angleDown(a.shoulder, s.mid) - a00) * w, a1 = a10 + wrap(angleDown(s.mid, s.end) - a10) * w
        let elbow = a.shoulder + RigMath.down(a0, drawn.upperArm), wrist = elbow + RigMath.down(a1, drawn.forearm)
        j.arms[i] = LabJoints.Arm(shoulder: a.shoulder, elbow: elbow, wrist: wrist,
                                  hand: wrist + RigMath.down(a1 + wrap(a20 - a10), 0.2), bow: a.bow)
    }
}

/// A frame for IK target spaces: origin `o`, up axis `u` and forward axis `f` (u turned a quarter clockwise).
struct ClipAxes: Sendable {
    let o: Vec2
    let u: Vec2
    let f: Vec2

    init(origin: Vec2, angle: Double) {
        o = origin
        u = RigMath.up(angle, 1)
        f = Vec2(x: u.y, y: -u.x)
    }

    func point(_ x: Double, _ y: Double) -> Vec2 { o + (f * x + u * y) }

    func local(_ p: Vec2) -> Vec2 {
        let d = p - o
        return Vec2(x: d.dot(f), y: d.dot(u))
    }
}

/// The scarf tail on a final pose (the lab's `scarf`, as the walk solver runs it): the knot hangs on the chest; the tail sways
/// with the chest's acceleration and flutters in the wind.
struct ClipScarf: Sendable, Equatable {
    var tail = Spring()
    var lastChest: Vec2?
    var chestVelocity = Vec2.zero
    var chestAcceleration = Vec2.zero

    /// Hangs the tail on `j`, `dt` after the last call; `live`: the sway and flutter; `t`: the wind's clock.
    mutating func hang(_ j: inout LabJoints, dt: Double, live: Bool, t: Double) {
        typealias K = RigSkeleton
        let chest = RigSkeleton.Frame(origin: j.spineMid, tip: j.neck)
        let chestMid = (j.spineMid + j.neck) * 0.5
        if let last = lastChest, dt > 0 {
            let velocity = (chestMid - last) * (1 / dt)
            chestAcceleration = (velocity - chestVelocity) * (1 / dt)
            chestVelocity = velocity
        }
        lastChest = chestMid
        var sway = 0.0
        if live { sway = tail.step(to: RigMath.clamp(chestAcceleration.y * 0.9 - chestAcceleration.x * 0.5, -10, 10), halfLife: 0.18, dt: dt) }
        let chestTurn = atan2(chest.e1.y, chest.e1.x) - atan2(K.restChest.e1.y, K.restChest.e1.x)
        let base = atan2(K.restTailDirection.y, K.restTailDirection.x) + chestTurn
        var points = [chest.point(a: K.knotLocal.x, b: K.knotLocal.y)]
        var angles: [Double] = []
        for i in 0..<3 {
            let flutter = live ? 4 * sin(t * 2 * Double.pi * 1.4 - Double(i) * 0.9) : 0
            let a = base + ((sway + flutter) * Double(i + 1) / 3) * RigMath.degree
            angles.append(a)
            points.append(points[i] + Vec2(x: cos(a) * K.tailLength / 3, y: sin(a) * K.tailLength / 3))
        }
        j.tail = points
        j.tailAngles = angles
    }
}
