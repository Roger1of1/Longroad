import Foundation

/// The player's locomotion (the lab player's `loco`): its own walk and stand, and the foot-plant transitions between them.
struct Loco: Sendable {
    enum Mode: Sendable, Equatable { case stand, walk, toStand, toWalk }

    /// A foot during a transition: planted where it is, or stepping from a contact to a flat-heel point and roll.
    enum Pin: Sendable, Equatable {
        case planted(x: Double)
        case step(from: FootContact, toX: Double, toRoll: Double, off: Double, land: Double, push: Double)
    }

    struct Transition: Sendable, Equatable {
        /// Seconds into it, and its length.
        var t: Double
        let duration: Double
        /// The hip's path along the ground: a cubic from `x0` to `x1` with end slopes `m0` and `m1` (per transition).
        let x0: Double
        let x1: Double
        let m0: Double
        let m1: Double
        /// Starting: the foot whose step lands at the hand-over.
        let foot: Int
    }

    var mode = Mode.stand
    var transition: Transition?
    var pins = Sides<Pin?>(nil, nil)
    var stopRequested = false
    var walkRequested = false
    var walk: WalkState
    var stand: WalkState
    var walkJoints: LabJoints?
    var standJoints: LabJoints?
    /// The stand's front foot (0 near, 1 far).
    var standFront = 0
    /// Where a clip that leaves puts the stand (its hip, its front foot), applied before the stand's next step.
    var handOver: HandOver?

    struct HandOver: Sendable, Equatable {
        var hipX: Double?
        var front: Int?
    }

    init(slope: Double) {
        walk = WalkState(slopeDegrees: slope)
        stand = WalkState(slopeDegrees: slope)
    }
}

/// A foot target from the locomotion: leg `i`'s flat-heel point and roll, lifted `lift` off the ground, at weight `w`.
struct LocoFoot: Sendable {
    var i: Int
    var x: Double
    var lift: Double
    var roll: Double
    var w: Double
}

/// The locomotion's pose as channels, the walk's share of it, the arms' bow and the transition's feet.
struct LocoPose: Sendable {
    var channels: ChannelPose
    var walkShare: Double
    var bow: Sides<Double>
    var feet: [LocoFoot]
}

/// The lab's `PLAYER_DEFAULTS` and the constants of its stop and start steps.
enum PlayerTuning {
    /// The stand's front foot's flat-heel point ahead of its hip, and the back foot's behind it.
    static let standFront = 0.08
    static let standBack = -0.22
    /// The transition step's lift (× `min(1.5, 0.4 + distance)`).
    static let stepLift = 0.1
    static let breathPeriod = 4.0
    static let breathJitter = 0.1
    static let breathChest = -1.6
    static let breathShoulder = 0.03
    static let breathHead = 1.2
    static let breathWalking = 0.3
    static let blinkFirst = (1.5, 3.5)
    static let blinkGap = (3.0, 6.0)
    static let blinkDuration = (0.1, 0.15)
    static let blinkDouble = 0.15
    static let blinkDoubleGap = 0.15
    /// The heavy blink profile (`FigureActionPlayer.BlinkProfile.heavy`; the lab's `blinkHeavy…`): the blink's length over the drawn
    /// one, the share of it half closed before the lid closes and the share at which it starts to open, the chance that the lid then
    /// holds half closed, and how long (s). Longer blinks and a slow reopening mark sleepiness (Schleicher et al. 2008).
    static let heavyBlinkLength = 2.4
    static let heavyBlinkPhases = (0.15, 0.55)
    static let heavyBlinkHoldChance = 0.3
    static let heavyBlinkHold = (0.6, 1.2)
    /// Soft reach of the clips' IK: legs and arms.
    static let legSoft = 0.997
    static let armSoft = 0.99
    /// Fades sized by the pose gap (the lab's `fadeSpeed`, `fadeLongest`; FORMAT.md, "Player", "Fades from the gap"): a clip's
    /// fade is at least 1.875 × gap / `fadeSpeed` (800 PSD px/s, in lab units per second), at most `fadeLongest` seconds, and
    /// never shorter than its own.
    static let fadeSpeed = 800.0 / 240.0
    static let fadeLongest = 0.6
}

extension FigureActionPlayer {
    typealias Tuning = PlayerTuning

    /// The body's skeleton and its kinematics (one pointer each).
    var skeleton: RigSkeleton { body.skeleton }
    var kin: ClipKinematics { ClipKinematics(body.skeleton) }

    /// The transition step's lift and the breath's shoulder rise, on the body's legs (the lab's `stepLift` and `breathShoulder`
    /// times `KB` on another body; the reference's as tuned).
    var stepLift: Double { body.isReference ? Tuning.stepLift : Tuning.stepLift * body.skeleton.kb }
    var breathShoulder: Double { body.isReference ? Tuning.breathShoulder : Tuning.breathShoulder * body.skeleton.kb }

    /// The ground under `x` (lab space): the line y = x · tan(slope) through the origin.
    func groundY(_ x: Double) -> Double { x * tangent }

    /// One step of the walk or the stand of the body whose skeleton is `K`, with breathing off (the player breathes for the
    /// figure).
    static func stepWalk(_ s: inout WalkState, _ p: WalkParameters, dt: Double, _ K: RigSkeleton) -> LabJoints {
        WalkSolver.step(&s, parameters: p, dt: dt, posture: .walking, breathing: false, skeleton: K)
    }

    static func stepStand(_ s: inout WalkState, _ p: WalkParameters, front: Int, dt: Double, _ K: RigSkeleton) -> LabJoints {
        WalkSolver.step(&s, parameters: p, dt: dt, posture: .standing(front: front), breathing: false, skeleton: K)
    }

    /// The walk from rest, run three cycles plus `phase` so the springs settle and the phase lands on `phase`, then moved to
    /// `hipX` (the lab's `warmWalk`).
    mutating func warmWalk(phase: Double, hipX: Double) {
        let p = parameters
        loco.walk = WalkState(slopeDegrees: p.slopeDegrees)
        let total = (3 + phase) * p.cycleDuration
        let n = Int((total * 240).rounded(.up))
        let K = skeleton
        for _ in 0..<n { _ = Self.stepWalk(&loco.walk, p, dt: total / Double(n), K) }
        WalkSolver.move(&loco.walk, toHipX: hipX)
        loco.walk.phase = phase
    }

    /// The stand from rest, one second so the arms settle, then moved to `x` (the lab's `warmStand`).
    mutating func warmStand(x: Double, front: Int) {
        let p = parameters
        loco.standFront = front
        loco.stand = WalkState(slopeDegrees: p.slopeDegrees)
        let K = skeleton
        for _ in 0..<240 { _ = Self.stepStand(&loco.stand, p, front: front, dt: Self.dt, K) }
        WalkSolver.move(&loco.stand, toHipX: x)
        loco.standJoints = Self.stepStand(&loco.stand, p, front: front, dt: Self.dt, K)
    }

    mutating func startWalking(x: Double, phase: Double) {
        warmWalk(phase: phase, hipX: x)
        loco.mode = .walk
        loco.transition = nil
        loco.pins = Sides(nil, nil)
        loco.handOver = nil
        let K = skeleton
        loco.walkJoints = Self.stepWalk(&loco.walk, parameters, dt: Self.dt, K)
    }

    mutating func startStanding(x: Double, front: Int) {
        warmStand(x: x, front: front)
        loco.mode = .stand
        loco.transition = nil
        loco.pins = Sides(nil, nil)
        loco.handOver = nil
    }

    /// Stop on the walk's foot plant (the lab's `beginStop`): the planted foot stays where it struck (pinned, rolling flat),
    /// the hip brakes at a constant rate (τ = 2d / v) to stand over it, and the other foot steps up beside it.
    mutating func beginStop(lead: Int) {
        guard let j = loco.walkJoints else { return }
        let K = skeleton, g = WalkSolver.stepGeometry(parameters, slope: parameters.slopeDegrees, skeleton: K)
        let th = parameters.slopeDegrees
        let planted = kin.contact(j.legs[lead], support: th, ground: tangent), trailing = kin.contact(j.legs[1 - lead], support: th, ground: tangent)
        let root = planted.x - K.standFeet.front, h0 = loco.walk.hipX, v = g.distance / g.cycle, d = root - h0
        let duration = min(0.8, max(0.35, 2 * d / v, Self.downhillStop(parameters, K)))
        warmStand(x: root, front: lead)
        loco.mode = .toStand
        loco.stopRequested = false
        // t reaches 0 at this step's end: the hip starts at h0.
        loco.transition = Loco.Transition(t: -Self.dt, duration: duration, x0: h0, x1: root, m0: v * duration, m1: 0, foot: lead)
        loco.pins[lead] = .planted(x: planted.x)
        loco.pins[1 - lead] = .step(from: trailing, toX: root + K.standFeet.back, toRoll: 0, off: 0.1, land: 0.85, push: min(trailing.roll, -20))
    }

    /// The least time a stop takes on a downhill (2 December 2026, Go's downhill, D-UI-24): as long as the same stop takes on level
    /// ground, braking from where the walk's heel lands there; 0 on level ground and uphill, which are as before, bit for bit. The
    /// walk's heel lands nearer the hip on a downhill (`WalkGait.biasSlope`, the lab's uphill rate carried below level), so braking
    /// over the shorter way ended the stop sooner, and the trailing foot, stepping up beside the planted one over the same share of
    /// the stop, swung up faster than any stride (`CalmFigureTests.walkToSeat`: 74 PSD px in a 30 fps frame on −6°, against the
    /// stride's 56; 64.5 with this).
    static func downhillStop(_ parameters: WalkParameters, _ K: RigSkeleton) -> Double {
        guard parameters.slopeDegrees < 0 else { return 0 }
        let level = WalkSolver.stepGeometry(parameters, slope: 0, skeleton: K)
        return 2 * (level.c0 - K.standFeet.front) / level.speed
    }

    /// Start walking with one step (the lab's `beginWalk`): the back foot pushes off and steps to where the walk's heel strikes,
    /// the hip speeds up at a constant rate, and the walk (run alongside from the right phase) takes over at that heel strike.
    mutating func beginWalk() {
        guard loco.standJoints != nil else { return }
        let front = loco.standFront, root = loco.stand.hipX
        let K = skeleton, g = WalkSolver.stepGeometry(parameters, slope: parameters.slopeDegrees, skeleton: K), v = g.distance / g.cycle
        let d = K.standFeet.front - g.c0 + 0.5 * g.distance   // the walk's hip at the hand-over, ahead of the stand's
        let duration = min(0.8, max(0.35, 2 * d / v)), handOver = root + d
        let handPhase = front == 0 ? 0.5 : 0.0   // the back foot's heel strike
        let phase = ((handPhase - duration / g.cycle).truncatingRemainder(dividingBy: 1) + 1).truncatingRemainder(dividingBy: 1)
        warmWalk(phase: phase, hipX: handOver - v * duration)
        loco.walkJoints = Self.stepWalk(&loco.walk, parameters, dt: Self.dt, K)
        loco.mode = .toWalk
        loco.walkRequested = false
        loco.transition = Loco.Transition(t: Self.dt, duration: duration, x0: root, x1: handOver, m0: 0, m1: v * duration, foot: 1 - front)
        let contacts = standContacts()
        loco.pins[front] = .planted(x: contacts[front].x)
        loco.pins[1 - front] = .step(from: contacts[1 - front], toX: handOver + g.c0, toRoll: g.strike, off: 0.15, land: 1, push: -22)
    }

    /// One locomotion step (the lab's `stepLoco`).
    mutating func stepLocomotion(_ events: inout [Event]) {
        let p = parameters, K = skeleton
        if loco.mode != .stand {
            let before = loco.walk.phase
            let j = Self.stepWalk(&loco.walk, p, dt: Self.dt, K)
            loco.walkJoints = j
            let plant = j.phase < before ? 0 : before < 0.5 && j.phase >= 0.5 ? 1 : -1
            if plant >= 0 && loco.mode == .walk {
                events.append(Event(time: stepTime, name: "footPlant", source: "walk", data: .object(["foot": .number(Double(plant))])))
                if loco.stopRequested { beginStop(lead: plant) }
            }
        }
        // A clip's hand-over moves the stand before its step, so the stand's pose and its feet move together.
        if let h = loco.handOver {
            if loco.mode == .stand {
                if let x = h.hipX { WalkSolver.move(&loco.stand, toHipX: x) }
                if let front = h.front { loco.standFront = front }
            }
            loco.handOver = nil
        }
        if loco.mode != .walk { loco.standJoints = Self.stepStand(&loco.stand, p, front: loco.standFront, dt: Self.dt, K) }
        if var transition = loco.transition {
            transition.t += Self.dt
            loco.transition = transition
            if transition.t >= transition.duration {
                let toWalk = loco.mode != .toStand
                if toWalk {
                    events.append(Event(time: stepTime, name: "footPlant", source: "walk", data: .object(["foot": .number(Double(transition.foot))])))
                }
                loco.mode = toWalk ? .walk : .stand
                loco.transition = nil
                loco.pins = Sides(nil, nil)
                events.append(Event(time: stepTime, name: toWalk ? "walking" : "stopped", source: "locomotion"))
            }
        }
    }

    /// The locomotion pose as channels (the lab's `locoPose`): the walk, the stand, or a crossfade between them with the hip on
    /// its cubic and the transition's feet.
    func locomotionPose() -> LocoPose {
        let th = parameters.slopeDegrees
        let walkPose = loco.mode == .stand ? nil : loco.walkJoints.map { kin.decompose($0, rootX: loco.walk.hipX, tangent: tangent) }
        let standPose = loco.mode == .walk ? nil : loco.standJoints.map { kin.decompose($0, rootX: loco.stand.hipX, tangent: tangent) }
        guard let standPose, let standJoints = loco.standJoints else {
            let j = loco.walkJoints!
            return LocoPose(channels: walkPose!, walkShare: 1, bow: j.arms.map(\.bow), feet: [])
        }
        guard let walkPose, let walkJoints = loco.walkJoints, let f = loco.transition else {
            return LocoPose(channels: standPose, walkShare: 0, bow: standJoints.arms.map(\.bow), feet: [])
        }
        let u = min(1, max(0, f.t / f.duration)), w = RigMath.smoother(u), ws = loco.mode == .toStand ? w : 1 - w
        var p = ChannelPose()
        for c in 0..<ChannelPose.count { p[c] = RigMath.lerp(walkPose[c], standPose[c], ws) }
        // The hip's path along the ground: a cubic from where it was to where it will be, with the speeds at both ends; plus
        // the stand's idle sway as it takes over.
        let hipX = RigMath.hermite(f.x0, f.x1, f.m0, f.m1, u)
        p[ChannelPose.hipX] = hipX + ws * (standJoints.hip.x - loco.stand.hipX) - p[ChannelPose.rootX]
        var feet: [LocoFoot] = []
        for i in 0...1 {
            guard let pin = loco.pins[i] else { continue }
            let cw = kin.contact(walkJoints.legs[i], support: th, ground: tangent)
            switch pin {
            case .planted(let x):
                feet.append(LocoFoot(i: i, x: x, lift: 0, roll: RigMath.lerp(0, cw.roll, 1 - ws), w: 1))
            case .step(let from, let toX, let toRoll, let off, let land, let push):
                // Push off (the heel rises), swing with a lift, land; the flat-heel point eases from start to end.
                let s: (x: Double, lift: Double, roll: Double)
                if u <= off {
                    s = (from.x, 0, RigMath.lerp(from.roll, push, RigMath.smoother(u / off)))
                } else {
                    let v = min(1, (u - off) / (land - off)), dist = abs(toX - from.x)
                    s = (RigMath.lerp(from.x, toX, RigMath.smoother(v)),
                         stepLift * min(1.5, 0.4 + dist) * 16 * v * v * (1 - v) * (1 - v),
                         RigMath.lerp(push, toRoll, RigMath.smoother(v)))
                }
                // The step grows out of the walk's own foot when stopping (it is still pushing off) and into it when
                // starting (its swing lands where the step does), so the foot never lags the moving hip.
                let b = loco.mode == .toStand ? RigMath.smoother(u / 0.6) : 1 - RigMath.smoother((u - 0.4) / 0.6)
                let walkLift = cw.y - groundY(cw.x)
                feet.append(LocoFoot(i: i, x: RigMath.lerp(cw.x, s.x, b), lift: max(0, RigMath.lerp(walkLift, s.lift, b)),
                                     roll: RigMath.lerp(cw.roll, s.roll, b), w: 1))
            }
        }
        // As in the walk, the hip stays within reach of the feet on the ground: a smooth minimum of its height and what they allow.
        // A soft minimum sits below its lowest candidate even where no leg binds, so the clamp eases in over the transition's
        // first `edge` and out over its last (the hip leaves the walk or the stand, and meets the other, where it is), and a foot
        // counts in full once it is down, easing in from `land` above the ground (none joins or leaves the minimum in one step).
        // Applied in full from the first substep to the last, it hopped the whole figure 2 to 7 px in one step (backlog 11).
        let r = skeleton.leg * 0.993, softness = 0.03, land = 0.02, edge = 0.25
        let hipWorldX = p[ChannelPose.rootX] + p[ChannelPose.hipX]
        var candidates = [groundY(p[ChannelPose.rootX]) + p[ChannelPose.rootY] + p[ChannelPose.hipY]], weights = [1.0]
        for foot in feet where foot.lift < land {
            let a = kin.foot(FootContact(x: foot.x, y: groundY(foot.x), roll: foot.roll), support: th, ground: tangent).ankle
            let dx = max(-0.97 * r, min(0.97 * r, a.x - hipWorldX))
            candidates.append(a.y + (r * r - dx * dx).squareRoot())
            weights.append(1 - RigMath.smoother((foot.lift / land).squareRoot()))
        }
        if candidates.count > 1 {
            let m = candidates.min()!
            var sum = 0.0
            for k in candidates.indices { sum += weights[k] * exp(-(candidates[k] - m) / softness) }
            let hy = m - softness * log(sum)
            let ease = RigMath.smoother(u / edge) * RigMath.smoother((1 - u) / edge)
            let clamped = min(p[ChannelPose.hipY], hy - groundY(p[ChannelPose.rootX]) - p[ChannelPose.rootY])
            p[ChannelPose.hipY] = RigMath.lerp(p[ChannelPose.hipY], clamped, ease)
        }
        let bow = Sides(RigMath.lerp(walkJoints.arms.near.bow, standJoints.arms.near.bow, ws),
                        RigMath.lerp(walkJoints.arms.far.bow, standJoints.arms.far.bow, ws))
        return LocoPose(channels: p, walkShare: 1 - ws, bow: bow, feet: feet)
    }

    /// Where a planted prop's tip is in this step (the lab's `plantNow`), or nil without one. Walking, the walk's step at its
    /// phase; standing, planted ahead of the stand's root (a clip that moves the root takes it along by the share it owns the root,
    /// `ownRoot`, `rootX` the root it gives); in a stop or a start the two blended by the walk's share `w`, the tip lifted over
    /// the way between them (up to the step's lift, the more the further apart they are), so it steps to its new spot.
    func plantNow(walkShare w: Double, rootX: Double, ownRoot: Double) -> RigSkeleton.PlantPlan? {
        let K = skeleton
        guard let plant = K.hold?.plant else { return nil }
        let stand = loco.mode == .walk ? nil : K.plantPlan(walking: false, hipX: RigMath.lerp(loco.stand.hipX, rootX, ownRoot), phase: 0, distance: 0,
                                                           tangent: tangent)
        if loco.mode == .stand { return stand }
        // The run (no lab counterpart: the lab's player walks): the cane keeps version 1's pose, as `WalkSolver.step` has it.
        if parameters.gait.isRun { return nil }
        let distance = WalkSolver.stepGeometry(parameters, slope: parameters.slopeDegrees, skeleton: K).distance
        guard let walk = K.plantPlan(walking: true, hipX: loco.walk.hipX, phase: loco.walk.phase, distance: distance, tangent: tangent) else { return nil }
        guard let stand else { return walk }
        let dx = walk.x - stand.x, h = plant.lift
        return RigSkeleton.PlantPlan(x: RigMath.lerp(stand.x, walk.x, w),
                                     lift: RigMath.lerp(stand.lift, walk.lift, w) + 4 * w * (1 - w) * h * dx * dx / (dx * dx + h * h),
                                     tilt: RigMath.lerp(stand.tilt, walk.tilt, w))
    }

    /// Where the stand's feet are meant to be (the lab's `standContacts`, rig v2): flat on the ground at its hip plus
    /// the skeleton's `standFeet` (front, back). The stand solver's own legs miss them slightly (its knee IK is soft), so the player
    /// pins standing feet here: exactly, through the stand's sway, and at the points the stop's and the start's pins use, so no
    /// foot jumps at a hand-over.
    func standContacts() -> Sides<FootContact> {
        let hipX = loco.stand.hipX, front = loco.standFront, standFeet = skeleton.standFeet
        return Sides(0, 1).map { i -> FootContact in
            let x = hipX + (i == front ? standFeet.front : standFeet.back)
            return FootContact(x: x, y: groundY(x), roll: 0)
        }
    }

    /// The stand's feet stay where they are while a clip moves the hip over them; a clip that owns a thigh or shin frees that
    /// foot (the lab's `standPins`). Version 2: a clip's foot locks (`pins`, 0…1) replace that rule for a foot, each blended in
    /// by its clip's weight in the order the clips started.
    func standPins(own: [Double], locks: [(side: Int, value: Double, weight: Double)]) -> [LocoFoot] {
        let contacts = standContacts()
        return (0...1).compactMap { i -> LocoFoot? in
            let c = contacts[i]
            var w = 1 - max(own[FigureClip.Bone.thigh(i).index], own[FigureClip.Bone.shin(i).index])
            for lock in locks where lock.side == i { w = RigMath.lerp(w, lock.value, lock.weight) }
            return w > 0 ? LocoFoot(i: i, x: c.x, lift: c.y - groundY(c.x), roll: c.roll, w: w) : nil
        }
    }
}
