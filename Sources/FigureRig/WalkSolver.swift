import Foundation

/// The walk's state between steps (the lab's `S`, `hipX`, `phase`, `simT` and the slope shown).
struct WalkState: Sendable, Equatable {
    /// The hip's distance walked (lab units) and the gait phase in [0, 1).
    var hipX = 0.0
    var phase = 0.0
    /// Seconds simulated: drives breathing and the scarf's flutter.
    var simT = 0.0
    /// The slope drawn, degrees: it eases towards the parameters' slope (the lab: about a third of a second).
    var slopeShown: Double
    var hipY: Spring?
    var lastHipY: Double?
    var head = Spring()
    var arm = Sides(Spring(), Spring())
    var elbow = Sides(Spring(), Spring())
    var wrist = Sides(Spring(), Spring())
    var bow = Sides(Spring(), Spring())
    var tail = Spring()
    var lastChest: Vec2?
    var chestVelocity = Vec2.zero
    var chestAcceleration = Vec2.zero

    init(slopeDegrees: Double) {
        slopeShown = slopeDegrees
    }

    /// Moves the figure along the ground to `hipX` (the lab's `setGait`), carrying the springs' memory with it so nothing
    /// jolts.
    mutating func move(toHipX x: Double) {
        let tangent = tan(slopeShown * RigMath.degree)
        let dx = x - hipX, dy = x * tangent - hipX * tangent
        hipX = x
        if let last = lastChest { lastChest = Vec2(x: last.x + dx, y: last.y + dy) }
        if var spring = hipY {
            spring.x += dy
            if let target = spring.target { spring.target = target + dy }
            hipY = spring
        }
        if let last = lastHipY { lastHipY = last + dy }
    }
}

/// The walk (the lab's `solve` for the walking posture, `lab/rig.js` on `claude/walk-lab`, driven by a `WalkGait` set): gait,
/// hip height, lean, legs, arms and scarf for one step.
///
/// Postures: running, the old body's cane, reading and resting are left out. Each would be a sibling of this solver that fills
/// `LabJoints`; the parts and strips (`FigureSkin`, `StripLayout`) take `LabJoints` and stay as they are.
enum WalkSolver {
    /// The gait on the current slope (the lab's `cfg`); round 4 made position, velocity and acceleration continuous at every
    /// transition.
    struct Gait {
        /// Distance the hip travels per cycle (lab units, along the ground's horizontal).
        let distance: Double
        /// The share of the cycle a foot stands.
        let stance: Double
        /// Swing lift (lab units).
        let lift: Double
        /// Where the heel lands ahead of the hip, beyond half the stance.
        let bias: Double
        /// Shares of stance (heel strike to flat foot; heel rise) and the foot's angles at strike and toe-off, degrees.
        let rollIn: Double
        let heelRise: Double
        let strike: Double
        let push: Double
        /// The ground's slope (degrees) and its tangent.
        let slope: Double
        let tangent: Double

        func groundY(_ x: Double) -> Double { x * tangent }
    }

    struct Foot: Sendable, Equatable {
        var ankle: Vec2
        var pitch: Double
        var toe: Double
    }

    /// Stance: the heel strikes and rolls onto the flat foot, then the heel rises and the foot pivots on the ball, the toe
    /// staying on the ground.
    static func stance(_ p: Double, hipX: Double, _ g: Gait) -> Foot {
        let th = g.slope
        let c0 = 0.5 * g.distance * g.stance + g.bias, footLength = RigSkeleton.heel + RigSkeleton.ball
        let along = Vec2(x: cos(th * RigMath.degree), y: sin(th * RigMath.degree))
        let u = p / g.stance
        let hx = hipX + c0 - g.distance * g.stance * u
        let heelOnGround = Vec2(x: hx, y: g.groundY(hx))
        if u < g.heelRise {
            let pitch = th + g.strike * (1 - RigMath.smoother(u / g.rollIn))
            return Foot(ankle: heelOnGround + RigMath.rotate(Vec2(x: RigSkeleton.heel, y: RigSkeleton.ankleHeight), pitch), pitch: pitch, toe: 0)
        }
        // Heel rise: starts from rest (quadratic) and turns fastest at toe-off, where the swing takes over.
        let k = (u - g.heelRise) / (1 - g.heelRise)
        let lift = g.push * k * k
        let ball = heelOnGround + along * footLength
        return Foot(ankle: ball + RigMath.rotate(Vec2(x: -RigSkeleton.ball, y: RigSkeleton.ankleHeight), th + lift), pitch: th + lift, toe: -lift)
    }

    /// One foot at phase `p`. Swing: the ankle relative to the hip (x) and to the ground (y), and the foot's pitch, are
    /// Hermite curves that start with the toe-off position and velocity and land with the ankle at rest on the ground.
    static func foot(_ p: Double, hipX: Double, _ g: Gait) -> Foot {
        if p < g.stance { return stance(p, hipX: hipX, g) }
        let th = g.slope, tn = g.tangent
        let u = (p - g.stance) / (1 - g.stance), sw = 1 - g.stance, h = 1e-3
        let hipAtOff = hipX - g.distance * (p - g.stance)
        let s0 = stance(g.stance - 1e-6, hipX: hipAtOff, g), s1 = stance(g.stance - 1e-6 - h, hipX: hipAtOff, g)
        let dAx = (s0.ankle.x - s1.ankle.x) / h, dAy = (s0.ankle.y - s1.ankle.y) / h, dP = (s0.pitch - s1.pitch) / h
        let start = Vec2(x: s0.ankle.x - hipAtOff, y: s0.ankle.y - g.groundY(s0.ankle.x))
        // The derivative with the hip held = the velocity relative to the hip; then per unit of u.
        let vStart = Vec2(x: dAx * sw, y: (dAy - tn * dAx) * sw)
        let c0 = 0.5 * g.distance * g.stance + g.bias, pitchAtStrike = th + g.strike
        let heel = RigMath.rotate(Vec2(x: RigSkeleton.heel, y: RigSkeleton.ankleHeight), pitchAtStrike)
        let end = Vec2(x: c0 + heel.x, y: heel.y - tn * heel.x)
        let rx = RigMath.hermite(start.x, end.x, vStart.x, -g.distance * sw, u)
        let ry = RigMath.hermite(start.y, end.y, vStart.y, 0, u) + g.lift * RigMath.bump(u)
        let ax = hipX + rx
        return Foot(
            ankle: Vec2(x: ax, y: g.groundY(ax) + ry),
            pitch: RigMath.hermite(s0.pitch, pitchAtStrike, dP * sw, 0, u),
            toe: s0.toe * (1 - RigMath.smoother(u / 0.35))
        )
    }

    /// The walk set's gait on a slope (degrees): a step of `stepLen × stride × σ`, the swing's lift scaled by the spirit,
    /// the heel landing further forward per unit tangent of the slope.
    static func gait(_ p: WalkParameters, slope th: Double) -> Gait {
        let w = p.gait, tangent = tan(th * RigMath.degree)
        let stepLength = w.stepLen * w.stride * p.strideScale
        return Gait(distance: 2 * stepLength * cos(th * RigMath.degree), stance: w.beta, lift: w.lift * p.footLift + w.liftBase,
                    bias: w.bias + w.biasSlope * tangent, rollIn: w.rollIn, heelRise: w.heelRise, strike: w.strike, push: w.push,
                    slope: th, tangent: tangent)
    }

    /// Moves the gait `steps` steps of `dt` ahead without simulating them, after a long gap: the hip, phase and clock advance
    /// and the slope arrives; the limb springs keep their state, the hip starts afresh at its target and the chest's velocity
    /// memory is cleared, so the next steps start without a jolt.
    static func fastForward(_ s: inout WalkState, parameters: WalkParameters, steps: Int, dt: Double) {
        let p = parameters.walkable
        let seconds = Double(steps) * dt, cycle = p.cycleDuration
        s.slopeShown = p.slopeDegrees
        s.hipX += gait(p, slope: s.slopeShown).distance / cycle * seconds
        s.phase = (s.phase + seconds / cycle).truncatingRemainder(dividingBy: 1)
        s.simT += seconds
        s.hipY = nil
        s.lastHipY = nil
        s.lastChest = nil
        s.chestVelocity = .zero
        s.chestAcceleration = .zero
    }

    /// Advances `s` by `dt` seconds and returns the joints there. With `dt` 0 it only reads (the springs stay put). The gait's
    /// divisors are read in range (`WalkParameters.walkable`), so no set built in code divides by zero. `breathing` off: the
    /// chest does not breathe (the action player breathes itself, the lab's `breath: false`).
    static func step(_ s: inout WalkState, parameters: WalkParameters, dt: Double, breathing: Bool = true) -> LabJoints {
        typealias K = RigSkeleton
        let p = parameters.walkable
        if dt > 0 {
            s.slopeShown = RigMath.lerp(s.slopeShown, p.slopeDegrees, 1 - exp(-dt * 3))
            s.simT += dt
        }
        let th = s.slopeShown
        let looping = p.loopSeconds.map { $0 > 0 } ?? false
        // Widget loop: every period must divide the loop, so breathing is off while walking.
        let breath = looping || !breathing ? 0 : sin(s.simT * 2 * Double.pi / 3.6)
        let kLean = p.spineCurvature * K.spineMax

        let cycle = p.cycleDuration
        let g = gait(p, slope: th)
        if dt > 0 {
            s.hipX += g.distance / cycle * dt
            s.phase = (s.phase + dt / cycle).truncatingRemainder(dividingBy: 1)
        }
        let phase = s.phase, hipX = s.hipX
        let pA = phase, pB = (phase + 0.5).truncatingRemainder(dividingBy: 1)
        let feet = Sides(foot(pA, hipX: hipX, g), foot(pB, hipX: hipX, g))

        // Hip height: the lowest of the wanted height and what both feet can reach, as a smooth minimum (no kink once per
        // step), then a very fast spring for the small remaining kinks (about 1/30 s, no visible lag); with `hipTrack` it
        // follows its moving target without trailing it.
        let w = p.gait
        let bob = -w.bobAmp * cos(4 * Double.pi * (phase - w.bobPhase))
        var candidates = [g.groundY(hipX) + K.ankleHeight + K.leg * w.hipReach + bob]
        for f in [feet.near, feet.far] {
            let r = K.leg * w.footReach, dx = RigMath.clamp(f.ankle.x - hipX, -0.97 * r, 0.97 * r)
            candidates.append(f.ankle.y + (r * r - dx * dx).squareRoot())
        }
        let softness = w.hipSoft, lowest = candidates.min()!
        var hipY = lowest - softness * log(candidates.reduce(0) { $0 + exp(-($1 - lowest) / softness) })
        if var spring = s.hipY, dt > 0 {
            hipY = w.hipTrack ? spring.track(hipY, halfLife: 0.035, dt: dt) : spring.step(to: hipY, halfLife: 0.035, dt: dt)
            s.hipY = spring
        } else if s.hipY == nil {
            s.hipY = Spring(x: hipY, v: 0, target: hipY)
        } else {
            hipY = s.hipY!.x
        }
        let hip = Vec2(x: hipX, y: hipY)

        let extraLean = w.lean + th * 0.3 + w.leanSway * sin(4 * Double.pi * phase)
        let wide = p.arms == .round3   // round 4 withdrew the round-3 swing; it stays a lab option
        let amplitude = (wide ? 24.0 : w.armAmp) * (0.75 + 0.25 * p.strideScale) * (0.8 + 0.2 * p.footLift)
        let back = wide ? -4.0 : 0   // round 3: the arm swings further back than forward, so the hand passes beside the hip
        let armTarget = Sides(back - amplitude * cos(2 * Double.pi * pA), back - amplitude * cos(2 * Double.pi * pB))
        let elbowTarget = wide
            ? Sides(8 + 6 * (1 - cos(2 * Double.pi * pA)), 8 + 6 * (1 - cos(2 * Double.pi * pB)))
            : Sides(w.elbow + w.elbowSwing * (1 - cos(2 * Double.pi * pA)), w.elbow + w.elbowSwing * (1 - cos(2 * Double.pi * pB)))

        // Lean split over hip, mid-spine and neck; the head cancels most of it.
        let total = kLean + extraLean + K.artLean
        let lean1 = total * K.leanSplit.hip, lean2 = lean1 + total * K.leanSplit.mid, lean3 = lean2 + total * K.leanSplit.neck
        let spineMid = hip + RigMath.up(lean1, K.pelvis)
        let neck = spineMid + RigMath.up(lean2 + 0.6 * breath, K.chest)
        var headAngle = lean3 * K.headKeep - p.headPitchDegrees
        if p.secondary && dt > 0 {
            let hv = hip.y - (s.lastHipY ?? hip.y)
            s.lastHipY = hip.y
            headAngle = s.head.step(to: headAngle - RigMath.clamp(hv / max(dt, 1e-3), -2, 2) * 1.2, halfLife: 0.09, dt: dt)
        } else if p.secondary {
            s.lastHipY = hip.y
            headAngle = s.head.x
        } else {
            s.head.x = headAngle
        }
        let headBase = neck + RigMath.up(lean3, K.neck)
        let head = headBase + RigMath.up(headAngle, K.headLength)
        let chest = RigSkeleton.Frame(origin: spineMid, tip: neck)

        // Legs: two-bone IK, knee forward.
        let legs = feet.map { f -> LabJoints.Leg in
            let solved = RigMath.twoBoneIK(root: hip, target: f.ankle, K.thigh, K.shin, bend: 1, soft: w.ikSoft)
            var knee = solved.mid
            let other = RigMath.twoBoneIK(root: hip, target: f.ankle, K.thigh, K.shin, bend: -1, soft: w.ikSoft).mid
            if other.x > knee.x { knee = other }
            return LabJoints.Leg(knee: knee, ankle: solved.end, pitch: f.pitch, toe: f.toe, miss: (solved.end - f.ankle).length)
        }

        // Arms: the shoulders hang on the chest; each swings against the leg on its side. Round 4: the shoulder follows the
        // arm a little, forearm and wrist trail (follow-through) and flick at the end of the swing. Round 5: while swinging,
        // the whole arm bows back into an arc (air drag) and springs back at the ends of the swing.
        var arms = Sides(
            LabJoints.Arm(shoulder: .zero, elbow: .zero, wrist: .zero, hand: .zero, bow: 0),
            LabJoints.Arm(shoulder: .zero, elbow: .zero, wrist: .zero, hand: .zero, bow: 0)
        )
        let moving = p.secondary && dt > 0
        for side in 0...1 {
            let drawn = K.arms[side]
            let ua: Double, elbowBend: Double
            if moving {
                ua = s.arm[side].step(to: armTarget[side], halfLife: 0.07, dt: dt)
                elbowBend = s.elbow[side].step(to: elbowTarget[side], halfLife: 0.09, dt: dt)
            } else if p.secondary {
                ua = s.arm[side].x
                elbowBend = s.elbow[side].x
            } else {
                ua = armTarget[side]
                elbowBend = elbowTarget[side]
                s.arm[side].x = ua
                s.elbow[side].x = elbowBend
            }
            let av = p.secondary ? s.arm[side].v : 0
            let local = K.shoulderLocal[side]
            let shoulder = chest.point(a: local.x, b: local.y - 0.0012 * ua)
            let el = max(2, elbowBend - RigMath.clamp(av * 0.06, -10, 10))
            let wristLag: Double, bow: Double
            if moving {
                wristLag = s.wrist[side].step(to: RigMath.clamp(-av * 0.1, -18, 18), halfLife: 0.05, dt: dt)
                bow = s.bow[side].step(to: RigMath.clamp(-av * 0.0006, -0.065, 0.065), halfLife: 0.06, dt: dt)
            } else if p.secondary {
                wristLag = s.wrist[side].x
                bow = s.bow[side].x
            } else {
                wristLag = 0
                bow = 0
            }
            let a0 = ua + lean2 * 0.2
            let elbow = shoulder + RigMath.down(a0, drawn.upperArm)
            let wrist = elbow + RigMath.down(a0 + el, drawn.forearm)
            arms[side] = LabJoints.Arm(shoulder: shoulder, elbow: elbow, wrist: wrist,
                                       hand: wrist + RigMath.down(a0 + el + 6 + wristLag, 0.2), bow: bow)
        }

        // Scarf tail: the knot hangs on the chest; the tail sways with the chest's acceleration and flutters a little.
        let chestMid = (spineMid + neck) * 0.5
        if let last = s.lastChest, dt > 0 {
            let velocity = (chestMid - last) * (1 / dt)
            s.chestAcceleration = (velocity - s.chestVelocity) * (1 / dt)
            s.chestVelocity = velocity
        }
        s.lastChest = chestMid
        var sway = 0.0
        if moving {
            sway = s.tail.step(to: RigMath.clamp(s.chestAcceleration.y * 0.9 - s.chestAcceleration.x * 0.5, -10, 10), halfLife: 0.18, dt: dt)
        } else if p.secondary {
            sway = s.tail.x
        }
        let chestTurn = atan2(chest.e1.y, chest.e1.x) - atan2(K.restChest.e1.y, K.restChest.e1.x)
        let base = atan2(K.restTailDirection.y, K.restTailDirection.x) + chestTurn
        var tail = [chest.point(a: K.knotLocal.x, b: K.knotLocal.y)]
        var tailAngles: [Double] = []
        let flutterRate = looping ? 1 / p.loopSeconds! : 1.4
        for i in 0..<3 {
            let flutter = p.secondary ? 4 * sin(s.simT * 2 * Double.pi * flutterRate - Double(i) * 0.9) : 0
            let a = base + ((sway + flutter) * Double(i + 1) / 3) * RigMath.degree
            tailAngles.append(a)
            tail.append(tail[i] + Vec2(x: cos(a) * K.tailLength / 3, y: sin(a) * K.tailLength / 3))
        }

        return LabJoints(
            hip: hip, spineMid: spineMid, neck: neck, headBase: headBase, head: head, headAngle: headAngle,
            legs: legs, arms: arms, tail: tail, tailAngles: tailAngles, groundY: g.groundY(hipX), phase: phase
        )
    }
}
