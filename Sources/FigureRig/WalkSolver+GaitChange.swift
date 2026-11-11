import Foundation

/// A change of gait while moving (9 November 2026; the lab's `G` and `F`, `lab/rig.js`, "A change of gait"): the walk turning into
/// the run and back, or one walk set into another. The old gait eases into the new one key by key over `change` seconds
/// (smootherstep): the speed, the cadence, the stance's share, the lift, the lean and the arms change together and the phase runs
/// on, so no stride stutters. The constant gait places a standing foot at `hipX + c0 − D p` and lifts it at `p = beta`, which is
/// right only while D, beta and the cycle stay as they are; so from the start of a change until each foot has landed once after
/// it (`anchored`):
/// - a foot on the ground stands at the heel point it landed on (`anchor`, along x), and its roll (heel strike, flat foot, heel
///   rise) runs by how far the hip has passed it against how far the gait in force carries the hip over a stance (`D beta`): it
///   lifts where the gait in force would lift it, so no foot is left behind out of reach (a run's short stance turning into the
///   walk's long one) or lifted before its time;
/// - a foot leaving the ground starts its swing from where it is, at the speed it has (`TakeOff`), and swings until the phase
///   lands it at the gait's landing point (half a cycle after the other foot, as always) at rest in the world, the landing point's
///   own motion taken out of the swing's end.
/// With a constant gait these are the constant gait's own positions and times (`WalkSolver.foot`), so once each foot has landed
/// after the change the solver goes back to them. A walk that never changes gait never enters any of this: its arithmetic is the
/// walk's as it was, bit for bit.
extension WalkSolver {
    /// How long a change of gait takes (s): about two steps of the walk, three of the run.
    static let gaitChange = 0.7
    /// The time step (s) over which a changing gait's rates and a take-off's speed are read.
    static let rateStep = 1e-3
    /// How far ahead (s) the arms read a change of gait to or from a run, and the share of the change over which that lead builds
    /// up (`armGait`).
    static let armsAhead = 0.2
    static let armsAheadIn = 0.15

    /// The gait the arms' targets read (the lab's `armGait`, 9 November 2026, docs/research/2026-11-09-run-arms.md): `w`, the gait in
    /// force, or, while a change of gait to or from a run (a gait with `armLead`) is under way, the change `armsAhead` seconds
    /// further on, that lead built up over the change's first `armsAheadIn` (smootherstep, so the targets start from the gait in
    /// force without a step). Read on time, the arms' springs (trailing a moving target by 0.10 and 0.13 s) folded the elbows from
    /// the walk's 14–30° to the run's 80–93° late in the change, as the run's quicker swing came in, and a hand moved 86 px in a
    /// 30 fps frame (the run's own fastest point 66); ahead, the arms bend and pick up the new swing a little before the legs, as a
    /// runner's arms lead the break into a run (75 px). Every other change (one walk set to another) reads the gait in force.
    static func armGait(_ g: GaitState, _ w: WalkGait) -> WalkGait {
        guard g.k < 1, let from = g.from, let set = g.set, from.armLead != 0 || set.armLead != 0 else { return w }
        return g.gait(at: min(1, g.k + armsAhead / gaitChange * RigMath.smoother(g.k / armsAheadIn)))
    }

    /// The gait in force: the set asked for (`set`, nil before the first step), the set a change eases from (`from`), and how far
    /// the change has gone (`k`, 1 when none is under way); the feet while they are anchored.
    struct GaitState: Sendable, Equatable {
        var set: WalkGait?
        var from: WalkGait?
        var k = 1.0
        var anchored = false
        var feet = Sides(FootHold(), FootHold())

        /// The gait at `k` of the change (`set` from 1 on).
        func gait(at k: Double) -> WalkGait {
            k >= 1 ? set! : WalkGait.mixed(from!, set!, RigMath.smoother(k))
        }

        /// The feet are back on the constant gait.
        mutating func releaseFeet() {
            anchored = false
            feet = Sides(FootHold(), FootHold())
        }
    }

    /// One foot while anchored: its phase at the last step, where it landed (the heel's flat point along x) or its take-off while it
    /// swings, and whether it has landed since the change ended (`clean`).
    struct FootHold: Sendable, Equatable {
        var phase: Double?
        var anchor: Double?
        var swing: TakeOff?
        var clean = false
    }

    /// A foot leaving the ground (the lab's take-off): where the ankle was against the hip (x) and the ground (y), its velocity per
    /// unit of phase (against the hip; against the ground), its pitch and turn rate per unit of phase, the toe's bend, and the phase
    /// it left at.
    struct TakeOff: Sendable, Equatable {
        var start: Vec2
        var velocity: Vec2
        var pitch: Double
        var turn: Double
        var toe: Double
        var leftAt: Double
    }

    /// How the gait in force changes, per second: the landing point c0 and the stance's length D beta; and the gait `rateStep`
    /// seconds before. A constant gait: zero rates, `before` the gait itself, `moving` false.
    struct GaitRates {
        var landing = 0.0
        var reach = 0.0
        var before: Gait
        var dt = WalkSolver.rateStep
        var moving = false
    }

    /// A run's foot in the air holds the hip down less (`airReach`) for most of its swing: not over its first 30 % (the trailing
    /// leg pushes off straight) and its last 12 % (the landing foot reaches the ground).
    static func airEase(_ u: Double) -> Double { RigMath.smoother(u / 0.3) * RigMath.smoother((1 - u) / 0.12) }

    /// The gait in force for this step (the lab's `gaitInForce`): `want`, or the change from the gait before it under way. A new
    /// set starts a change from the gait in force now (a change under way is taken over from where it is), anchoring the feet
    /// where the constant gait has them before this step moves the hip and the phase.
    static func gaitInForce(_ s: inout WalkState, want: WalkGait, dt: Double, parameters p: WalkParameters, slope th: Double,
                            _ K: RigSkeleton) -> WalkGait {
        if s.gait.set == nil {
            s.gait.set = want
            s.gait.from = nil
            s.gait.k = 1
        }
        if want != s.gait.set! {
            let now = s.gait.k >= 1 ? s.gait.set! : s.gait.gait(at: s.gait.k)
            if !s.gait.anchored { anchorFeet(&s, gait(p, now, slope: th), K) }
            s.gait.feet.near.clean = false
            s.gait.feet.far.clean = false
            s.gait.from = now
            s.gait.set = want
            s.gait.k = 0
        }
        if s.gait.k < 1 { s.gait.k = min(1, s.gait.k + dt / gaitChange) }
        return s.gait.k >= 1 ? s.gait.set! : s.gait.gait(at: s.gait.k)
    }

    /// The feet as the constant gait `g` has them now: anchors for the feet on the ground, take-offs for the feet in the air.
    static func anchorFeet(_ s: inout WalkState, _ g: Gait, _ K: RigSkeleton) {
        s.gait.anchored = true
        let phases = [s.phase, (s.phase + 0.5).truncatingRemainder(dividingBy: 1)]
        for side in 0...1 {
            let p = phases[side]
            var hold = FootHold(phase: p)
            if p < g.stance {
                hold.anchor = s.hipX + g.landing - g.distance * p
            } else {
                hold.swing = takeOff(anchor: nil, u: 1, p, hipX: s.hipX, g, nil, K)
            }
            s.gait.feet[side] = hold
        }
    }

    /// The rates of the change under way (the lab's `gaitRates`), for the gait in force `g`.
    static func gaitRates(_ state: GaitState, _ g: Gait, parameters p: WalkParameters, slope th: Double) -> GaitRates {
        guard state.k < 1, state.from != nil else { return GaitRates(before: g) }
        let k0 = max(0, state.k - rateStep / gaitChange), k1 = min(1, state.k + rateStep / gaitChange)
        let a = gait(p, state.gait(at: k0), slope: th), b = gait(p, state.gait(at: k1), slope: th)
        let per = 1 / ((k1 - k0) * gaitChange)
        let back = (state.k - k0) * gaitChange
        return GaitRates(landing: (b.landing - a.landing) * per, reach: (b.distance * b.stance - a.distance * a.stance) * per,
                         before: a, dt: back != 0 ? back : rateStep, moving: true)
    }

    /// Foot `side` at phase `p` while anchored (the lab's `footAnchored`). Landing (the phase wrapped while it swung): anchored
    /// where the heel came down, the gait's landing point a moment ago (the hip and the landing point taken back by the phase since).
    static func anchoredFoot(_ state: inout GaitState, _ side: Int, _ p: Double, hipX: Double, _ g: Gait, _ rates: GaitRates,
                             _ K: RigSkeleton) -> Foot {
        var hold = state.feet[side]
        defer { state.feet[side] = hold }
        if let last = hold.phase, p < last - 0.5, hold.swing != nil {
            hold.anchor = hipX + g.landing - rates.landing * p * g.cycle - g.distance * p
            hold.swing = nil
            if state.k >= 1 { hold.clean = true }
        }
        hold.phase = p
        if hold.swing == nil {
            guard let anchor = hold.anchor else { return foot(p, hipX: hipX, g, K) }   // (never: a held foot stands or swings)
            let u = (hipX + g.landing - anchor) / (g.distance * g.stance)
            if u < 1 { return stance(u * g.stance, hipX: hipX, g, K, anchor: anchor) }
            hold.swing = takeOff(anchor: anchor, u: u, p, hipX: hipX, g, rates, K)
        }
        return swing(from: hold.swing!, p, hipX: hipX, g, landingRate: rates.landing, K)
    }

    /// A foot leaving the ground, its stance `u` (≥ 1) of the way (the lab's `takeOff`): when it ended (the overshoot taken back at
    /// the stance's own rate), and from there as `TakeOff` holds it. Without an anchor (a change starting): the constant gait's
    /// take-off, `foot`'s. With one, while the gait changes: the stance's speed over the last `rates.dt` seconds (its length, its
    /// roll and its push change under the foot).
    static func takeOff(anchor: Double?, u: Double, _ p: Double, hipX: Double, _ g: Gait, _ rates: GaitRates?, _ K: RigSkeleton) -> TakeOff {
        let tn = g.tangent, b = g.stance, h = 1e-3
        guard let anchor, let rates else {
            let hipAtOff = hipX - g.distance * (p - b)
            let s0 = stance(b - 1e-6, hipX: hipAtOff, g, K), s1 = stance(b - 1e-6 - h, hipX: hipAtOff, g, K)
            let dAx = (s0.ankle.x - s1.ankle.x) / h, dAy = (s0.ankle.y - s1.ankle.y) / h
            return TakeOff(start: Vec2(x: s0.ankle.x - hipAtOff, y: s0.ankle.y - g.groundY(s0.ankle.x)), velocity: Vec2(x: dAx, y: dAy - tn * dAx),
                           pitch: s0.pitch, turn: (s0.pitch - s1.pitch) / h, toe: s0.toe, leftAt: b)
        }
        let cycle = g.cycle, reach = g.distance * b
        let du = (g.distance / cycle + rates.landing - rates.reach * u) / reach   // the stance's progress per second
        let late = max(0, (u - 1) / du), leftAt = p - late / cycle, hipAtOff = hipX - g.distance / cycle * late
        let s0 = stance(b - 1e-6, hipX: hipAtOff, g, K, anchor: anchor)
        let vx: Double, vy: Double, vp: Double
        if !rates.moving {
            let s1 = stance(b - 1e-6 - h, hipX: hipAtOff, g, K, anchor: anchor)
            vx = (s0.ankle.x - s1.ankle.x) / h - g.distance
            vy = (s0.ankle.y - s1.ankle.y) / h - tn * (s0.ankle.x - s1.ankle.x) / h
            vp = (s0.pitch - s1.pitch) / h
        } else {
            let d = rates.dt, before = rates.before
            let s1 = stance((1 - du * d) * before.stance, hipX: hipAtOff, before, K, anchor: anchor)
            let wx = (s0.ankle.x - s1.ankle.x) / d, wy = (s0.ankle.y - s1.ankle.y) / d
            vx = (wx - g.distance / cycle) * cycle
            vy = (wy - tn * wx) * cycle
            vp = (s0.pitch - s1.pitch) / d * cycle
        }
        return TakeOff(start: Vec2(x: s0.ankle.x - hipAtOff, y: s0.ankle.y - g.groundY(s0.ankle.x)), velocity: Vec2(x: vx, y: vy),
                       pitch: s0.pitch, turn: vp, toe: s0.toe, leftAt: leftAt)
    }

    /// The swing from a kept take-off to where the gait in force lands the heel at the phase's wrap (the lab's `swingFrom`: `foot`'s
    /// curves). While the gait changes the landing point moves against the hip (`landingRate`): the end tangent takes that out.
    static func swing(from s: TakeOff, _ p: Double, hipX: Double, _ g: Gait, landingRate: Double, _ K: RigSkeleton) -> Foot {
        let th = g.slope, tn = g.tangent
        let sw = 1 - s.leftAt, u = (p - s.leftAt) / sw, pitchAtStrike = th + g.strike
        let heel = RigMath.rotate(Vec2(x: K.heel, y: K.ankleHeight), pitchAtStrike)
        let end = Vec2(x: g.landing + heel.x, y: heel.y - tn * heel.x)
        let rx = RigMath.hermite(s.start.x, end.x, s.velocity.x * sw, -(g.distance + landingRate * g.cycle) * sw, u)
        let ry = RigMath.hermite(s.start.y, end.y, s.velocity.y * sw, 0, u) + g.lift * lift(u, peak: g.liftPeak)
        let ax = hipX + rx
        return Foot(ankle: Vec2(x: ax, y: g.groundY(ax) + ry), pitch: RigMath.hermite(s.pitch, pitchAtStrike, s.turn * sw, 0, u),
                    toe: s.toe * (1 - RigMath.smoother(u / 0.35)), air: u)
    }
}
