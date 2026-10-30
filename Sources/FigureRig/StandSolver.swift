import Foundation

/// The standing figure the action player stops on and starts from (the lab's `solve` for the standing posture, with the
/// posture's own breathing off: the player breathes itself). Both feet flat, one 0.08 ahead of the hip and one 0.22 behind it,
/// the hip swaying a little, the head nodding slowly, the arms hanging on their springs. Its state is a `WalkState` (the hip's
/// place, the clock and the springs); the gait's own fields stay unused.
enum StandSolver {
    /// Steps `s` by `dt` and returns the joints. `front`: which foot stands in front (0 near, 1 far). `still`: the pose without
    /// the clock or the springs (the lab's still stand, which the clip editor poses on).
    static func step(_ s: inout WalkState, parameters p: WalkParameters, front: Int, dt: Double, still: Bool = false) -> LabJoints {
        typealias K = RigSkeleton
        if !still { s.simT += dt }
        let th = s.slopeShown, tangent = tan(th * RigMath.degree)
        func groundY(_ x: Double) -> Double { x * tangent }
        let breath = 0.0
        let kLean = p.spineCurvature * K.spineMax
        s.phase = 0
        let hx = s.hipX + (still ? 0 : 0.03 * sin(s.simT * 2 * Double.pi / 7))
        func flat(_ x: Double) -> WalkSolver.Foot {
            let heel = Vec2(x: x, y: groundY(x))
            return WalkSolver.Foot(ankle: heel + RigMath.rotate(Vec2(x: K.heel, y: K.ankleHeight), th), pitch: th, toe: 0)
        }
        let feet = Sides(flat(s.hipX + (front != 0 ? -0.22 : 0.08)), flat(s.hipX + (front != 0 ? 0.08 : -0.22)))
        var hy = groundY(hx) + K.ankleHeight + K.leg * 0.975 + 0.008 * breath
        for f in [feet.near, feet.far] {
            let dx = f.ankle.x - hx, r = K.leg * 0.995
            hy = min(hy, f.ankle.y + max(0, r * r - dx * dx).squareRoot())
        }
        let hip = Vec2(x: hx, y: hy)
        let extraLean = th * 0.3 + 1.5 * breath
        let headDown = still ? 0 : -2 * sin(s.simT * 2 * Double.pi / 9)
        let armTarget = Sides(4 + 2 * breath, -3 + 2 * breath), elbowTarget = Sides(10.0, 8.0)

        let total = kLean + extraLean + K.artLean
        let lean1 = total * K.leanSplit.hip, lean2 = lean1 + total * K.leanSplit.mid, lean3 = lean2 + total * K.leanSplit.neck
        let spineMid = hip + RigMath.up(lean1, K.pelvis)
        let neck = spineMid + RigMath.up(lean2 + 0.6 * breath, K.chest)
        let moving = p.secondary && !still
        var headAngle = lean3 * K.headKeep - p.headPitchDegrees + headDown
        if moving {
            let hv = hip.y - (s.lastHipY ?? hip.y)
            s.lastHipY = hip.y
            headAngle = s.head.step(to: headAngle - RigMath.clamp(hv / max(dt, 1e-3), -2, 2) * 1.2, halfLife: 0.09, dt: dt)
        } else {
            s.head.x = headAngle
        }
        let headBase = neck + RigMath.up(lean3, K.neck)
        let head = headBase + RigMath.up(headAngle, K.headLength)
        let chest = RigSkeleton.Frame(origin: spineMid, tip: neck)

        let legs = feet.map { f -> LabJoints.Leg in
            let solved = RigMath.twoBoneIK(root: hip, target: f.ankle, K.thigh, K.shin, bend: 1, soft: 0.965)
            var knee = solved.mid
            let other = RigMath.twoBoneIK(root: hip, target: f.ankle, K.thigh, K.shin, bend: -1, soft: 0.965).mid
            if other.x > knee.x { knee = other }
            return LabJoints.Leg(knee: knee, ankle: solved.end, pitch: f.pitch, toe: f.toe, miss: (solved.end - f.ankle).length)
        }

        var arms = Sides(
            LabJoints.Arm(shoulder: .zero, elbow: .zero, wrist: .zero, hand: .zero, bow: 0),
            LabJoints.Arm(shoulder: .zero, elbow: .zero, wrist: .zero, hand: .zero, bow: 0)
        )
        for side in 0...1 {
            let drawn = K.arms[side]
            let ua: Double, elbowBend: Double
            if moving {
                ua = s.arm[side].step(to: armTarget[side], halfLife: 0.07, dt: dt)
                elbowBend = s.elbow[side].step(to: elbowTarget[side], halfLife: 0.09, dt: dt)
            } else {
                ua = armTarget[side]
                elbowBend = elbowTarget[side]
                s.arm[side].x = ua
                s.elbow[side].x = elbowBend
            }
            let av = moving ? s.arm[side].v : 0
            let local = K.shoulderLocal[side]
            let shoulder = chest.point(a: local.x, b: local.y - 0.0012 * ua)
            let el = max(2, elbowBend - RigMath.clamp(av * 0.06, -10, 10))
            let wristLag = moving ? s.wrist[side].step(to: RigMath.clamp(-av * 0.1, -18, 18), halfLife: 0.05, dt: dt) : 0
            let a0 = ua + lean2 * 0.2
            let elbow = shoulder + RigMath.down(a0, drawn.upperArm)
            let wrist = elbow + RigMath.down(a0 + el, drawn.forearm)
            let bow = moving ? s.bow[side].step(to: RigMath.clamp(-av * 0.0006, -0.065, 0.065), halfLife: 0.06, dt: dt) : 0
            arms[side] = LabJoints.Arm(shoulder: shoulder, elbow: elbow, wrist: wrist,
                                       hand: wrist + RigMath.down(a0 + el + 6 + wristLag, 0.2), bow: bow)
        }

        var joints = LabJoints(hip: hip, spineMid: spineMid, neck: neck, headBase: headBase, head: head, headAngle: headAngle,
                               legs: legs, arms: arms, tail: [], tailAngles: [], groundY: groundY(hx), phase: 0)
        var scarf = ClipScarf(tail: s.tail, lastChest: s.lastChest, chestVelocity: s.chestVelocity, chestAcceleration: s.chestAcceleration)
        scarf.hang(&joints, dt: still ? 0 : dt, live: moving, t: s.simT)
        s.tail = scarf.tail
        s.lastChest = scarf.lastChest
        s.chestVelocity = scarf.chestVelocity
        s.chestAcceleration = scarf.chestAcceleration
        return joints
    }
}
