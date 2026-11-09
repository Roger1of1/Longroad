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
    /// The scarf's sway spring and the chest's motion it reads.
    var scarf = ScarfModel.State()
    /// The gait in force and a change of gait under way, with the feet it anchors (the lab's `G` and `F`). Boxed
    /// (`CopyOnWriteBox`): it holds two gaits, and the action player keeps two walk states inline in its locomotion.
    @CopyOnWriteBox var gait = WalkSolver.GaitState()

    init(slopeDegrees: Double) {
        slopeShown = slopeDegrees
    }
}

extension CopyOnWriteBox: Equatable where Value: Equatable {
    static func == (a: CopyOnWriteBox, b: CopyOnWriteBox) -> Bool { a.wrappedValue == b.wrappedValue }
}

/// The walk (the lab's `solve` for the walking posture, `lab/rig.js` on `claude/walk-lab`, driven by a `WalkGait` set): gait,
/// hip height, lean, legs, arms and scarf for one step; and the stand the action player stops into (the lab's `standing`).
///
/// The run (9 November 2026) is a gait of this solver (`WalkGait.run`), and a change of gait while moving (walk to run and back)
/// eases one set into the other with the feet planted (`GaitState`). The old body's cane, reading and resting are left out.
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
        /// Where the swing's lift peaks (0.5: the walk's bump).
        var liftPeak: Double = 0.5
        /// One cycle (s), the lab's `T`.
        var cycle: Double = 1

        func groundY(_ x: Double) -> Double { x * tangent }

        /// Where the heel lands ahead of the hip (the lab's `c0`).
        var landing: Double { 0.5 * distance * stance + bias }
    }

    struct Foot: Sendable, Equatable {
        var ankle: Vec2
        var pitch: Double
        var toe: Double
        /// The swing's progress for a foot in the air (the lab's `air`), nil on the ground.
        var air: Double? = nil
    }

    /// The run's lift (the lab's `liftCurve`): u² (1 − u)ⁿ peaking at `peak` of the swing, its top 1; at 0.5 the walk's bump.
    static func lift(_ u: Double, peak: Double) -> Double {
        if peak == 0.5 { return RigMath.bump(u) }
        let n = 2 * (1 - peak) / peak
        return u * u * pow(1 - u, n) / (peak * peak * pow(1 - peak, n))
    }

    /// Stance: the heel strikes and rolls onto the flat foot, then the heel rises and the foot pivots on the ball, the toe
    /// staying on the ground.
    /// `anchor` (a change of gait): the heel's flat point along x where the foot landed, instead of where the constant gait puts it.
    static func stance(_ p: Double, hipX: Double, _ g: Gait, anchor: Double? = nil) -> Foot {
        let th = g.slope
        let c0 = 0.5 * g.distance * g.stance + g.bias, footLength = RigSkeleton.heel + RigSkeleton.ball
        let along = Vec2(x: cos(th * RigMath.degree), y: sin(th * RigMath.degree))
        let u = p / g.stance
        let hx = anchor ?? hipX + c0 - g.distance * g.stance * u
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
        let ry = RigMath.hermite(start.y, end.y, vStart.y, 0, u) + g.lift * lift(u, peak: g.liftPeak)
        let ax = hipX + rx
        return Foot(
            ankle: Vec2(x: ax, y: g.groundY(ax) + ry),
            pitch: RigMath.hermite(s0.pitch, pitchAtStrike, dP * sw, 0, u),
            toe: s0.toe * (1 - RigMath.smoother(u / 0.35)),
            air: u
        )
    }

    /// The walk set's gait on a slope (degrees): a step of `stepLen × stride × σ`, the swing's lift scaled by the spirit,
    /// the heel landing further forward per unit tangent of the slope.
    static func gait(_ p: WalkParameters, slope th: Double) -> Gait { gait(p, p.gait, slope: th) }

    /// The gait `w` (the walk's own, or a change of gait's mix) on a slope with the parameters' body and spirit (the lab's
    /// `gaitCfg`): a run's step also shortens by `strideSlope` per unit tangent of the slope.
    static func gait(_ p: WalkParameters, _ w: WalkGait, slope th: Double) -> Gait {
        let tangent = tan(th * RigMath.degree)
        let stepLength = w.stepLen * w.stride * p.strideScale
        let distance = w.strideSlope != 0
            ? 2 * stepLength * cos(th * RigMath.degree) * (1 - w.strideSlope * abs(tangent))
            : 2 * stepLength * cos(th * RigMath.degree)
        return Gait(distance: distance, stance: w.beta, lift: w.lift * p.footLift + w.liftBase,
                    bias: w.bias + w.biasSlope * tangent, rollIn: w.rollIn, heelRise: w.heelRise, strike: w.strike, push: w.push,
                    slope: th, tangent: tangent, liftPeak: w.liftPeak, cycle: p.cycle(of: w))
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
        s.scarf.lastChest = nil
        s.scarf.chestVelocity = .zero
        s.scarf.chestAcceleration = .zero
        // A change of gait under way is over: the gait asked for, from the constant gait's own feet.
        s.gait = GaitState()
    }

    /// The postures this solver fills (the lab's `solve`): the walk, and the stand the action player stops into.
    enum Posture: Sendable, Equatable {
        case walking
        /// Standing still with one foot ahead (`front`: 0 near, 1 far; the lab's `standFront`), the hip swaying a little and
        /// the head nodding slowly.
        case standing(front: Int)
    }

    /// What the posture decides before the shared upper body, legs, arms and scarf (the first half of the lab's `solve`).
    private struct Lower {
        var hip: Vec2
        var feet: Sides<Foot>
        var ikSoft: Double
        var extraLean: Double
        var headDown: Double
        var armTarget: Sides<Double>
        var elbowTarget: Sides<Double>
        /// The base of figure space: the gait's hip position (the hip itself sways around it when standing).
        var originX: Double
        var groundY: Double
        /// The share of the arm's swing speed its follow-through reads (`WalkGait.followThrough`; 1 standing).
        var followThrough = 1.0
    }

    /// Advances `s` by `dt` seconds and returns the joints there. With `dt` 0 it only reads (the springs stay put). The gait's
    /// divisors are read in range (`WalkParameters.walkable`), so no set built in code divides by zero.
    static func step(_ s: inout WalkState, parameters p: WalkParameters, dt: Double) -> LabJoints {
        step(&s, parameters: p, dt: dt, posture: .walking, breathing: true)
    }

    /// One step of a posture. `breathing` false is the lab's `breath: false`: the action player breathes for the figure itself.
    static func step(_ s: inout WalkState, parameters: WalkParameters, dt: Double, posture: Posture, breathing: Bool) -> LabJoints {
        typealias K = RigSkeleton
        let p = parameters.walkable
        if dt > 0 {
            s.slopeShown = RigMath.lerp(s.slopeShown, p.slopeDegrees, 1 - exp(-dt * 3))
            s.simT += dt
        }
        let th = s.slopeShown
        let looping = p.loopSeconds.map { $0 > 0 } ?? false
        let lower: Lower, breath: Double
        switch posture {
        case .walking:
            // Widget loop: every period must divide the loop, so breathing is off while walking.
            breath = looping || !breathing ? 0 : sin(s.simT * 2 * Double.pi / 3.6)
            lower = walking(&s, parameters: p, dt: dt, slope: th)
        case .standing(let front):
            breath = breathing ? sin(s.simT * 2 * Double.pi / 3.6) : 0
            lower = standing(&s, front: front, slope: th, breath: breath)
        }
        let phase = s.phase
        let hip = lower.hip
        let kLean = p.spineCurvature * K.spineMax

        // Lean split over hip, mid-spine and neck; the head cancels most of it.
        let total = kLean + lower.extraLean + K.artLean
        let lean1 = total * K.leanSplit.hip, lean2 = lean1 + total * K.leanSplit.mid, lean3 = lean2 + total * K.leanSplit.neck
        let spineMid = hip + RigMath.up(lean1, K.pelvis)
        let neck = spineMid + RigMath.up(lean2 + 0.6 * breath, K.chest)
        var headAngle = lean3 * K.headKeep - p.headPitchDegrees
        if case .standing = posture { headAngle += lower.headDown }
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
        let legs = lower.feet.map { f -> LabJoints.Leg in
            let solved = RigMath.twoBoneIK(root: hip, target: f.ankle, K.thigh, K.shin, bend: 1, soft: lower.ikSoft)
            var knee = solved.mid
            let other = RigMath.twoBoneIK(root: hip, target: f.ankle, K.thigh, K.shin, bend: -1, soft: lower.ikSoft).mid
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
                ua = s.arm[side].step(to: lower.armTarget[side], halfLife: 0.07, dt: dt)
                elbowBend = s.elbow[side].step(to: lower.elbowTarget[side], halfLife: 0.09, dt: dt)
            } else if p.secondary {
                ua = s.arm[side].x
                elbowBend = s.elbow[side].x
            } else {
                ua = lower.armTarget[side]
                elbowBend = lower.elbowTarget[side]
                s.arm[side].x = ua
                s.elbow[side].x = elbowBend
            }
            let av = p.secondary ? (lower.followThrough == 1 ? s.arm[side].v : s.arm[side].v * lower.followThrough) : 0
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

        let flutterRate = looping ? 1 / p.loopSeconds! : 1.4
        let tail = ScarfModel.hang(spineMid: spineMid, neck: neck, chest: chest, dt: dt, live: moving, keep: p.secondary,
                                   state: &s.scarf, clock: s.simT, flutterRate: flutterRate)
        return LabJoints(
            hip: hip, spineMid: spineMid, neck: neck, headBase: headBase, head: head, headAngle: headAngle,
            legs: legs, arms: arms, tail: tail.points, tailAngles: tail.angles, groundY: lower.groundY, phase: phase,
            originX: lower.originX
        )
    }

    /// The walk's gait, hip height, lean and arm targets for one step: the parameters' gait, or a change of gait's mix with the
    /// feet anchored (`gaitInForce`, `GaitState`).
    private static func walking(_ s: inout WalkState, parameters p: WalkParameters, dt: Double, slope th: Double) -> Lower {
        typealias K = RigSkeleton
        let w = gaitInForce(&s, want: p.gait, dt: dt, parameters: p, slope: th)
        let g = gait(p, w, slope: th)
        let cycle = g.cycle
        if dt > 0 {
            s.hipX += g.distance / cycle * dt
            s.phase = (s.phase + dt / cycle).truncatingRemainder(dividingBy: 1)
        }
        let phase = s.phase, hipX = s.hipX
        let pA = phase, pB = (phase + 0.5).truncatingRemainder(dividingBy: 1)
        let feet: Sides<Foot>
        if s.gait.anchored {
            let rates = gaitRates(s.gait, g, parameters: p, slope: th)
            feet = Sides(anchoredFoot(&s.gait, 0, pA, hipX: hipX, g, rates), anchoredFoot(&s.gait, 1, pB, hipX: hipX, g, rates))
            // Each foot has landed since the change ended: the constant gait has them where they are now.
            if s.gait.k >= 1 && s.gait.feet.near.clean && s.gait.feet.far.clean { s.gait.releaseFeet() }
        } else {
            feet = Sides(foot(pA, hipX: hipX, g), foot(pB, hipX: hipX, g))
        }

        // Hip height: the lowest of the wanted height and what both feet can reach, as a smooth minimum (no kink once per
        // step), then a very fast spring for the small remaining kinks (about 1/30 s, no visible lag); with `hipTrack` it
        // follows its moving target without trailing it. A run's foot in the air (`airReach`) holds the hip down less for most
        // of its swing, so the hip rises through the flight.
        let bob = -w.bobAmp * cos(4 * Double.pi * (phase - w.bobPhase))
        var candidates = [g.groundY(hipX) + K.ankleHeight + K.leg * w.hipReach + bob]
        for f in [feet.near, feet.far] {
            let r = K.leg * w.footReach, dx = RigMath.clamp(f.ankle.x - hipX, -0.97 * r, 0.97 * r)
            if w.airReach != 0, let air = f.air {
                candidates.append(f.ankle.y + (r * r - dx * dx).squareRoot() + w.airReach * airEase(air))
            } else {
                candidates.append(f.ankle.y + (r * r - dx * dx).squareRoot())
            }
        }
        let softness = w.hipSoft, lowest = candidates.min()!
        var hipY = lowest - softness * log(candidates.reduce(0) { $0 + exp(-($1 - lowest) / softness) })
        let target = hipY
        if var spring = s.hipY, dt > 0 {
            hipY = w.hipTrack ? spring.track(hipY, halfLife: 0.035, dt: dt) : spring.step(to: hipY, halfLife: 0.035, dt: dt)
            s.hipY = spring
        } else if s.hipY == nil {
            s.hipY = Spring(x: hipY, v: 0, target: hipY)
        } else {
            hipY = s.hipY!.x
        }
        // (while the gait changes it may turn hipTrack on: the tracking spring then reads the target's last value)
        if s.gait.anchored && !w.hipTrack { s.hipY?.target = target }

        let extraLean = w.lean + th * w.leanSlope + w.leanSway * sin(4 * Double.pi * phase)
        let wide = p.arms == .round3   // round 4 withdrew the round-3 swing; it stays a lab option
        let amplitude = (wide ? 24.0 : w.armAmp) * (0.75 + 0.25 * p.strideScale) * (0.8 + 0.2 * p.footLift)
        // round 3: the arm swings further back than forward, so the hand passes beside the hip; a run's swing centre: armOffset
        let back = (wide ? -4.0 : 0) + w.armOffset
        let armTarget = Sides(back - amplitude * cos(2 * Double.pi * pA), back - amplitude * cos(2 * Double.pi * pB))
        let elbowTarget = wide
            ? Sides(8 + 6 * (1 - cos(2 * Double.pi * pA)), 8 + 6 * (1 - cos(2 * Double.pi * pB)))
            : Sides(w.elbow + w.elbowSwing * (1 - cos(2 * Double.pi * pA)), w.elbow + w.elbowSwing * (1 - cos(2 * Double.pi * pB)))
        return Lower(hip: Vec2(x: hipX, y: hipY), feet: feet, ikSoft: w.ikSoft, extraLean: extraLean, headDown: 0,
                     armTarget: armTarget, elbowTarget: elbowTarget, originX: hipX, groundY: g.groundY(hipX),
                     followThrough: w.followThrough)
    }

    /// The stand (the lab's `solve` for `standing`): both feet flat, `front` 0.08 ahead of the hip and the other 0.22 behind;
    /// the hip sways 0.03 over 7 s and stays within reach of both feet; the head nods 2° over 9 s; the arms hang.
    private static func standing(_ s: inout WalkState, front: Int, slope th: Double, breath: Double) -> Lower {
        typealias K = RigSkeleton
        s.phase = 0
        if s.gait.set != nil { s.gait = GaitState() }   // the next walk starts on its own gait, with no change to ease
        let tangent = tan(th * RigMath.degree)
        let hipX = s.hipX
        let hx = hipX + 0.03 * sin(s.simT * 2 * Double.pi / 7)
        func flat(_ x: Double) -> Foot {
            let heel = Vec2(x: x, y: x * tangent)
            return Foot(ankle: heel + RigMath.rotate(Vec2(x: K.heel, y: K.ankleHeight), th), pitch: th, toe: 0)
        }
        let feet = Sides(flat(hipX + (front != 0 ? -0.22 : 0.08)), flat(hipX + (front != 0 ? 0.08 : -0.22)))
        var hy = hx * tangent + K.ankleHeight + K.leg * 0.975 + 0.008 * breath
        for f in [feet.near, feet.far] {
            let dx = f.ankle.x - hx, r = K.leg * 0.995
            hy = min(hy, f.ankle.y + max(0, r * r - dx * dx).squareRoot())
        }
        return Lower(hip: Vec2(x: hx, y: hy), feet: feet, ikSoft: 0.965, extraLean: th * 0.3 + 1.5 * breath,
                     headDown: -2 * sin(s.simT * 2 * Double.pi / 9),
                     armTarget: Sides(4 + 2 * breath, -3 + 2 * breath), elbowTarget: Sides(10, 8),
                     originX: hipX, groundY: hipX * tangent)
    }

    /// The walk's step geometry for a slope (the lab's `gaitInfo`): cycle `cycle` (s), hip travel `distance` per cycle,
    /// stance share, and `c0`, how far ahead of the hip the flat-heel point lands; the strike angle.
    struct StepGeometry: Sendable, Equatable {
        let cycle: Double
        let distance: Double
        let stance: Double
        let c0: Double
        let strike: Double

        /// The hip's speed (lab units per second).
        var speed: Double { distance / cycle }
    }

    static func stepGeometry(_ parameters: WalkParameters, slope th: Double) -> StepGeometry {
        let p = parameters.walkable
        let w = p.gait
        let d = 2 * w.stepLen * w.stride * p.strideScale * cos(th * RigMath.degree)
        return StepGeometry(cycle: p.cycleDuration, distance: d, stance: w.beta,
                            c0: 0.5 * d * w.beta + w.bias + w.biasSlope * tan(th * RigMath.degree), strike: w.strike)
    }

    /// Moves the gait along the ground to `hipX` (the lab's `setGait`), carrying the springs' memory with it so nothing jolts.
    static func move(_ s: inout WalkState, toHipX x: Double) {
        let tangent = tan(s.slopeShown * RigMath.degree)
        let dx = x - s.hipX, dy = x * tangent - s.hipX * tangent
        s.hipX = x
        if let last = s.scarf.lastChest { s.scarf.lastChest = Vec2(x: last.x + dx, y: last.y + dy) }
        if var spring = s.hipY {
            spring.x += dy
            if let target = spring.target { spring.target = target + dy }
            s.hipY = spring
        }
        if let last = s.lastHipY { s.lastHipY = last + dy }
        if s.gait.anchored {
            for side in 0...1 where s.gait.feet[side].anchor != nil { s.gait.feet[side].anchor! += dx }
        }
    }
}

/// The scarf tail (the lab's `scarf`): the knot hangs on the chest; the tail sways with the chest's acceleration and flutters
/// a little in the wind. The walk runs it on its own pose; the action player runs it once more on its final pose.
enum ScarfModel {
    struct State: Sendable, Equatable {
        var tail = Spring()
        var lastChest: Vec2?
        var chestVelocity = Vec2.zero
        var chestAcceleration = Vec2.zero
    }

    /// The tail's centre line (knot, two joints, tip) and each segment's angle (radians). `live`: the sway's spring and the
    /// flutter run; `keep` without `live`: the spring holds its value (a read-only step). `clock` drives the flutter.
    static func hang(spineMid: Vec2, neck: Vec2, chest: RigSkeleton.Frame, dt: Double, live: Bool, keep: Bool,
                     state s: inout State, clock: Double, flutterRate: Double) -> (points: [Vec2], angles: [Double]) {
        typealias K = RigSkeleton
        let chestMid = (spineMid + neck) * 0.5
        if let last = s.lastChest, dt > 0 {
            let velocity = (chestMid - last) * (1 / dt)
            s.chestAcceleration = (velocity - s.chestVelocity) * (1 / dt)
            s.chestVelocity = velocity
        }
        s.lastChest = chestMid
        var sway = 0.0
        if live {
            sway = s.tail.step(to: RigMath.clamp(s.chestAcceleration.y * 0.9 - s.chestAcceleration.x * 0.5, -10, 10), halfLife: 0.18, dt: dt)
        } else if keep {
            sway = s.tail.x
        }
        let chestTurn = atan2(chest.e1.y, chest.e1.x) - atan2(K.restChest.e1.y, K.restChest.e1.x)
        let base = atan2(K.restTailDirection.y, K.restTailDirection.x) + chestTurn
        var points = [chest.point(a: K.knotLocal.x, b: K.knotLocal.y)]
        var angles: [Double] = []
        points.reserveCapacity(4)
        angles.reserveCapacity(3)
        for i in 0..<3 {
            let flutter = keep ? 4 * sin(clock * 2 * Double.pi * flutterRate - Double(i) * 0.9) : 0
            let a = base + ((sway + flutter) * Double(i + 1) / 3) * RigMath.degree
            angles.append(a)
            points.append(points[i] + Vec2(x: cos(a) * K.tailLength / 3, y: sin(a) * K.tailLength / 3))
        }
        return (points, angles)
    }

    /// The action player's scarf (the lab's `scarf` with the player's `scarf` spring settings, rig v2): the sway's spring is
    /// `gain` × the chest's vertical plus `gainX` × its horizontal acceleration within ±`limit`, with `halfLife`; the flutter
    /// is `wind × sin(2π windFreq t − windLag × segment)`; `gravity` turns each segment's rest direction towards straight down
    /// by `gravity × (segment + 1) / 3`; `mix` scales the sway and the flutter. With the defaults it is the walk's scarf.
    static func hang(spineMid: Vec2, neck: Vec2, chest: RigSkeleton.Frame, dt: Double, live: Bool, state s: inout State,
                     clock: Double, settings c: SpringSettings) -> (points: [Vec2], angles: [Double]) {
        typealias K = RigSkeleton
        let chestMid = (spineMid + neck) * 0.5
        if let last = s.lastChest, dt > 0 {
            let velocity = (chestMid - last) * (1 / dt)
            s.chestAcceleration = (velocity - s.chestVelocity) * (1 / dt)
            s.chestVelocity = velocity
        }
        s.lastChest = chestMid
        var sway = 0.0
        if live {
            let drive = s.chestAcceleration.y * c.gain + s.chestAcceleration.x * c.gainX
            sway = s.tail.step(to: RigMath.clamp(drive, -c.limit, c.limit), halfLife: c.halfLife, dt: dt)
        }
        let chestTurn = atan2(chest.e1.y, chest.e1.x) - atan2(K.restChest.e1.y, K.restChest.e1.x)
        let base = atan2(K.restTailDirection.y, K.restTailDirection.x) + chestTurn
        var points = [chest.point(a: K.knotLocal.x, b: K.knotLocal.y)]
        var angles: [Double] = []
        points.reserveCapacity(4)
        angles.reserveCapacity(3)
        for i in 0..<3 {
            let flutter = live ? c.wind * sin(clock * 2 * Double.pi * c.windFrequency - Double(i) * c.windLag) : 0
            var a0 = base
            if c.gravity != 0 {
                let g = min(1, c.gravity * Double(i + 1) / 3)
                a0 = base + wrapRadians(-Double.pi / 2 - base) * g
            }
            let a = a0 + ((c.mix != 1 ? (sway + flutter) * c.mix : sway + flutter) * Double(i + 1) / 3) * RigMath.degree
            angles.append(a)
            points.append(points[i] + Vec2(x: cos(a) * K.tailLength / 3, y: sin(a) * K.tailLength / 3))
        }
        return (points, angles)
    }

    /// A turn in radians, in [−π, π) (the lab's `wrapR`).
    static func wrapRadians(_ d: Double) -> Double {
        (d.truncatingRemainder(dividingBy: 2 * Double.pi) + 3 * Double.pi).truncatingRemainder(dividingBy: 2 * Double.pi) - Double.pi
    }
}
