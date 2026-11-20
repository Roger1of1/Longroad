import Foundation

/// Clips on another body (clips/FORMAT.md, "Characters and retargeting"; the lab's `retargetMap`, `retargetClip` and the player's
/// `keepContacts`, ported rule for rule). Clips are written for the reference figure. On another body the player retargets each
/// clip when it is added (`clip(_:)`), and keeps the feet of the legs a clip moves, and the hands a clip brings near the ground,
/// where the reference's would be (`keepContacts`):
/// - positions on the ground, the seat or the root, and root and hip.x, scale by `k`, the body's leg over the reference's;
/// - hip.y (and a hip target's height in root or ground space) scales by the ratio of the two still stands' hip heights, so the
///   reference's stand is the body's own stand and the ground stays the ground;
/// - the spine's, the head's and the arms' rotations keep their difference from the still stand (offset by the body's stand minus
///   the reference's: a body drawn stooped stays stooped and keeps its gaze); the legs keep their angles;
/// - the shoulders' offsets scale by the chest's length; an IK target in the head's space by the face's size where both bodies
///   have a mouth and a brow (`RigSkeleton.faceMap`; the target spaces then turn the head's space onto the body's face), else by
///   the head's size; in a bone's space by that bone's length; the stage's seat by `k`;
/// - additive clips without a reference keep their rotations and scale their translations by `k`;
/// - version 5 deformations are dropped: a lattice is fitted to one painting's pixels, so it does not carry to another body's art.
/// On the reference nothing changes (the player has no retarget then).
struct ClipRetarget: Sendable {
    /// The body's leg over the reference's.
    let k: Double
    /// A target space's scale (the lab's `space`).
    let space: [FigureClip.Space: Double]
    /// The rotations kept against the still stand: channel index and the body's stand minus the reference's (degrees).
    let offset: [(channel: Int, value: Double)]
    /// The translations' scales: channel index and factor (root, hip, the shoulders).
    let scale: [(channel: Int, value: Double)]
    /// The hip's height ratio (`scale` of hip.y), for a hip target's height.
    let hipY: Double
    /// Where the body's feet sit ahead of its hip on the ground (`RigSkeleton.seatFeet`), or nil: the reference's, scaled by `k`.
    let seatFeet: (front: Double, back: Double)?
    /// How much longer than its pelvis a body's leg must be (as ratios over the reference's) for its seat to follow the pelvis.
    static let longLeg = 1.25

    /// The ground seat's authored feet (lab units, on the reference): seated and standing, front and back, and the hip.
    static let seatedFeet = (front: 0.4, back: 0.3)
    static let stanceFeet = (front: 0.08, back: 0.03)
    static let seatedHip = -0.55

    /// The rotations kept against the stand (the lab's `RETARGET_KEEP`).
    static let kept: [FigureClip.Bone] = [.pelvis, .chest, .neck, .head, .uarm0, .farm0, .hand0, .uarm1, .farm1, .hand1]

    /// The map for the body whose skeleton is `body`, against the reference, with the still stands of `parameters`' body and
    /// spirit on level ground with the near foot in front (the lab's `retargetMap` over both rigs' `solve('standing', 0, true)`).
    init(body C: RigSkeleton, parameters: WalkParameters) {
        let Q = RigSkeleton.reference
        let s = Self.stillStand(Q, parameters), s2 = Self.stillStand(C, parameters)
        k = C.leg / Q.leg
        seatFeet = C.seatFeet
        // The head's targets scale by the face's size where the body has a face map (`RigSkeleton.faceMap`), else by the head's.
        let head: Double = C.faceMap?.scale ?? C.headSize / Q.headSize
        var space: [FigureClip.Space: Double] = [
            .ground: k, .root: k, .seat: k, .head: head, .chest: C.chest / Q.chest, .pelvis: C.pelvis / Q.pelvis, .neck: C.neck / Q.neck,
        ]
        for i in 0...1 {
            let a = C.arms[i], b = Q.arms[i]
            space[i == 0 ? .thigh0 : .thigh1] = C.thigh / Q.thigh
            space[i == 0 ? .shin0 : .shin1] = C.shin / Q.shin
            space[i == 0 ? .uarm0 : .uarm1] = a.upperArm / b.upperArm
            space[i == 0 ? .farm0 : .farm1] = a.forearm / b.forearm
            space[i == 0 ? .hand0 : .hand1] = C.hand / Q.hand
        }
        self.space = space
        offset = Self.kept.map { bone in
            let c = ChannelPose.index(bone, .rot)!
            return (c, s2[c] - s[c])
        }
        typealias P = ChannelPose
        hipY = s2[P.hipY] / s[P.hipY]
        let chest = space[.chest]!
        scale = [(P.rootX, k), (P.rootY, k), (P.hipX, k), (P.hipY, hipY), (P.shoulderX(0), chest), (P.shoulderY(0), chest),
                 (P.shoulderX(1), chest), (P.shoulderY(1), chest)]
    }

    /// A still stand's channels (no time, no springs, no breath, the arms at their targets: the lab's `solve('standing', 0, true)`
    /// decomposed at root 0).
    static func stillStand(_ K: RigSkeleton, _ parameters: WalkParameters) -> ChannelPose {
        var p = parameters
        p.secondary = false
        p.slopeDegrees = 0
        var state = WalkState(slopeDegrees: 0)
        let j = WalkSolver.step(&state, parameters: p, dt: 0, posture: .standing(front: 0), breathing: false, skeleton: K)
        return ClipKinematics(K).decompose(j, rootX: 0, tangent: 0)
    }

    /// A pose of this body as the reference's channels (the inverse of the map), for `keepContacts`.
    func toReference(_ p: ChannelPose) -> ChannelPose {
        var out = p
        for (c, d) in offset { out[c] -= d }
        for (c, f) in scale { out[c] /= f }
        return out
    }

    /// `clip` on the body (the lab's `retargetClip`).
    func clip(_ c: FigureClip) -> FigureClip {
        var out = c
        func map(_ keys: inout [FigureClip.Key], _ f: (Double) -> Double, slope: Double) {
            for i in keys.indices {
                keys[i].v = f(keys[i].v)
                if let tin = keys[i].tin { keys[i].tin = tin * slope }
                if let tout = keys[i].tout { keys[i].tout = tout * slope }
            }
        }
        let delta = c.mode == .additive && c.reference == nil
        for (bone, channels) in c.bones {
            for (channel, keys) in channels {
                var keys = keys
                let index = ChannelPose.index(bone, channel)!
                if channel == .rot {
                    guard !delta, let d = offset.first(where: { $0.channel == index })?.value, d != 0 else { continue }
                    map(&keys, { $0 + d }, slope: 1)
                } else {
                    let f = scale.first { $0.channel == index }?.value ?? 1
                    map(&keys, { $0 * f }, slope: f)
                }
                out.bones[bone]![channel] = keys
            }
        }
        for (effector, target) in c.ik {
            var t = target
            let f = space[t.space] ?? k
            if var x = t.x {
                map(&x, { $0 * f }, slope: f)
                t.x = x
            }
            // A hip's height above the ground, as hip.y.
            let g = effector == .hip && t.space != .seat ? hipY : f
            if var y = t.y {
                if effector == .hip && t.space == .ground {
                    // A seated hip's height is the pelvis's (the buttocks and the thigh's underside are what rest on the ground), not
                    // the leg's: the hip's height scales from the pelvis's ratio when seated (authored 0.5 and under) to the stand's
                    // hip ratio standing (1.7 and over), and between by `ramp`. The grown-up's hip sat 0.4 units over the ground
                    // (the leg's ratio, 1.36 against his pelvis's 0.76), the coat's hem hanging in the air above the line.
                    // Only for a leg long against the pelvis (over a quarter: the grown-up's 1.8): the older man's (1.15) seat
                    // already rests, his coat's hem pooled on the ground, and sinking him cost his far arm a fold in the hand-over.
                    let pelvis = space[.pelvis] ?? hipY, seated = hipY > Self.longLeg * pelvis ? pelvis : hipY
                    let hips = ClipKinematics.seatedHips
                    map(&y, { $0 * (seated + (hipY - seated) * RigMath.ramp($0, hips.seated, hips.standing)) }, slope: g)
                } else {
                    map(&y, { $0 * g }, slope: g)
                }
                t.y = y
            }
            if let feet = seatFeet, effector == .footFront || effector == .footBack, t.space == .ground, t.relative != true,
               c.entryPosture == .seated || c.exitPosture == .seated, var x = t.x {
                // (A target relative to the foot's contact is an offset, not a place: it is not moved.)
                // The feet of a seat on the ground (the clips' seated and standing values, 0.4 and 0.08 for the front foot, 0.3 and
                // 0.03 for the back foot, the hip at -0.55): the body's own distance ahead of its hip, by how far the key is from
                // the stance to the seat (the lab's `retargetClip`), so a body of long thighs opens its knees.
                let seated = effector == .footFront ? Self.seatedFeet.front : Self.seatedFeet.back
                let stance = effector == .footFront ? Self.stanceFeet.front : Self.stanceFeet.back
                let want = (effector == .footFront ? feet.front : feet.back) + Self.seatedHip * k
                let extra = want - seated * k
                for i in x.indices {
                    let v = c.ik[effector]!.x![i].v
                    x[i].v += extra * RigMath.clamp((v - stance) / (seated - stance), 0, 1)
                }
                t.x = x
            }
            out.ik[effector] = t
        }
        if let seat = c.stageSeat {
            out.stageSeat = FigureClip.Seat(x: seat.x * k, height: seat.height * k, depth: seat.depth * k)
        }
        out.deform = nil
        return out
    }

    /// Each leg a clip moves (its thigh or shin owned, weight w) puts its foot where the reference's foot would be for this pose,
    /// scaled by `k` from the hip and from the ground, so ground contacts hold on a body with other proportions or another stand;
    /// an arm a clip moves does the same with its hand's end while the reference's is near the ground (fully within 0.08 units, not
    /// at all from 0.35), so a hand that reaches the ground on the reference reaches it, and does not go through it, on the body
    /// (the lab's `keepContacts`). The IK's soft reach starts no nearer than the reference's own reach (its limb's extension in
    /// this pose), so a limb the reference holds straight is not bent by the softening. `p`: the composed channels, `j` the
    /// body's joints from them; `own`: the bones the clips own, by `FigureClip.Bone.index`; `th`: the slope (degrees).
    func keepContacts(_ p: ChannelPose, _ j: inout LabJoints, own: [Double], kin: ClipKinematics, slope th: Double, tangent: Double,
                      legSoft: Double, armSoft: Double) {
        typealias B = FigureClip.Bone
        let reference = ClipKinematics.reference, R = RigSkeleton.reference
        var refJoints: LabJoints?
        func ref() -> LabJoints {
            if let refJoints { return refJoints }
            let r = reference.forward(toReference(p), tangent: tangent)
            refJoints = r
            return r
        }
        func extension_(_ a: Vec2, _ b: Vec2, _ length: Double) -> Double { min(1, hypot(b.x - a.x, b.y - a.y) / length) }
        for i in 0...1 {
            let w = max(own[B.thigh(i).index], own[B.shin(i).index])
            guard w > 0 else { continue }
            let rj = ref()
            let c = reference.contact(rj.legs[i], support: th, ground: tangent), x = j.hip.x + (c.x - rj.hip.x) * k
            let soft = max(legSoft, extension_(rj.hip, rj.legs[i].ankle, R.thigh + R.shin))
            let foot = kin.foot(FootContact(x: x, y: x * tangent + (c.y - c.x * tangent) * k, roll: c.roll), support: th, ground: tangent)
            kin.leg(&j, i, to: foot, weight: w, soft: soft)
        }
        for i in 0...1 {
            let w = max(own[B.upperArm(i).index], own[(i == 0 ? B.farm0 : B.farm1).index])
            guard w > 0 else { continue }
            let rj = ref()
            let h = rj.arms[i].hand, up = h.y - h.x * tangent, near = 1 - RigMath.smoother((up - 0.08) / 0.27)
            guard near > 0 else { continue }
            // The hand at the reference's angle, the elbow on the reference's side (its forearm turned counter-clockwise from the
            // upper arm: forward), so it never flips.
            let a = rj.arms[i]
            let ccw = (a.elbow.x - a.shoulder.x) * (a.wrist.y - a.elbow.y) - (a.elbow.y - a.shoulder.y) * (a.wrist.x - a.elbow.x) > 0
            let x = j.hip.x + (h.x - rj.hip.x) * k
            let soft = max(armSoft, extension_(a.shoulder, a.wrist, R.arms[i].upperArm + R.arms[i].forearm))
            kin.reach(&j, i, to: Vec2(x: x, y: x * tangent + up * k), weight: w * near, soft: soft, hand: true,
                      rot: ClipKinematics.angleDown(a.wrist, a.hand), fold: ccw ? .forward : .back)
        }
        // A hand the clip moves that would still go under the ground (an arm longer against the body than the reference's,
        // whose hand stays clear of the ground there: the older man's far arm) rests on the ground instead, at its own angle, its
        // elbow on its own side. A body whose hands stay above the ground is unchanged.
        for i in 0...1 {
            let w = max(own[B.upperArm(i).index], own[(i == 0 ? B.farm0 : B.farm1).index]), a = j.arms[i]
            guard w > 0, a.hand.y < a.hand.x * tangent else { continue }
            let ccw = (a.elbow.x - a.shoulder.x) * (a.wrist.y - a.elbow.y) - (a.elbow.y - a.shoulder.y) * (a.wrist.x - a.elbow.x) > 0
            kin.reach(&j, i, to: Vec2(x: a.hand.x, y: a.hand.x * tangent), weight: w, soft: armSoft, hand: true,
                      rot: ClipKinematics.angleDown(a.wrist, a.hand), fold: ccw ? .forward : .back)
        }
    }

    /// A hand an IK target leaves under the ground once the hands are reached (the grown-up's far arm as `sit_ground_up` fades
    /// its target out: `keepContacts` only sees the arms a clip's bones move) rests on the ground instead, at its own angle, its
    /// elbow on its own side (the lab's pass after the hands).
    func restHands(_ j: inout LabJoints, kin: ClipKinematics, tangent: Double, armSoft: Double) {
        for i in 0...1 {
            let a = j.arms[i]
            guard a.hand.y < a.hand.x * tangent else { continue }
            let ccw = (a.elbow.x - a.shoulder.x) * (a.wrist.y - a.elbow.y) - (a.elbow.y - a.shoulder.y) * (a.wrist.x - a.elbow.x) > 0
            kin.reach(&j, i, to: Vec2(x: a.hand.x, y: a.hand.x * tangent), weight: 1, soft: armSoft, hand: true,
                      rot: ClipKinematics.angleDown(a.wrist, a.hand), fold: ccw ? .forward : .back)
        }
    }
}
