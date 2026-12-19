import Foundation

/// What an old man does with his stick when he sits on the ground (14 November 2026, Roger: "这个姿势还是穿透模型了 ... 目前这个还是像木偶一样").
/// Seated, the stick leans on his near shoulder. The rule, by construction and not by constants (the lab's `seatTipX`,
/// `plantSeated`):
/// - the tip stands just beyond the toes of the foremost foot, never further ahead than where the stick, taut, still reaches the
///   shoulder's rest point (`seatTipX`, from the seated pose of `sit_ground_idle`);
/// - the shaft lies on the top of the near shoulder, on the rest point between the shoulder's joint and the base of the neck,
///   behind the front of the collar; what is left of the stick's length runs on past the shoulder behind the neck, where the
///   collar and the head (drawn after the stick) cover it: the top never comes in front of the face;
/// - in the lowering the tip is set down at that place in the beat before the hips go back (the hip target's weight, `engage`:
///   lifted a little, an arc, not a slide) and then stays in the ground until he stands; the stick's top travels the circle round
///   the tip from where the hand held it to the line over the shoulder, early (by the time the hips are half way down), so it
///   never crosses the face; the hand keeps the stick the whole way: it holds the handle while he stands, slides down the shaft
///   to the knee as he sinks, never above the middle of the chest, and the rise is the reverse; while the hips are high the tip
///   is set no further from the shoulder than the arm can reach the stick;
/// - seated, the near arm is the clips' (the knee, the book): the stick stays where it is on the shoulder for resting and reading
///   alike (`release`: the near hand has a target in the chest's space, or in the head's: the seated yawn's hand at the mouth, since
///   the merge of the action pruning's packs, 17 November 2026, which play it on his tired seats).
/// - where the arm cannot reach the shaft below the ceiling, the hand is held on the ceiling's line and comes off the shaft towards
///   the knee over `seatHandOff` of how far it would be over it (17 November 2026: over 0.03 the hand jumped between the shaft and
///   the knee, 178 PSD px in a frame as he rose on the steep tier and 31 as his chest dropped in the doze).
extension RigSkeleton {
    /// What the player knows of the seat for one step: how far the hips are on their seat target (0 standing, 1 the seat: the
    /// weight of the clips' hip targets on the ground), how far the near arm is the clips' (a hand target in the chest's space:
    /// the book; or in the head's: the seated yawn), and where on the ground the tip is set (the world x).
    struct SeatCane: Sendable, Equatable {
        var engage: Double
        var release: Double
        var tipX: Double
    }

    /// The shaft's rest on the shoulder: this share of the way from the shoulder's joint to the base of the neck.
    static let seatRestAlong = 0.05
    /// The tip beyond the toes of the foremost foot (lab units).
    static let seatTipGap = 0.03
    /// The tip is set this much nearer than where the taut stick would just reach the rest point (the seat of a breath or a book is
    /// not the still's, by a few hundredths): the shaft then always reaches the shoulder.
    static let seatTipMargin = 0.15
    /// The stick's lean follows the hips' descent from the stand's to the shoulder's line over these hip heights (lab units: about half
    /// way down, 1.4, to the stand's 2.3); the hand's slide down the shaft over 2.25 to the seat's 0.45.
    static let seatLeanHeights = (from: 2.3, to: 1.4)
    /// While the hips are high the tip is set no further from the shoulder than the stick's length and this share of the arm's
    /// reach.
    static let seatTipReach = 0.8
    /// The tip is pinned (no longer limited by the reach) from this hip height down; the limit comes in over the 0.2 above it.
    static let seatPinHeight = 1.1
    /// The hand comes off the shaft to rest on the knee under it (the ceiling) only over these hip heights, from the crouch to the seat.
    static let seatHandDown = (from: 1.0, to: 0.6)
    /// The hand's place on the knee: up from the knee's joint.
    static let seatKneeUp = 0.07
    /// The arm's comfort while the hand slides on the shaft: no further than this share of its length from the shoulder, and
    /// the hand at least this share of its length below it.
    static let seatArmFar = 0.9
    static let seatHandBelow = 0.12
    /// The wrist's ceiling: never higher than the shoulder's joint less this share of the hip-to-shoulder length, along the trunk (0.4 for the fingers, a tenth more for the palm).
    static let seatHandCeiling = 0.5
    /// How far over the ceiling (lab units) the hand on the shaft would be for it to come off all the way to the knee; below that it
    /// is held on the ceiling's line between the two (17 November 2026; 0.03 before, a switch within a frame or two).
    static let seatHandOff = 0.4

    /// The shoulder's rest point for the stick's shaft in the pose `j`.
    func seatRest(_ j: LabJoints) -> Vec2 {
        RigMath.lerp(j.arms.near.shoulder, j.neck, Self.seatRestAlong)
    }

    /// The toes of a foot (world x): the shoe's front end, from the ankle along the sole.
    func toeX(_ leg: LabJoints.Leg) -> Double {
        let pitch = leg.pitch
        return leg.ankle.x + (footLength - heel) * cos(pitch) + ankleHeight * sin(pitch)
    }

    /// Where on the ground (world x) the stick's tip is set for the seated pose `j`: just beyond the toes of the foremost foot,
    /// but no further than the point of the ground ahead of the shoulder's rest point whose distance to it is the stick's length
    /// (past it the stick could not reach the shoulder). nil without a stick that plants.
    func seatTipX(_ j: LabJoints) -> Double? {
        guard hold?.plant != nil, propLength > 0 else { return nil }
        let toes = max(toeX(j.legs.near), toeX(j.legs.far)) + Self.seatTipGap
        let rest = seatRest(j), t = j.tangent, length = propLength
        let ru = rest.y - t * rest.x
        let disc = (1 + t * t) * length * length - ru * ru
        guard disc > 0 else { return toes }
        let delta = (t * ru + disc.squareRoot()) / (1 + t * t)
        return min(toes, rest.x + delta - Self.seatTipMargin)
    }

    /// The furthest the tip may stand (world x) for a shoulder at `shoulder`, on ground rising by `tangent` with the tip lifted by
    /// `lift` over it: the stick's length and `seatTipReach` of the arm from the shoulder.
    func seatTipCap(shoulder: Vec2, tangent t: Double, lift: Double) -> Double {
        let drawn = arms.near, far = propLength + Self.seatTipReach * (drawn.upperArm + drawn.forearm)
        let ry = lift - shoulder.y
        let a = 1 + t * t, b = -2 * shoulder.x + 2 * t * ry, c = shoulder.x * shoulder.x + ry * ry - far * far
        let disc = b * b - 4 * a * c
        guard disc > 0 else { return shoulder.x }
        return (-b + disc.squareRoot()) / (2 * a)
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
        let drawn = arms.near, shoulder = j.arms.near.shoulder, reach = drawn.upperArm + drawn.forearm
        // How far down he is: the hips' height over the ground, from standing (2.25) to the seat (0.45).
        let height = j.hip.y - (j.groundY + j.tangent * (j.hip.x - j.originX))
        // The tip: from the stand's spot to the seat's, lifted in an arc over the way; while the hips are high no further from the
        // shoulder than the arm can reach the stick (the shoulder goes back before it goes down).
        let h = plant.lift, dx = seat.tipX - q.x
        var x = RigMath.lerp(q.x, seat.tipX, e)
        let lift = RigMath.lerp(q.lift, 0, e) + 4 * e * (1 - e) * h * dx * dx / (dx * dx + h * h)
        let capped = RigMath.ramp(height, Self.seatPinHeight, Self.seatPinHeight + 0.2)
        x = RigMath.lerp(x, min(x, max(q.x, seatTipCap(shoulder: shoulder, tangent: tangent, lift: lift))), capped)
        let tip = Vec2(x: x, y: x * tangent + lift)
        let sink = RigMath.smoother(1 - RigMath.ramp(height, 0.45, 2.25))
        let lean = RigMath.smoother(1 - RigMath.ramp(height, Self.seatLeanHeights.to, Self.seatLeanHeights.from))
        // The stick's lean: towards the line over the shoulder's rest point (the top on the circle round the tip), as the hips go
        // down; where the arm could not reach the top at that lean, the stick leans on towards the shoulder (as `plantArm`'s does).
        let toRest = seatRest(j) - tip
        let aim = tip + toRest.normalized * length
        let seated = atan2(tip.x - aim.x, aim.y - tip.y)
        var tilt = RigMath.lerp(q.tilt, seated, lean)
        let dv = tip - shoulder
        let r0 = (Vec2(x: tip.x - length * sin(tilt), y: tip.y + length * cos(tilt)) - shoulder).length
        let k = Self.plantSoft * reach, hi = Self.plantReach.far * reach - k
        if r0 > hi {
            let over = r0 - hi
            tilt += ScarfModel.wrapRadians(atan2(dv.x, -dv.y) - tilt) * (over * over / (over * over + k * k))
        }
        let planted = plantArm(&j, plan: PlantPlan(x: x, lift: lift, tilt: tilt), walk: w, tangent: tangent)
        // The grip (the arm's own while it holds the stick as the stand does; the stick's once the hips are going down, where the
        // grip is near the shoulder and `plantArm` fades into the drawn arm), the handle on that circle, and the hand's place on
        // the shaft.
        let wrist = j.arms.near.wrist
        let f = lean > 0 || sink > 0 || planted < 1 ? tilt : atan2(tip.x - wrist.x, wrist.y - tip.y)
        let top = Vec2(x: tip.x - length * sin(f), y: tip.y + length * cos(f))
        j.cane = LabJoints.Cane(tip: tip, grip: top)
        let along = (tip - top) * (1 / length)
        let trunk = shoulder - j.hip, axis = trunk.normalized, ceiling = Self.seatHandCeiling * trunk.length
        let knee = j.legs.near.knee + Vec2(x: 0, y: Self.seatKneeUp)
        let s = Self.handOnShaft(top: top, along: along, length: length, shoulder: shoulder, reach: reach, upper: drawn.upperArm,
                                 fore: drawn.forearm, knee: knee, share: sink, axis: axis, ceiling: ceiling)
        if s > 1e-9 || sink > 0 || lean > 0 || planted < 1 {
            var grip = top + along * s
            // Where the arm cannot reach below the ceiling along the shaft (a shallow shaft on a steep slope), the hand is held on the
            // ceiling's line and comes off the shaft by how far it would be over the ceiling (`seatHandOff`), to rest under the shaft
            // on that line, forward of the shoulder as far as the knee, never nearer than the elbow can fold: on the knee itself.
            let over = (grip - shoulder).dot(axis) + ceiling
            if over > 0 {
                let forward = Vec2(x: axis.y, y: -axis.x), near = (drawn.upperArm * drawn.upperArm + drawn.forearm * drawn.forearm - drawn.upperArm * drawn.forearm).squareRoot()
                let level = max(0, near * near - ceiling * ceiling).squareRoot()
                let far = max(level, (0.9 * reach) * (0.9 * reach) - ceiling * ceiling > 0 ? ((0.9 * reach) * (0.9 * reach) - ceiling * ceiling).squareRoot() : level)
                let ahead = RigMath.clamp((knee - shoulder).dot(forward), level, far)
                let rest = shoulder - axis * ceiling + forward * ahead
                // (only once he is down: in the lowering the hand stays on the shaft, where the arm reaches)
                let down = RigMath.smoother(1 - RigMath.ramp(height, Self.seatHandDown.to, Self.seatHandDown.from))
                let onCeiling = grip - axis * (over * down)
                grip = RigMath.lerp(onCeiling, rest, RigMath.ramp(over, 0, Self.seatHandOff) * down)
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
            // (the book in the chest's space; the seated yawn's hand at the mouth in the head's)
            if s.effector == .hand0 && (s.space == .chest || s.space == .head) { release += s.weight }
        }
        guard engage > 0, let offset = tipOffset() else { return nil }
        return RigSkeleton.SeatCane(engage: min(1, engage), release: min(1, release), tipX: anchorX + offset)
    }
}
