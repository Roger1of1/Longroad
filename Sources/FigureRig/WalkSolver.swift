import Foundation

/// The walk's state between steps (the lab's `S`, `hipX`, `phase`, `simT` and the slope shown).
struct WalkState: Sendable, Equatable {
    /// The hip's distance walked (lab units) and the gait phase in [0, 1).
    var hipX = 0.0
    var phase = 0.0
    /// Seconds simulated: drives breathing and the scarf's drift.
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
    /// The scarf's springs and the knot's motion they read.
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
<<<<<<< ours
    /// `anchor` (a change of gait): the heel's flat point along x where the foot landed, instead of where the constant gait puts it.
    static func stance(_ p: Double, hipX: Double, _ g: Gait, anchor: Double? = nil) -> Foot {
||||||| base
    static func stance(_ p: Double, hipX: Double, _ g: Gait) -> Foot {
=======
    static func stance(_ p: Double, hipX: Double, _ g: Gait, _ K: RigSkeleton) -> Foot {
>>>>>>> theirs
        let th = g.slope
        let c0 = 0.5 * g.distance * g.stance + g.bias, footLength = K.heel + K.ball
        let along = Vec2(x: cos(th * RigMath.degree), y: sin(th * RigMath.degree))
        let u = p / g.stance
        let hx = anchor ?? hipX + c0 - g.distance * g.stance * u
        let heelOnGround = Vec2(x: hx, y: g.groundY(hx))
        if u < g.heelRise {
            let pitch = th + g.strike * (1 - RigMath.smoother(u / g.rollIn))
            return Foot(ankle: heelOnGround + RigMath.rotate(Vec2(x: K.heel, y: K.ankleHeight), pitch), pitch: pitch, toe: 0)
        }
        // Heel rise: starts from rest (quadratic) and turns fastest at toe-off, where the swing takes over.
        let k = (u - g.heelRise) / (1 - g.heelRise)
        let lift = g.push * k * k
        let ball = heelOnGround + along * footLength
        return Foot(ankle: ball + RigMath.rotate(Vec2(x: -K.ball, y: K.ankleHeight), th + lift), pitch: th + lift, toe: -lift)
    }

    /// One foot at phase `p`. Swing: the ankle relative to the hip (x) and to the ground (y), and the foot's pitch, are
    /// Hermite curves that start with the toe-off position and velocity and land with the ankle at rest on the ground.
    static func foot(_ p: Double, hipX: Double, _ g: Gait, _ K: RigSkeleton) -> Foot {
        if p < g.stance { return stance(p, hipX: hipX, g, K) }
        let th = g.slope, tn = g.tangent
        let u = (p - g.stance) / (1 - g.stance), sw = 1 - g.stance, h = 1e-3
        let hipAtOff = hipX - g.distance * (p - g.stance)
        let s0 = stance(g.stance - 1e-6, hipX: hipAtOff, g, K), s1 = stance(g.stance - 1e-6 - h, hipX: hipAtOff, g, K)
        let dAx = (s0.ankle.x - s1.ankle.x) / h, dAy = (s0.ankle.y - s1.ankle.y) / h, dP = (s0.pitch - s1.pitch) / h
        let start = Vec2(x: s0.ankle.x - hipAtOff, y: s0.ankle.y - g.groundY(s0.ankle.x))
        // The derivative with the hip held = the velocity relative to the hip; then per unit of u.
        let vStart = Vec2(x: dAx * sw, y: (dAy - tn * dAx) * sw)
        let c0 = 0.5 * g.distance * g.stance + g.bias, pitchAtStrike = th + g.strike
        let heel = RigMath.rotate(Vec2(x: K.heel, y: K.ankleHeight), pitchAtStrike)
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
<<<<<<< ours
    /// and the slope arrives; the limb springs keep their state, the hip starts afresh at its target and the scarf forgets the
    /// knot's last point (its smoothed velocity and springs kept), so the next steps start without a jolt.
    static func fastForward(_ s: inout WalkState, parameters: WalkParameters, steps: Int, dt: Double) {
        let p = parameters.walkable
||||||| base
    /// and the slope arrives; the limb springs keep their state, the hip starts afresh at its target and the chest's velocity
    /// memory is cleared, so the next steps start without a jolt.
    static func fastForward(_ s: inout WalkState, parameters: WalkParameters, steps: Int, dt: Double) {
        let p = parameters.walkable
=======
    /// and the slope arrives; the limb springs keep their state, the hip starts afresh at its target and the chest's velocity
    /// memory is cleared, so the next steps start without a jolt. The walk's lengths are on `K`'s legs.
    static func fastForward(_ s: inout WalkState, parameters: WalkParameters, steps: Int, dt: Double, skeleton K: RigSkeleton) {
        let p = K.walking(parameters.walkable)
>>>>>>> theirs
        let seconds = Double(steps) * dt, cycle = p.cycleDuration
        s.slopeShown = p.slopeDegrees
        s.hipX += gait(p, slope: s.slopeShown).distance / cycle * seconds
        s.phase = (s.phase + seconds / cycle).truncatingRemainder(dividingBy: 1)
        s.simT += seconds
        s.hipY = nil
        s.lastHipY = nil
        s.scarf.last = nil
        // A change of gait under way is over: the gait asked for, from the constant gait's own feet.
        s.gait = GaitState()
    }

    /// The half-lives (s) of the springs the upper arm's swing and the elbow's bend follow their targets with.
    static let armHalfLife = 0.07
    static let elbowHalfLife = 0.09

    /// A critically damped spring of `halfLife` (`Spring.step`) driven by a sine of period `cycle` seconds: how far it trails the
    /// sine (cycles) and the factor that restores the amplitude it loses (1 + w² / y², its loss being y² / (y² + w²)). The run's
    /// arms (`WalkGait.armLead`, 9 November 2026) lead their targets by the one and widen them by the other.
    static func springLag(halfLife: Double, cycle: Double) -> (cycles: Double, gain: Double) {
        let y = (4 * 0.69314718) / (halfLife + 1e-5) / 2, w = 2 * Double.pi / cycle
        return (atan(w / y) / Double.pi, 1 + (w * w) / (y * y))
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
        /// The hip's own velocity along the ground (lab units per second; 0 standing): the scarf's first step starts from it.
        var velocity = Vec2.zero
    }

    /// Advances `s` by `dt` seconds on the body whose skeleton is `K` and returns the joints there. With `dt` 0 it only reads
    /// (the springs stay put). The gait's divisors are read in range (`WalkParameters.walkable`), so no set built in code divides
    /// by zero; its lengths are on `K`'s legs (`RigSkeleton.walking`).
    static func step(_ s: inout WalkState, parameters p: WalkParameters, dt: Double, skeleton K: RigSkeleton) -> LabJoints {
        step(&s, parameters: p, dt: dt, posture: .walking, breathing: true, skeleton: K)
    }

    /// One step of a posture. `breathing` false is the lab's `breath: false`: the action player breathes for the figure itself.
    static func step(_ s: inout WalkState, parameters: WalkParameters, dt: Double, posture: Posture, breathing: Bool,
                     skeleton K: RigSkeleton) -> LabJoints {
        let p = K.walking(parameters.walkable)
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
            lower = walking(&s, parameters: p, dt: dt, slope: th, K)
        case .standing(let front):
            breath = breathing ? sin(s.simT * 2 * Double.pi / 3.6) : 0
            lower = standing(&s, front: front, slope: th, breath: breath, K)
        }
        let phase = s.phase
        let hip = lower.hip
        let kLean = p.spineCurvature * K.spineMax

        // Lean split over hip, mid-spine and neck; the head cancels most of it.
        let total = kLean + lower.extraLean + K.artLean
        var lean1 = total * K.leanSplit.hip, lean2 = lean1 + total * K.leanSplit.mid, lean3 = lean2 + total * K.leanSplit.neck
        // Another body keeps the lean it is drawn with (a stoop; the lab's `REST_LEAN`); the reference has none.
        if let lean = K.restLean {
            lean1 += lean.pelvis
            lean2 += lean.pelvis + lean.chest
            lean3 += lean.pelvis + lean.chest + lean.neck
        }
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
                ua = s.arm[side].step(to: lower.armTarget[side], halfLife: armHalfLife, dt: dt)
                elbowBend = s.elbow[side].step(to: lower.elbowTarget[side], halfLife: elbowHalfLife, dt: dt)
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
            let shoulder = chest.point(a: local.x, b: local.y - K.shoulderFollow * ua)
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
                                       hand: wrist + RigMath.down(a0 + el + 6 + wristLag, K.hand), bow: bow)
        }

<<<<<<< ours
        let tail = ScarfModel.hang(spineMid: spineMid, neck: neck, chest: chest, dt: dt, live: moving, state: &s.scarf, clock: s.simT,
                                   drift: !looping, settings: SpringTable.defaults[.scarf], seed: lower.velocity)
||||||| base
        let flutterRate = looping ? 1 / p.loopSeconds! : 1.4
        let tail = ScarfModel.hang(spineMid: spineMid, neck: neck, chest: chest, dt: dt, live: moving, keep: p.secondary,
                                   state: &s.scarf, clock: s.simT, flutterRate: flutterRate)
=======
        let flutterRate = looping ? 1 / p.loopSeconds! : 1.4
        let tail = ScarfModel.hang(spineMid: spineMid, neck: neck, chest: chest, dt: dt, live: moving, keep: p.secondary,
                                   state: &s.scarf, clock: s.simT, flutterRate: flutterRate, skeleton: K)
>>>>>>> theirs
        return LabJoints(
            hip: hip, spineMid: spineMid, neck: neck, headBase: headBase, head: head, headAngle: headAngle,
            legs: legs, arms: arms, tail: tail.points, tailAngles: tail.angles, groundY: lower.groundY, phase: phase,
            originX: lower.originX
        )
    }

<<<<<<< ours
    /// The walk's gait, hip height, lean and arm targets for one step: the parameters' gait, or a change of gait's mix with the
    /// feet anchored (`gaitInForce`, `GaitState`).
    private static func walking(_ s: inout WalkState, parameters p: WalkParameters, dt: Double, slope th: Double) -> Lower {
        typealias K = RigSkeleton
        let w = gaitInForce(&s, want: p.gait, dt: dt, parameters: p, slope: th)
        let g = gait(p, w, slope: th)
        let cycle = g.cycle
||||||| base
    /// The walk's gait, hip height, lean and arm targets for one step.
    private static func walking(_ s: inout WalkState, parameters p: WalkParameters, dt: Double, slope th: Double) -> Lower {
        typealias K = RigSkeleton
        let cycle = p.cycleDuration
        let g = gait(p, slope: th)
=======
    /// The walk's gait, hip height, lean and arm targets for one step.
    private static func walking(_ s: inout WalkState, parameters p: WalkParameters, dt: Double, slope th: Double, _ K: RigSkeleton) -> Lower {
        let cycle = p.cycleDuration
        let g = gait(p, slope: th)
>>>>>>> theirs
        if dt > 0 {
            s.hipX += g.distance / cycle * dt
            s.phase = (s.phase + dt / cycle).truncatingRemainder(dividingBy: 1)
        }
        let phase = s.phase, hipX = s.hipX
        let pA = phase, pB = (phase + 0.5).truncatingRemainder(dividingBy: 1)
<<<<<<< ours
        let feet: Sides<Foot>
        if s.gait.anchored {
            let rates = gaitRates(s.gait, g, parameters: p, slope: th)
            feet = Sides(anchoredFoot(&s.gait, 0, pA, hipX: hipX, g, rates), anchoredFoot(&s.gait, 1, pB, hipX: hipX, g, rates))
            // Each foot has landed since the change ended: the constant gait has them where they are now.
            if s.gait.k >= 1 && s.gait.feet.near.clean && s.gait.feet.far.clean { s.gait.releaseFeet() }
        } else {
            feet = Sides(foot(pA, hipX: hipX, g), foot(pB, hipX: hipX, g))
        }
||||||| base
        let feet = Sides(foot(pA, hipX: hipX, g), foot(pB, hipX: hipX, g))
=======
        let feet = Sides(foot(pA, hipX: hipX, g, K), foot(pB, hipX: hipX, g, K))
>>>>>>> theirs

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
        // The arms' gait: the gait in force, or a change to or from a run read a little ahead (`armGait`).
        let wa = armGait(s.gait, w)
        let amplitude = (wide ? 24.0 : wa.armAmp) * (0.75 + 0.25 * p.strideScale) * (0.8 + 0.2 * p.footLift)
        // round 3: the arm swings further back than forward, so the hand passes beside the hip; a run's swing centre: armOffset
        let back = (wide ? -4.0 : 0) + wa.armOffset
        let armTarget: Sides<Double>, elbowTarget: Sides<Double>
        if wa.armLead != 0 && !wide && p.secondary {
            // `WalkGait.armLead` (the run's arms): the targets lead by the springs' lag and swing wider by what the springs lose,
            // so the arm and the elbow themselves swing on the legs' phase (without secondary motion the targets are the pose).
            let k = wa.armLead, la = springLag(halfLife: armHalfLife, cycle: cycle), le = springLag(halfLife: elbowHalfLife, cycle: cycle)
            let ga = 1 + k * (la.gain - 1), ge = 1 + k * (le.gain - 1), da = k * la.cycles, de = k * le.cycles
            armTarget = Sides(back - amplitude * ga * cos(2 * Double.pi * (pA + da)), back - amplitude * ga * cos(2 * Double.pi * (pB + da)))
            elbowTarget = Sides(wa.elbow + wa.elbowSwing * (1 - ge * cos(2 * Double.pi * (pA + de))),
                                wa.elbow + wa.elbowSwing * (1 - ge * cos(2 * Double.pi * (pB + de))))
        } else {
            armTarget = Sides(back - amplitude * cos(2 * Double.pi * pA), back - amplitude * cos(2 * Double.pi * pB))
            elbowTarget = wide
                ? Sides(8 + 6 * (1 - cos(2 * Double.pi * pA)), 8 + 6 * (1 - cos(2 * Double.pi * pB)))
                : Sides(wa.elbow + wa.elbowSwing * (1 - cos(2 * Double.pi * pA)), wa.elbow + wa.elbowSwing * (1 - cos(2 * Double.pi * pB)))
        }
        let speed = g.distance / cycle
        return Lower(hip: Vec2(x: hipX, y: hipY), feet: feet, ikSoft: w.ikSoft, extraLean: extraLean, headDown: 0,
                     armTarget: armTarget, elbowTarget: elbowTarget, originX: hipX, groundY: g.groundY(hipX),
                     followThrough: w.followThrough, velocity: Vec2(x: speed, y: speed * tan(th * RigMath.degree)))
    }

    /// The stand (the lab's `solve` for `standing`): both feet flat, `front` 0.08 ahead of the hip and the other 0.22 behind
    /// (`RigSkeleton.standFeet`); the hip sways 0.03 over 7 s and stays within reach of both feet; the head nods 2° over 9 s; the
    /// arms hang. Another body's lengths are on its legs (`RigSkeleton.kb`), its hip at its own stand's height.
    private static func standing(_ s: inout WalkState, front: Int, slope th: Double, breath: Double, _ K: RigSkeleton) -> Lower {
        s.phase = 0
        if s.gait.set != nil { s.gait = GaitState() }   // the next walk starts on its own gait, with no change to ease
        let tangent = tan(th * RigMath.degree)
        let hipX = s.hipX
        let hx = hipX + K.standSway * sin(s.simT * 2 * Double.pi / 7)
        func flat(_ x: Double) -> Foot {
            let heel = Vec2(x: x, y: x * tangent)
            return Foot(ankle: heel + RigMath.rotate(Vec2(x: K.heel, y: K.ankleHeight), th), pitch: th, toe: 0)
        }
        let feet = Sides(flat(hipX + (front != 0 ? K.standFeet.back : K.standFeet.front)), flat(hipX + (front != 0 ? K.standFeet.front : K.standFeet.back)))
        var hy = hx * tangent + K.ankleHeight + K.leg * K.standHip + K.standBreath * breath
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

    static func stepGeometry(_ parameters: WalkParameters, slope th: Double, skeleton K: RigSkeleton) -> StepGeometry {
        let p = K.walking(parameters.walkable)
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
        if let last = s.scarf.last { s.scarf.last = Vec2(x: last.x + dx, y: last.y + dy) }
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

/// The scarf's tail (the lab's `scarf`, 9 November 2026; docs/research/2026-11-09-scarf-hair.md): a knitted tail hanging from the
/// knot at the back of the neck, in three segments. Each segment's direction is a trail angle (degrees from straight down, +
/// towards the back) on a critically damped spring (no bounce) towards where the tail would hang now: along the force
/// `g (0, −1) − gain · a + drag · g · |w| w` (`a`, `v` the knot's smoothed acceleration and velocity, `w = −v` the airflow), so it
/// hangs at rest, trails a little walking and more running, trails further speeding up and swings forward a little stopping; the
/// knot's segment keeping `tie` of the painted direction (the middle one 0.3 of it); never in front of the back's line (a smooth
/// maximum); plus a slow drift of two sines of unrelated periods (none in a widget loop). The walk runs it on its own pose; the
/// action player runs it once more on its final pose, with the step's spring settings.
enum ScarfModel {
    /// The knot's last point, its smoothed velocity and acceleration (known from the second live step), and the segments'
    /// springs (started on the first live step, where the tail hangs at rest).
    struct State: Sendable, Equatable {
        var last: Vec2?
        var velocity: Vec2?
        var acceleration = Vec2.zero
        var segments: Segments?
    }

<<<<<<< ours
    /// The three segments' springs, knot first.
    struct Segments: Sendable, Equatable {
        var knot: Spring
        var middle: Spring
        var tip: Spring

        subscript(_ i: Int) -> Spring {
            get { i == 0 ? knot : i == 1 ? middle : tip }
            set {
                switch i {
                case 0: knot = newValue
                case 1: middle = newValue
                default: tip = newValue
                }
            }
||||||| base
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
=======
    /// The tail's centre line (knot, two joints, tip) and each segment's angle (radians). `live`: the sway's spring and the
    /// flutter run; `keep` without `live`: the spring holds its value (a read-only step). `clock` drives the flutter.
    static func hang(spineMid: Vec2, neck: Vec2, chest: RigSkeleton.Frame, dt: Double, live: Bool, keep: Bool,
                     state s: inout State, clock: Double, flutterRate: Double, skeleton K: RigSkeleton) -> (points: [Vec2], angles: [Double]) {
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
>>>>>>> theirs
        }
    }

<<<<<<< ours
    /// g in rig units per s² (9.81 m/s² with the reference's 0.85 m leg); the velocity's and the acceleration's smoothing (s).
    static let gravity = 22.24
    static let velocitySmoothing = 0.2
    static let accelerationSmoothing = 0.15
    /// The back's line against the chest's axis down (degrees back: the drawn back edge), the clearance kept behind it, and the
    /// smooth maximum's width (degrees).
    static let back = 4.6
    static let clearance = 4.0
    static let softness = 6.0
    /// The drift's phases (radians) and its second sine's frequency over the first's.
    static let driftPhase = (0.9, 2.4)
    static let driftRatio = 1.618
    /// The painted tail's direction as a trail angle (about 60° back from straight down).
    static let restTailTrail = trail(RigSkeleton.restTailDirection)

    /// The trail angle (degrees from straight down, + back) of a direction.
    static func trail(_ v: Vec2) -> Double { atan2(-v.x, -v.y) / RigMath.degree }

    /// A smooth maximum of `a` and `b`, `k` wide (the lab's `smax`).
    static func smoothMax(_ a: Double, _ b: Double, _ k: Double) -> Double {
        let h = max(k - abs(a - b), 0) / k
        return max(a, b) + h * h * k / 4
    }

    /// The tail's centre line (knot, two joints, tip) and each segment's direction (radians). `live`: the filters and the
    /// springs run; otherwise (a still) the tail hangs as it would at rest. `clock` drives the drift; `drift: false` (a widget
    /// loop) leaves it out; `settings`: the scarf's spring settings (`SpringTable.defaults[.scarf]` for the walk). The springs
    /// start on the first live step where the tail hangs then: at the knot's velocity `seed` (the walk's and the run's own
    /// speed, so a fresh walk or run starts with its trail), or without one (the action player) at rest, the knot's first
    /// measured velocity (the second step) then starting the filter.
||||||| base
    /// The action player's scarf (the lab's `scarf` with the player's `scarf` spring settings, rig v2): the sway's spring is
    /// `gain` × the chest's vertical plus `gainX` × its horizontal acceleration within ±`limit`, with `halfLife`; the flutter
    /// is `wind × sin(2π windFreq t − windLag × segment)`; `gravity` turns each segment's rest direction towards straight down
    /// by `gravity × (segment + 1) / 3`; `mix` scales the sway and the flutter. With the defaults it is the walk's scarf.
=======
    /// The action player's scarf (the lab's `scarf` with the player's `scarf` spring settings, rig v2): the sway's spring is
    /// `gain` × the chest's vertical plus `gainX` × its horizontal acceleration within ±`limit`, with `halfLife`; the flutter
    /// is `wind × sin(2π windFreq t − windLag × segment)`; `gravity` turns each segment's rest direction towards straight down
    /// by `gravity × (segment + 1) / 3`; `mix` scales the sway and the flutter. With the defaults it is the walk's scarf.
    /// `breeze`: each segment's turn in a breeze (degrees, the player's `Options.breeze`, `Breeze.scarf`), added to its sway and
    /// flutter; nil: none (the lab's scarf as before).
>>>>>>> theirs
    static func hang(spineMid: Vec2, neck: Vec2, chest: RigSkeleton.Frame, dt: Double, live: Bool, state s: inout State,
<<<<<<< ours
                     clock: Double, drift: Bool = true, settings c: SpringSettings, seed: Vec2? = nil) -> (points: [Vec2], angles: [Double]) {
        typealias K = RigSkeleton
        let knot = chest.point(a: K.knotLocal.x, b: K.knotLocal.y)
||||||| base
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
=======
                     clock: Double, settings c: SpringSettings, skeleton K: RigSkeleton,
                     breeze: (Double, Double, Double)? = nil) -> (points: [Vec2], angles: [Double]) {
        let chestMid = (spineMid + neck) * 0.5
        if let last = s.lastChest, dt > 0 {
            let velocity = (chestMid - last) * (1 / dt)
            s.chestAcceleration = (velocity - s.chestVelocity) * (1 / dt)
            s.chestVelocity = velocity
        }
        s.lastChest = chestMid
        var sway = 0.0
>>>>>>> theirs
        if live {
            if let last = s.last, dt > 0 {
                let raw = (knot - last) * (1 / dt)
                if let v = s.velocity {
                    let kv = 1 - exp(-dt / velocitySmoothing), ka = 1 - exp(-dt / accelerationSmoothing)
                    let nv = v + (raw - v) * kv, da = (nv - v) * (1 / dt)
                    s.acceleration = s.acceleration + (da - s.acceleration) * ka
                    s.velocity = nv
                } else {
                    s.velocity = raw
                    s.acceleration = .zero
                }
            }
            s.last = knot
            if s.velocity == nil, let seed {
                s.velocity = seed
                s.acceleration = .zero
            }
        }
        let moving = live ? s.velocity : nil
        let aimed = targetAngles(chest: chest, velocity: moving, acceleration: moving == nil ? nil : s.acceleration,
                                 clock: live && drift ? clock : nil, settings: c)
        let targets = aimed.targets
        if live && s.segments == nil {
            s.segments = Segments(knot: Spring(x: targets[0]), middle: Spring(x: targets[1]), tip: Spring(x: targets[2]))
        }
        var points = [knot]
        var angles: [Double] = []
        points.reserveCapacity(4)
        angles.reserveCapacity(3)
        for i in 0..<3 {
<<<<<<< ours
            // (the back holds a lagging segment too: a chest that leans faster than the tail follows pushes it along)
            var d = targets[i]
            if live, var springs = s.segments {
                d = springs[i].step(to: targets[i], halfLife: c.halfLife * (1 + c.lag * Double(i)), dt: dt)
                s.segments = springs
||||||| base
            let flutter = live ? c.wind * sin(clock * 2 * Double.pi * c.windFrequency - Double(i) * c.windLag) : 0
            var a0 = base
            if c.gravity != 0 {
                let g = min(1, c.gravity * Double(i + 1) / 3)
                a0 = base + wrapRadians(-Double.pi / 2 - base) * g
=======
            var flutter = live ? c.wind * sin(clock * 2 * Double.pi * c.windFrequency - Double(i) * c.windLag) : 0
            if let breeze { flutter += i == 0 ? breeze.0 : i == 1 ? breeze.1 : breeze.2 }
            var a0 = base
            if c.gravity != 0 {
                let g = min(1, c.gravity * Double(i + 1) / 3)
                a0 = base + wrapRadians(-Double.pi / 2 - base) * g
>>>>>>> theirs
            }
            let a = -(smoothMax(d, aimed.back, softness) + 90) * RigMath.degree
            angles.append(a)
            points.append(points[i] + Vec2(x: cos(a) * K.tailLength / 3, y: sin(a) * K.tailLength / 3))
        }
        return (points, angles)
    }

    /// The three segments' target trail angles and the back's line (the lab's `scarfTargets`): `velocity`, `acceleration` the
    /// knot's (nil: at rest), `clock` the drift's (nil: no drift).
    static func targetAngles(chest: RigSkeleton.Frame, velocity v: Vec2?, acceleration a: Vec2?, clock t: Double?,
                             settings c: SpringSettings) -> (targets: [Double], back: Double) {
        let chestTurn = (atan2(chest.e1.y, chest.e1.x) - atan2(RigSkeleton.restChest.e1.y, RigSkeleton.restChest.e1.x)) / RigMath.degree
        let drawn = restTailTrail - chestTurn
        let backLine = trail(chest.e1 * -1) + back + clearance
        let g = gravity
        var force = Vec2(x: 0, y: -g)
        if let a {
            let lim = g * tan(c.limit * RigMath.degree)
            force.x -= RigMath.clamp(c.gain * c.mix * a.x, -lim, lim)
            force.y -= RigMath.clamp(c.gain * c.mix * a.y, -lim, lim)
        }
        if let v {
            let speed = (v.x * v.x + v.y * v.y).squareRoot()
            force.x -= c.drag * g * speed * v.x
            force.y -= c.drag * g * speed * v.y
        }
        let hang = trail(force)
        var driftAngle = 0.0
        if let t, c.wind != 0 {
            let f = 2 * Double.pi * c.windFrequency
            driftAngle = c.wind * c.mix * (0.6 * sin(f * t + driftPhase.0) + 0.4 * sin(f * driftRatio * t + driftPhase.1))
        }
        let tie = [c.tie, 0.3 * c.tie, 0]
        let targets = (0..<3).map { i -> Double in
            let free = RigMath.lerp(drawn, hang + driftAngle * Double(i + 1) / 3, 1 - tie[i])
            return smoothMax(RigMath.lerp(drawn, free, c.gravity), backLine, softness)
        }
        return (targets, backLine)
    }
}
