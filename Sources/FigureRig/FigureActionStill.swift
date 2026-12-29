import Foundation

/// A clip's pose at one of its times, without the clock: for widgets, Reduce Motion and previews (the lab's `evalStatic`, the
/// action editor's pose), with a version 5 clip's deformations at that time.
public struct FigureActionStill: Sendable, Equatable {
    /// The first PSD's 20 parts, every part once, back to front in the clip's draw order, each with its attachment. Figure
    /// space's origin is the ground under the root (`FigureOrigin`): the still stand's hip, at the clip's start.
    public let pose: FigurePose
    public let joints: FigureJoints
    /// The attachments by part in the first PSD's names (as `FigureActionPlayer.attachments`): "none" hides a part.
    public let attachments: [String: String]
    /// The attachments by step 2 slot (as `FigureActionPlayer.slotAttachments`), the look-at's eyes included.
    public let slotAttachments: [String: String]
    /// The clip's draw order at that time, or nil for the rig's.
    public let drawOrder: FigureClip.DrawOrder?
    /// The head's look-at at that time, or nil when the clip does not aim it.
    public let look: FigureActionPlayer.Look?
}

extension FigureActionPlayer {
    /// `clip` at its time `t` (s) over the still stand at the origin (the lab's `evalStatic`, rig v2 and format versions 1 to
    /// 5): no clock, no springs, no breathing or blinks, no walk; the stand's feet pinned where the stand means them (the clip's
    /// own `pins` and the legs it owns free them). An unkeyed IK channel captures the clip's own pose where that effector's
    /// activation began (a relative foot target: the stand's foot there). `seat`: lab units, as `FigureActionPlayer.seat`; nil
    /// uses the seat the clip was authored with. `front`: the stand's front foot (0 near, 1 far), which also names the feet of
    /// a clip that names them by stance. A time that is not finite reads as 0; the parameters are held in range as the
    /// player's are.
    public static func still(
        of clip: FigureClip, at t: Double, parameters: WalkParameters = WalkParameters(), seat: FigureClip.Seat? = nil,
        front: Int = 0, stripTolerance: Double = FigureRig.defaultStripTolerance, body: FigureBody = .reference
    ) -> FigureActionStill {
        let (frame, player) = stillFrame(of: clip, at: t, parameters: parameters, seat: seat, front: front, stripTolerance: stripTolerance,
                                         body: body)
        let attachments = frame.attachments(.firstPSD)
        let look = frame.look.map {
            Look(x: $0.target.x * RigSkeleton.unit, y: -$0.target.y * RigSkeleton.unit, weight: $0.weight, error: $0.error, eyes: $0.eyes)
        }
        return FigureActionStill(
            pose: pose(frame, flex: player.parameters.flex, layout: player.layout, skeleton: player.skeleton), joints: FigureJoints(frame.joints),
            attachments: attachments, slotAttachments: frame.attachments(.slots), drawOrder: frame.drawOrder, look: look
        )
    }

    /// The still's frame (lab space: the still stand's root at x = 0) and the player whose spaces and layout made it.
    /// `c2Weights`: the posing player's option of that name (its gap fades pose stills as it plays). `body`: whose still; the clip
    /// is retargeted onto another body unless `onBody` says it already is (a playing clip's, for the gap fades), and its own seat
    /// with it (a seat given from outside is the body's already).
    static func stillFrame(
        of clip: FigureClip, at t: Double, parameters: WalkParameters, seat: FigureClip.Seat?, front: Int, stripTolerance: Double,
        c2Weights: Bool = false, body: FigureBody, onBody: Bool = false, probe: Bool = false
    ) -> (PlayerFrame, FigureActionPlayer) {
        var player = FigureActionPlayer(
            parameters: parameters, clips: FigureClipLibrary([clip]), options: Options(breathing: false, blinks: false, c2Weights: c2Weights),
            stripTolerance: stripTolerance, body: body, clipsOnBody: onBody, keepsCorners: false
        )
        let playable = player.playable[clip.name] ?? PlayableClip(clip)
        if let seat, isValid(seat) { player.seatPlace = seat } else { player.seatPlace = playable.clip.stageSeat }
        let evaluation = StillEvaluation(player: player, clip: playable, front: front == 1 ? 1 : 0, probe: probe)
        return (evaluation.frame(at: t.isFinite ? t : 0), evaluation.player)
    }
}

/// The lab's `evalStatic` over a player's spaces and kinematics: one clip, its instance at root 0, the still stand under it.
///
/// A final class that reads the player through small values (`kin`, `spaces` and the rest below), 12 November 2026. Unoptimized
/// builds copy a struct's whole `self` into a stack temporary at every call on it, and its pose recurses (`resolve` poses the
/// clip again where an unkeyed target's activation began), so as a struct holding the player (1,656 bytes, the player 1,120 of
/// them) one frame of `pose(at:upto:)` took about 110 KB, twice on the stack: a focus-end stretch's fade overflowed a 512 KB
/// worker stack on the Mac (SIGBUS, `SceneAnimationHoldTests`). Every value is as before.
final class StillEvaluation {
    /// The player whose spaces and layout make the still (after `reference(_:)` has run on it).
    let player: FigureActionPlayer
    let clip: PlayableClip
    let targets: [(effector: FigureClip.Effector, target: FigureClip.Target)]
    let pins: [(side: Int, keys: [FigureClip.Key])]
    /// The still stand's channels, the feet it pins, and the bones the clip owns (an override clip's mask).
    let base: ChannelPose
    let contacts: Sides<FootContact>
    let own: [Double]
    let reference: [Double]?
    /// The captures of unkeyed target channels, by effector (the lab's `inst.cap`).
    var captures = [Instance.Capture?](repeating: nil, count: FigureClip.Effector.allCases.count)
    /// The player's, read without copying the player.
    let kin: ClipKinematics
    let spaces: TargetSpaces
    let skeleton: RigSkeleton
    let tangent: Double
    let slopeDegrees: Double
    let c2Weights: Bool
    /// Whether this still only measures the seat (`FigureActionPlayer.seatTipOffset`): the stick is not worked out in it.
    let probe: Bool
    let retarget: ClipRetarget?
    let scarf: SpringSettings

    /// Indirect: a frame is 576 bytes, and unoptimized builds give each result passed on its own stack slot.
    indirect enum Result {
        case capture(Instance.Capture?)
        case frame(PlayerFrame)
    }

    init(player: FigureActionPlayer, clip: PlayableClip, front: Int, probe: Bool = false) {
        var player = player
        self.probe = probe
        self.clip = clip
        targets = clip.targets(front: front)
        pins = clip.pins(front: front)
        // The still stand at root 0 (the lab's `rigStill.solve('standing', 0, true)`): no time, the arms at their targets.
        var p = player.parameters
        p.secondary = false
        var state = WalkState(slopeDegrees: p.slopeDegrees)
        let stand = WalkSolver.step(&state, parameters: p, dt: 0, posture: .standing(front: front), breathing: false, skeleton: player.skeleton)
        base = player.kin.decompose(stand, rootX: 0, tangent: player.tangent)
        let tangent = player.tangent, standFeet = player.skeleton.standFeet
        contacts = Sides(0, 1).map { i -> FootContact in
            let x = i == front ? standFeet.front : standFeet.back
            return FootContact(x: x, y: x * tangent, roll: 0)
        }
        var own = [Double](repeating: 0, count: FigureClip.Bone.allCases.count)
        if clip.clip.mode == .override { for (b, m) in clip.maskBones { own[b] = m } }
        self.own = own
        reference = player.reference(clip)
        kin = player.kin
        spaces = player.spaces
        skeleton = player.skeleton
        self.tangent = player.tangent
        slopeDegrees = player.parameters.slopeDegrees
        c2Weights = player.options.c2Weights
        retarget = player.retarget
        scarf = player.springBase[.scarf]
        self.player = player
    }

    /// The pose at `t`.
    func frame(at t: Double) -> PlayerFrame {
        guard case .frame(let frame) = pose(at: t, upto: nil) else {
            let j = kin.forward(base, tangent: tangent)
            return PlayerFrame(joints: j, hairRotation: 0, tuftRotation: Sides(0, 0), channels: base, swaps: SwapList(), blink: nil,
                               look: nil, drawOrder: nil, walkShare: 0, springs: .defaults)
        }
        return frame
    }

    /// The target's sample at `t` (weight clamped to 0…1, as the player samples it), at full instance weight.
    func sample(_ e: FigureClip.Effector, _ target: FigureClip.Target, at t: Double) -> TargetSample {
        let seam = clip.seam
        let weight = min(1, max(0, FigureClip.value(of: target.weight, at: t, seam: seam, weight: c2Weights)))
        return TargetSample(
            effector: e, space: target.space, clipWeight: weight,
            x: target.x.map { FigureClip.value(of: $0, at: t, seam: seam) }, y: target.y.map { FigureClip.value(of: $0, at: t, seam: seam) },
            roll: target.roll.map { FigureClip.value(of: $0, at: t, seam: seam) },
            rot: target.rot.map { FigureClip.value(of: $0, at: t, seam: seam) },
            reach: target.reach, fold: target.fold, eyes: target.eyes, relative: target.relative == true,
            track: 0, instance: 0, weight: weight
        )
    }

    /// When the effector's current activation began (the lab's `activationStart`): the start of the run of positive weight
    /// that holds `t` (0 when it runs from the start), or nil when the weight at `t` is not positive.
    static func activationStart(_ keys: [FigureClip.Key], _ t: Double, seam: FigureClip.Loop? = nil, c2Weights: Bool = false) -> Double? {
        guard FigureClip.value(of: keys, at: t, seam: seam, weight: c2Weights) > 0 else { return nil }
        var start = 0.0
        for (i, k) in keys.enumerated() where k.t <= t && k.v <= 0 {
            start = k.ease == .hold && i + 1 < keys.count ? keys[i + 1].t : k.t
        }
        return min(start, t)
    }

    func needsCapture(_ s: TargetSample) -> Bool {
        s.relative || s.x == nil || s.y == nil || (s.effector.isFoot && s.roll == nil)
    }

    /// The effector's position at the pose being built (`upto`: the pose stops there and returns this).
    func capture(_ s: TargetSample, _ p: ChannelPose, _ j: LabJoints?) -> Result {
        .capture(spaces.origin(s.space, anchorX: 0, p, j).map { spaces.capture(s, $0, p, j) })
    }

    /// The lab's `resolve`: an unkeyed or relative channel captures the clip's own pose where the activation began, posing
    /// the clip up to this effector at that time when it began earlier.
    func resolve(_ s: TargetSample, at t: Double, _ p: ChannelPose, _ j: LabJoints?, upto: FigureClip.Effector?)
        -> (origin: SpaceOrigin, x: Double, y: Double, roll: Double)? {
        let e = s.effector, spec = targets.first { $0.effector == e }!.target
        if needsCapture(s) && captures[e.index] == nil {
            guard let start = Self.activationStart(spec.weight, t, seam: clip.seam, c2Weights: c2Weights), let origin = spaces.origin(s.space, anchorX: 0, p, j) else { return nil }
            if abs(start - t) < 1e-9 || upto == e {
                captures[e.index] = spaces.capture(s, origin, p, j)
            } else if case .capture(let held) = pose(at: start, upto: e) {
                captures[e.index] = held
            }
        }
        return target(s, p, j)
    }

    /// The lab's `target`: keyed channels as sampled, unkeyed ones from the capture (taken now if there is none); a relative
    /// target's keyed channels are offsets from the capture.
    func target(_ s: TargetSample, _ p: ChannelPose, _ j: LabJoints?) -> (origin: SpaceOrigin, x: Double, y: Double, roll: Double)? {
        guard let origin = spaces.origin(s.space, anchorX: 0, p, j) else { return nil }
        let e = s.effector
        if needsCapture(s) && captures[e.index] == nil { captures[e.index] = spaces.capture(s, origin, p, j) }
        let held = captures[e.index]
        if s.relative {
            return (origin, held!.x + (s.x ?? 0), held!.y + (s.y ?? 0), held!.roll + (s.roll ?? 0))
        }
        return (origin, s.x ?? held!.x, s.y ?? held!.y, e.isFoot ? (s.roll ?? held!.roll) : 0)
    }

    /// A hand towards its target (the lab's `reachHand`; a hand resting on a leg within the elbow's limits, `ClipKinematics.resting(onLeg:)`, `opened`).
    func reachHand(_ j: inout LabJoints, _ s: TargetSample, _ tg: (origin: SpaceOrigin, x: Double, y: Double, roll: Double)) {
        let side = s.effector.side
        let onLeg = kin.resting(onLeg: spaces.world(tg.origin, tg.x, tg.y), space: s.space, arm: side, hand: s.reach == .hand, rot: s.rot.map { $0 + tg.origin.turn },
                                fold: s.fold, soft: PlayerTuning.armSoft, j)
        let point = kin.opened(onLeg, arm: side, hand: s.reach == .hand, rot: s.rot.map { $0 + tg.origin.turn }, fold: s.fold, soft: PlayerTuning.armSoft, j)
        if s.rot == nil && s.reach != .hand {
            kin.arm(&j, side, to: point, weight: s.weight, soft: PlayerTuning.armSoft, fold: s.fold)
        } else {
            kin.reach(&j, side, to: point, weight: s.weight, soft: PlayerTuning.armSoft, hand: s.reach == .hand,
                      rot: s.rot.map { $0 + tg.origin.turn }, fold: s.fold)
        }
    }

    /// The lab's `poseAt(tt, upto)`: the clip's channels over the still stand, the hip target, forward kinematics, the stand's
    /// pinned feet, the foot targets, the hands and the look-at; the scarf hung still; the swaps and the draw order. Each stage
    /// is a function of its own (12 November 2026), so that while a target's capture poses the clip again (`resolve`), only
    /// this short frame and the stage's own are on the stack, not the temporaries of every stage at once.
    func pose(at t: Double, upto: FigureClip.Effector?) -> Result {
        let lagIK = clip.overlapWeights(targets, at: t, c2Weights: c2Weights)
        var p = channels(at: t, lagIK: lagIK)
        let samples = targets.map { sample($0.effector, $0.target, at: t) }
        if let early = placeHip(&p, samples, at: t, upto: upto) { return early }
        var j = kin.forward(p, tangent: tangent)
        pinStandFeet(&j, p, at: t)
        if let early = placeFeet(&j, p, samples, at: t, upto: upto) { return early }
        var look: LookResult?
        if let early = placeHandsAndLook(&j, &p, &look, samples, at: t, upto: upto) { return early }
        if upto != nil { return .capture(nil) }
        return .frame(finish(&j, p, look: look, at: t, lagIK: lagIK, samples: samples))
    }

    /// Whether a target takes part: weighted now, or the one the pose is built up to.
    private static func isActive(_ s: TargetSample, _ upto: FigureClip.Effector?) -> Bool { s.weight > 0 || upto == s.effector }

    /// The clip's channels over the still stand.
    private func channels(at t: Double, lagIK: [Double]?) -> ChannelPose {
        let additive = clip.clip.mode == .additive
        var p = base
        for (n, (c, keys)) in clip.channels.enumerated() {
            let v = FigureClip.value(of: keys, at: clip.time(n, at: t, ik: lagIK, wrapped: false), seam: clip.seam), m = clip.channelMask[c]
            p[c] = additive ? base[c] + (reference.map { v - $0[c] } ?? v) * m : RigMath.lerp(base[c], v, m)
        }
        return p
    }

    /// The hip target, before the forward kinematics; a capture of the hip when the pose is built up to it.
    private func placeHip(_ p: inout ChannelPose, _ samples: [TargetSample], at t: Double, upto: FigureClip.Effector?) -> Result? {
        typealias C = ChannelPose
        for s in samples where s.effector == .hip && Self.isActive(s, upto) {
            if upto == .hip { return capture(s, p, nil) }
            guard let tg = resolve(s, at: t, p, nil, upto: upto) else { continue }
            let q = spaces.world(tg.origin, tg.x, tg.y)
            p[C.hipX] = RigMath.lerp(p[C.hipX], q.x - p[C.rootX], s.weight)
            p[C.hipY] = RigMath.lerp(p[C.hipY], q.y - spaces.groundY(p[C.rootX]) - p[C.rootY], s.weight)
        }
        return nil
    }

    /// The still stand's pinned feet (less where the clip owns the legs, as its foot locks say), then another body's contacts:
    /// the clip's legs and its hands near the ground where the reference's are (the player's `keepContacts`).
    private func pinStandFeet(_ j: inout LabJoints, _ p: ChannelPose, at t: Double) {
        let th = slopeDegrees
        let c2 = c2Weights
        let locks = pins.map { (side: $0.side, value: min(1, max(0, FigureClip.value(of: $0.keys, at: t, seam: clip.seam, weight: c2))), weight: 1.0) }
        for i in 0...1 {
            let c = contacts[i]
            var w = 1 - max(own[FigureClip.Bone.thigh(i).index], own[FigureClip.Bone.shin(i).index])
            for lock in locks where lock.side == i { w = RigMath.lerp(w, lock.value, lock.weight) }
            guard w > 0 else { continue }
            let foot = kin.foot(FootContact(x: c.x, y: c.y, roll: c.roll), support: th, ground: tangent)
            kin.leg(&j, i, to: foot, weight: w, soft: PlayerTuning.legSoft)
        }
        retarget?.keepContacts(p, &j, own: own, kin: kin, slope: th, tangent: tangent, legSoft: PlayerTuning.legSoft,
                               armSoft: PlayerTuning.armSoft)
    }

    /// The foot targets; a capture of a foot when the pose is built up to it.
    private func placeFeet(_ j: inout LabJoints, _ p: ChannelPose, _ samples: [TargetSample], at t: Double, upto: FigureClip.Effector?)
        -> Result? {
        for s in samples where s.effector.isFoot && Self.isActive(s, upto) {
            if upto == s.effector { return capture(s, p, j) }
            guard let tg = resolve(s, at: t, p, j, upto: upto) else { continue }
            let q = spaces.world(tg.origin, tg.x, tg.y)
            let foot = kin.foot(FootContact(x: q.x, y: q.y, roll: tg.roll), support: spaces.supportAngle(s.space), ground: tangent)
            kin.leg(&j, s.effector.side, to: foot, weight: s.weight, soft: PlayerTuning.legSoft)
        }
        return nil
    }

    /// Hands, and the look-at: hands in the head's or the neck's space follow the head after the look turns it. A capture of
    /// the effector the pose is built up to.
    private func placeHandsAndLook(
        _ j: inout LabJoints, _ p: inout ChannelPose, _ look: inout LookResult?, _ samples: [TargetSample], at t: Double,
        upto: FigureClip.Effector?
    ) -> Result? {
        let hasLook = samples.contains { $0.effector == .look && Self.isActive($0, upto) }
        if let early = placeHands(&j, p, samples, at: t, upto: upto, onHead: false, hasLook: hasLook) { return early }
        guard hasLook else { return nil }
        for s in samples where s.effector == .look && Self.isActive(s, upto) {
            if upto == s.effector { return capture(s, p, j) }
            guard let tg = resolve(s, at: t, p, j, upto: upto) else { continue }
            let point = spaces.world(tg.origin, tg.x, tg.y)
            let r = kin.look(&p, neck: j.neck, at: point, weight: s.weight)
            look = LookResult(target: point, weight: r.weight, error: r.error, eyes: s.eyes == false || r.weight < 0.5 || !r.eyesUp ? nil : "up")
        }
        kin.headFromChannels(&j, p)
        return placeHands(&j, p, samples, at: t, upto: upto, onHead: true, hasLook: true)
    }

    /// The hand targets: before the look-at those not in the head's or the neck's space (all of them without a look-at),
    /// after it (`onHead`) those that are.
    private func placeHands(
        _ j: inout LabJoints, _ p: ChannelPose, _ samples: [TargetSample], at t: Double, upto: FigureClip.Effector?, onHead: Bool,
        hasLook: Bool
    ) -> Result? {
        for s in samples where s.effector.isHand && Self.isActive(s, upto) && (onHead ? s.onHead : !hasLook || !s.onHead) {
            if upto == s.effector { return capture(s, p, j) }
            if let tg = resolve(s, at: t, p, j, upto: upto) { reachHand(&j, s, tg) }
        }
        return nil
    }

    /// The finished frame: a body holding a prop with the near arm on it, the stand's pose, or planted ahead of the still
    /// stand's root (a clip that moves the root takes it along); the scarf hung still; the swaps, the draw order and (version
    /// 5) the clip's deformations at its full weight.
    private func finish(_ j: inout LabJoints, _ p: ChannelPose, look: LookResult?, at t: Double, lagIK: [Double]?, samples: [TargetSample]) -> PlayerFrame {
        typealias C = ChannelPose
        let plan = skeleton.plantPlan(walking: false, hipX: RigMath.lerp(0, p[C.rootX], own[FigureClip.Bone.root.index]), phase: 0, distance: 0,
                                      tangent: tangent)
        var seat: RigSkeleton.SeatCane?
        if !probe && skeleton.hold?.plant != nil {
            let player = self.player
            seat = FigureActionPlayer.seatCane(samples, anchor: { _ in 0 }, tipOffset: {
                FigureActionPlayer.seatTipOffset(parameters: player.parameters, body: player.body)
            })
        }
        skeleton.plantSeated(&j, plan: plan, seat: seat, walk: 0, tangent: tangent)
        // (the scarf hanging at rest, with the player's own scarf settings, as the lab's evalStatic hangs it)
        var scarfState = ScarfModel.State()
        let tail = ScarfModel.hang(spineMid: j.spineMid, neck: j.neck, chest: RigSkeleton.Frame(origin: j.spineMid, tip: j.neck), dt: 0,
                                   live: false, state: &scarfState, clock: 0, settings: scarf, skeleton: skeleton)
        j.tail = tail.points
        j.tailAngles = tail.angles
        j.phase = 0
        var swaps = SwapList()
        for (slot, keys) in clip.swaps where !(skeleton.hold != nil && (seat?.release ?? 0) < 0.5 && slot == FigureSlot.handNear.rawValue) {
            if let v = FigureClip.value(of: keys, at: t) { swaps.set(slot, v) }
        }
        let order = clip.clip.order.isEmpty ? nil : FigureClip.value(of: clip.clip.order, at: t)
        var deform: [String: [DeformTerm]]?
        if !clip.deforms.isEmpty {
            deform = Dictionary(uniqueKeysWithValues: clip.deformations(at: t, ik: lagIK, wrapped: false, weight: 1).map { ($0.part, $0.terms) })
        }
        return PlayerFrame(joints: j, hairRotation: 0, tuftRotation: Sides(0, 0), channels: p, swaps: swaps, blink: nil,
                           look: look, drawOrder: order, walkShare: 0, springs: .defaults, deform: deform)
    }
}
