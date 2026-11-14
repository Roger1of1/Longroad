import Foundation

/// What an old man does with his stick when he sits on the ground (14 November 2026, Roger: "这个姿势还是穿透模型了 ... 目前这个还是像木偶一样").
/// Seated, the stick leans on his near shoulder: its tip is on the ground by his near foot, its shaft crosses in front of his knee
/// and chest, its handle rests on the top of the shoulder. The rule, by construction and not by constants (the lab's `seatTipX`,
/// `plantSeated`):
/// - the tip `P` is the point of the ground ahead of the seated hip whose distance to the shoulder's rest point is the stick's
///   own length, never behind the foremost ankle (`seatTipX`, from the seated pose of `sit_ground_idle`);
/// - in the lowering the tip is set down at `P` in the beat before the hips go back (the hip target's weight, `engage`: lifted a
///   little, an arc, not a slide), then stays on `P` in the ground until he stands; the stick's top travels the circle round `P`
///   from where the hand held it to the shoulder's rest point as the hips go down; the hand does not stay on the handle, it
///   slides down the shaft to the knee, never above the shoulder, never further than the arm reaches, and the rise is the
///   reverse;
/// - seated, the near arm is the clips' (the knee, the book): the stick stays where it is on the shoulder for resting and reading
///   alike (`release`: the near hand has a target in the chest's space).
extension RigSkeleton {
    /// What the player knows of the seat for one step: how far the hips are on their seat target (0 standing, 1 the seat: the
    /// weight of the clips' hip targets on the ground), how far the near arm is the clips' (a hand target in the chest's space:
    /// the book), and where on the ground the tip is set (the world x).
    struct SeatCane: Sendable, Equatable {
        var engage: Double
        var release: Double
        var tipX: Double
    }

    /// The handle's rest on the shoulder, in the chest's frame: up the chest from the shoulder's joint and forward.
    static let seatRestUp = 0.05
    static let seatRestForward = 0.08
    /// The tip beyond the foremost ankle at least (lab units).
    static let seatTipGap = 0.0
    /// The hand's place on the knee: up from the knee's joint.
    static let seatKneeUp = 0.07
    /// The arm's comfort while the hand slides on the shaft: no further than this share of its length from the shoulder, and
    /// the hand at least this share of its length below it.
    static let seatArmFar = 0.9
    static let seatHandBelow = 0.12
    /// The wrist's ceiling: never higher than the shoulder's joint less this share of the hip-to-shoulder length, along the trunk (0.4 for the fingers, a tenth more for the palm).
    static let seatHandCeiling = 0.5

    /// The shoulder's rest point for the stick's handle in the pose `j`.
    func seatRest(_ j: LabJoints) -> Vec2 {
        let up = (j.neck - j.spineMid).normalized
        return j.arms.near.shoulder + up * Self.seatRestUp + Vec2(x: up.y, y: -up.x) * Self.seatRestForward
    }

    /// Where on the ground (world x) the stick's tip is set for the seated pose `j`: the point ahead of the shoulder's rest point
    /// whose distance to it is the stick's length, but never nearer than `seatTipGap` beyond the foremost ankle. nil without a
    /// stick that plants.
    func seatTipX(_ j: LabJoints) -> Double? {
        guard hold?.plant != nil, propLength > 0 else { return nil }
        let rest = seatRest(j), t = j.tangent, length = propLength
        let ru = rest.y - t * rest.x
        let disc = (1 + t * t) * length * length - ru * ru
        guard disc > 0 else { return nil }
        let delta = (t * ru + disc.squareRoot()) / (1 + t * t)
        return max(rest.x + delta, max(j.legs.near.ankle.x, j.legs.far.ankle.x) + Self.seatTipGap)
    }

    /// The near arm and the stick in the pose `j` for a stand or a walk (`plan`, `walk`) and, down on the ground, the seat
    /// (`seat`): without a seat this is `plantArm` unchanged.
    func plantSeated(_ j: inout LabJoints, plan: PlantPlan?, seat: SeatCane?, walk w: Double, tangent: Double) {
        guard let seat, seat.engage > 0, let plant = hold?.plant, let q = plan else {
            plantArm(&j, plan: plan, walk: w, tangent: tangent)
            return
        }
        let free = j.arms.near
        let e = seat.engage, length = propLength
        // The tip: from the stand's spot to the seat's, lifted in an arc over the way.
        let h = plant.lift, dx = seat.tipX - q.x
        let x = RigMath.lerp(q.x, seat.tipX, e)
        let lift = RigMath.lerp(q.lift, 0, e) + 4 * e * (1 - e) * h * dx * dx / (dx * dx + h * h)
        let tip = Vec2(x: x, y: x * tangent + lift)
        // How far down he is: the hips' height over the ground, from standing (1.9) to the seat (0.45).
        let height = j.hip.y - (j.groundY + j.tangent * (j.hip.x - j.originX))
        let sink = RigMath.smoother(1 - RigMath.ramp(height, 0.45, 2.25))
        // The stick's lean towards the shoulder's rest point (the handle on the circle round the tip).
        let toRest = seatRest(j) - tip
        let aim = tip + toRest.normalized * length
        let seated = atan2(tip.x - aim.x, aim.y - tip.y)
        let tilt = RigMath.lerp(q.tilt, seated, sink)
        let planted = plantArm(&j, plan: PlantPlan(x: x, lift: lift, tilt: tilt), walk: w, tangent: tangent)
        // The lean (the arm's own while it holds the stick as the stand does; the seat's once he sinks, where the grip is near the
        // shoulder and `plantArm` fades into the drawn arm), the handle on that circle, and the hand's place on the shaft.
        let wrist = j.arms.near.wrist
        let f = sink > 0 || planted < 1 ? tilt : atan2(tip.x - wrist.x, wrist.y - tip.y)
        let top = Vec2(x: tip.x - length * sin(f), y: tip.y + length * cos(f))
        j.cane = LabJoints.Cane(tip: tip, grip: top)
        let along = (tip - top) * (1 / length)
        let drawn = arms.near, shoulder = j.arms.near.shoulder, reach = drawn.upperArm + drawn.forearm
        let trunk = shoulder - j.hip, axis = trunk.normalized, ceiling = Self.seatHandCeiling * trunk.length
        let knee = j.legs.near.knee + Vec2(x: 0, y: Self.seatKneeUp)
        let s = Self.handOnShaft(top: top, along: along, length: length, shoulder: shoulder, reach: reach, upper: drawn.upperArm,
                                 fore: drawn.forearm, knee: knee, share: sink, axis: axis, ceiling: ceiling)
        if s > 1e-9 || sink > 0 || planted < 1 {
            var grip = top + along * s
            // Where the arm cannot reach below the ceiling along the shaft (a shallow shaft on a steep slope), the hand comes off it by
            // how far it would be over the ceiling and rests under the shaft on the ceiling's line, forward of the shoulder as far
            // as the knee, never nearer than the elbow can fold: on the knee itself.
            let over = (grip - shoulder).dot(axis) + ceiling
            if over > 0 {
                let forward = Vec2(x: axis.y, y: -axis.x), near = (drawn.upperArm * drawn.upperArm + drawn.forearm * drawn.forearm - drawn.upperArm * drawn.forearm).squareRoot()
                let level = max(0, near * near - ceiling * ceiling).squareRoot()
                let far = max(level, (0.9 * reach) * (0.9 * reach) - ceiling * ceiling > 0 ? ((0.9 * reach) * (0.9 * reach) - ceiling * ceiling).squareRoot() : level)
                let ahead = RigMath.clamp((knee - shoulder).dot(forward), level, far)
                let rest = shoulder - axis * ceiling + forward * ahead
                grip = RigMath.lerp(grip, rest, RigMath.ramp(over, 0, 0.03))
            }
            let solved = RigMath.twoBoneIK(root: shoulder, target: grip, drawn.upperArm, drawn.forearm, bend: holdFold, soft: Self.plantReach.far)
            let turn = f - Double.pi / 2 - propDirection, direction = (drawn.wrist - drawn.elbow).normalized
            j.arms.near.elbow = solved.mid
            j.arms.near.wrist = solved.end
            j.arms.near.hand = solved.end + Self.turned(direction, turn) * self.hand
        }
        releaseArm(&j, free: free, share: seat.release)
    }

    /// The near arm blended from the one that holds the stick towards `free` (what the clips gave it) by `share`.
    func releaseArm(_ j: inout LabJoints, free: LabJoints.Arm, share w: Double) {
        guard w > 0 else { return }
        let held = j.arms.near
        j.arms.near = LabJoints.Arm(shoulder: held.shoulder, elbow: RigMath.lerp(held.elbow, free.elbow, w),
                                    wrist: RigMath.lerp(held.wrist, free.wrist, w), hand: RigMath.lerp(held.hand, free.hand, w),
                                    bow: RigMath.lerp(held.bow, free.bow, w))
    }

    /// How far down the shaft (lab units from the top) the hand holds the stick: `share` of the way to the point of the shaft
    /// nearest `knee`, but no nearer the top than puts the hand `seatHandBelow` of the arm under the shoulder, and no further from
    /// the shoulder than `seatArmFar` of the arm reaches (the reach before everything).
    static func handOnShaft(top: Vec2, along: Vec2, length: Double, shoulder: Vec2, reach: Double, upper: Double, fore: Double,
                            knee: Vec2, share: Double, axis: Vec2, ceiling: Double) -> Double {
        var s = RigMath.clamp((knee - top).dot(along), 0, length) * share
        // below the shoulder: the hand's y is top.y + s along.y
        if along.y < -1e-9 {
            let low = (top.y - (shoulder.y - Self.seatHandBelow * reach)) / -along.y
            s = max(s, low)
        }
        // below the ceiling: the hand's height along the trunk, (top − shoulder)·axis + s along·axis, at most −ceiling
        let drop = along.dot(axis)
        if drop < -1e-9 { s = max(s, (ceiling + (top - shoulder).dot(axis)) / -drop) }
        // where the top of the stick is nearer the shoulder than the elbow can fold (60 degrees), the hand holds it further down,
        // by how far the top is inside that (so the hand never jumps)
        let near = (upper * upper + fore * fore - upper * fore).squareRoot(), vv = (top - shoulder).length
        let bb = (top - shoulder).dot(along), inside = near * near - vv * vv + bb * bb
        if inside > 0 {
            let w = RigMath.ramp(near - vv, 0, 0.4 * near)
            s = max(s, w * max(0, -bb + inside.squareRoot()))
        }
        // within the arm's comfortable reach: |top − shoulder + s along| ≤ far
        let v = top - shoulder, b = v.dot(along), far = Self.seatArmFar * reach
        let disc = b * b - v.dot(v) + far * far
        if disc >= 0 {
            let root = disc.squareRoot()
            s = RigMath.clamp(s, -b - root, -b + root)
        } else {
            s = -b
        }
        return RigMath.clamp(s, 0, length)
    }
}

extension FigureActionPlayer {
    /// Where the stick's tip is set for the seat on the ground, as a world x of a clip that starts at the origin, for this body on
    /// this slope: from the seated pose of `sit_ground_idle` (`RigSkeleton.seatTipX`). nil for a body without a planted prop.
    static func seatTipOffset(parameters: WalkParameters, body: FigureBody) -> Double? {
        let skeleton = body.skeleton
        guard skeleton.hold?.plant != nil, let clip = FigureClipLibrary.bundled["sit_ground_idle"] else { return nil }
        let (frame, _) = stillFrame(of: clip, at: 0, parameters: parameters, seat: nil, front: 0, stripTolerance: FigureRig.defaultStripTolerance,
                                    body: body, probe: true)
        return skeleton.seatTipX(frame.joints)
    }

    /// The seat for one step from the targets in play (`TargetSample`): nil when none of them is a ground hip target.
    static func seatCane(_ targets: [TargetSample], anchor: (TargetSample) -> Double, tipOffset: () -> Double?) -> RigSkeleton.SeatCane? {
        var engage = 0.0, release = 0.0, best = 0.0, anchorX = 0.0
        for s in targets {
            if s.effector == .hip && s.space == .ground {
                engage += s.weight
                if s.weight > best {
                    best = s.weight
                    anchorX = anchor(s)
                }
            }
            if s.effector == .hand0 && s.space == .chest { release += s.weight }
        }
        guard engage > 0, let offset = tipOffset() else { return nil }
        return RigSkeleton.SeatCane(engage: min(1, engage), release: min(1, release), tipX: anchorX + offset)
    }
}
