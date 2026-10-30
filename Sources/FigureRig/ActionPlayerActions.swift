import Foundation

/// A clip prepared for playing: its keyed channels of masked bones, its mask per channel and per bone, its targets in
/// solving order.
struct PlayableClip: Sendable {
    let clip: FigureClip
    /// (channel index, keys) for each keyed channel of a bone whose mask weight is above 0.
    let channels: [(index: Int, keys: [FigureClip.Key])]
    /// Each channel's bone's mask weight (0 when the bone is not masked).
    let channelMask: [Double]
    /// (bone index, mask weight) for every bone in the mask.
    let maskBones: [(bone: Int, weight: Double)]
    let targets: [(effector: FigureClip.Effector, target: FigureClip.Target)]
    let swaps: [(slot: String, keys: [FigureClip.StepKey])]
    let canInterruptTimes: [Double]

    init(_ clip: FigureClip) {
        self.clip = clip
        var channels: [(index: Int, keys: [FigureClip.Key])] = []
        var channelMask = [Double](repeating: 0, count: ChannelPose.count)
        for bone in FigureClip.Bone.allCases {
            let m = clip.mask[bone] ?? 0
            for channel in bone.channels {
                let index = ChannelPose.index(bone, channel)!
                channelMask[index] = m
                if m > 0, let keys = clip.bones[bone]?[channel] { channels.append((index, keys)) }
            }
        }
        self.channels = channels
        self.channelMask = channelMask
        maskBones = FigureClip.Bone.allCases.compactMap { b in clip.mask[b].map { (b.index, $0) } }
        targets = FigureClip.Effector.allCases.compactMap { e in clip.ik[e].map { (e, $0) } }
        swaps = clip.swaps.keys.sorted().map { ($0, clip.swaps[$0]!) }
        canInterruptTimes = clip.events.filter { $0.name == "canInterrupt" }.map(\.t)
    }

    /// The clip's root x at time 0 (its anchor is the pose's root minus this), or 0 without root x keys.
    var rootStart: Double { clip.bones[.root]?[.x].map { FigureClip.value(of: $0, at: 0) } ?? 0 }
}

/// A clip on a track (the lab's instance).
struct Instance: Sendable {
    struct Fade: Sendable {
        var t: Double
        let duration: Double

        var share: Double { duration > 0 ? t / duration : 1 }
    }

    /// An unkeyed target channel's captured value, in the target's space.
    struct Capture: Sendable {
        var x: Double
        var y: Double
        var roll: Double
    }

    let clip: PlayableClip
    var t = 0.0
    var fadeIn: Fade?
    var fadeOut: Fade?
    /// `root.x` keys are relative to this; ground-space targets start from it.
    let anchorX: Double
    var held: Bool
    var exiting = false
    var captures = [Capture?](repeating: nil, count: FigureClip.Effector.allCases.count)

    /// smoother(fade-in progress) × (1 − smoother(fade-out progress)).
    var weight: Double {
        (fadeIn.map { RigMath.smoother($0.share) } ?? 1) * (fadeOut.map { 1 - RigMath.smoother($0.share) } ?? 1)
    }

    /// A clip with `canInterrupt` events can be interrupted from the first one on; one without, always.
    var interruptible: Bool {
        exiting || clip.canInterruptTimes.isEmpty || clip.canInterruptTimes.contains { t >= $0 }
    }
}

/// A queued `play`.
struct Request: Sendable {
    let name: String
    let fade: Double?
}

/// A target sampled at the instance's time.
struct TargetSample: Sendable {
    let effector: FigureClip.Effector
    let space: FigureClip.Space
    /// The clip's weight channel, clamped to 0…1.
    let clipWeight: Double
    let x: Double?
    let y: Double?
    let roll: Double?
    /// The instance's track and position, and the effective weight (the clip's weight × the instance's).
    let track: Int
    let instance: Int
    let weight: Double
}

/// Where a target space's origin is: a point along the level (ground and root: y above the ground there), the seat's top
/// corner, or a frame on the head or the chest.
enum SpaceOrigin {
    case level(x: Double)
    case seatTop(x: Double, y: Double)
    case frame(ClipKinematics.Axes)
}

extension FigureClip.Bone {
    /// The bone's place in `allCases` (the lab's `RIG_BONES`).
    var index: Int { Self.indices[self]! }
    private static let indices: [Self: Int] = Dictionary(uniqueKeysWithValues: allCases.enumerated().map { ($1, $0) })

    static func thigh(_ side: Int) -> Self { side == 0 ? .thigh0 : .thigh1 }
    static func shin(_ side: Int) -> Self { side == 0 ? .shin0 : .shin1 }
    static func upperArm(_ side: Int) -> Self { side == 0 ? .uarm0 : .uarm1 }
    static func hand(_ side: Int) -> Self { side == 0 ? .hand0 : .hand1 }
}

extension FigureClip.Effector {
    var index: Int { Self.allCases.firstIndex(of: self)! }
    var isFoot: Bool { self == .foot0 || self == .foot1 }
    var isHand: Bool { self == .hand0 || self == .hand1 }
    var side: Int { self == .foot1 || self == .hand1 ? 1 : 0 }
}

extension FigureActionPlayer {
    // MARK: - Actions (the lab player's tracks, queue and instances)

    /// Starts the queued clips whose entry and track allow it; starts a requested walk once nothing plays or waits.
    mutating func processQueue(_ events: inout [Event]) {
        var k = 0
        while k < queue.count {
            let request = queue[k]
            guard let clip = playable[request.name] else {
                queue.remove(at: k)
                continue
            }
            if clip.clip.entry == .stand && loco.mode != .stand {
                if loco.mode == .walk { loco.stopRequested = true }
                k += 1
                continue
            }
            let tr = clip.clip.track == .body ? 0 : 1
            if let top = tracks[tr].last, !top.interruptible {
                k += 1
                continue
            }
            queue.remove(at: k)
            startInstance(clip, fade: request.fade, &events)
        }
        if loco.walkRequested && loco.mode == .stand && !isBusy { beginWalk() }
    }

    mutating func startInstance(_ clip: PlayableClip, fade: Double?, _ events: inout [Event]) {
        let p = lastPose ?? locomotionPose().channels
        let anchorX = p[ChannelPose.rootX] - clip.rootStart
        let instance = Instance(clip: clip, fadeIn: Instance.Fade(t: 0, duration: fade ?? clip.clip.fadeIn), anchorX: anchorX,
                                held: clip.clip.loop != nil)
        if seatPlace == nil && clip.clip.usesSeat, let s = clip.clip.stageSeat {
            seatPlace = FigureClip.Seat(x: anchorX + s.x, height: s.height, depth: s.depth)
        }
        tracks[clip.clip.track == .body ? 0 : 1].append(instance)
        events.append(Event(time: stepTime, name: "clipStart", source: clip.clip.name))
    }

    /// The top instance of track `tr` leaves: into its `next` (queued first), or fading out; a clip that moved the root hands
    /// its final root to the stand.
    mutating func beginExit(track tr: Int, _ events: inout [Event]) {
        let last = tracks[tr].count - 1
        tracks[tr][last].exiting = true
        let instance = tracks[tr][last], clip = instance.clip.clip
        if let name = clip.next, let next = playable[name] {
            queue.insert(Request(name: name, fade: next.clip.fadeIn), at: 0)
            return
        }
        tracks[tr][last].fadeOut = Instance.Fade(t: 0, duration: clip.fadeOut)
        if (clip.mask[.root] ?? 0) > 0, let keys = clip.bones[.root]?[.x], loco.mode == .stand {
            WalkSolver.move(&loco.stand, toHipX: instance.anchorX + FigureClip.value(of: keys, at: clip.duration))
        }
        events.append(Event(time: stepTime, name: "clipEnd", source: clip.name))
    }

    /// Advances every instance: events, loops, fades; drops covered and faded-out instances; starts the top one's exit.
    mutating func stepActions(_ events: inout [Event]) {
        let dt = Self.dt
        for tr in 0..<2 {
            for k in tracks[tr].indices {
                var instance = tracks[tr][k]
                let clip = instance.clip.clip, t0 = instance.t
                var t1 = t0 + dt
                func cross(_ a: Double, _ b: Double) {
                    for e in clip.events where e.t > a && e.t <= b {
                        events.append(Event(time: stepTime, name: e.name, source: clip.name, data: e.data))
                    }
                }
                if instance.held, let loop = clip.loop, t1 >= loop.end {
                    cross(t0, loop.end)
                    t1 = loop.start + (t1 - loop.end)
                    events.append(Event(time: stepTime, name: "loopStart", source: clip.name))
                    cross(loop.start - 1e-12, t1)
                } else {
                    cross(t0, t1)
                }
                instance.t = min(t1, clip.duration)
                if var fade = instance.fadeIn {
                    fade.t += dt
                    instance.fadeIn = fade.t >= fade.duration ? nil : fade
                }
                if instance.fadeOut != nil { instance.fadeOut!.t += dt }
                tracks[tr][k] = instance
            }
            // Fully faded in: the instances under it on this track are covered and leave; fully faded out: it leaves.
            var list = tracks[tr]
            for k in stride(from: list.count - 1, to: 0, by: -1) where list[k].fadeIn == nil && list[k].fadeOut == nil {
                list.removeFirst(k)
                break
            }
            list.removeAll { $0.fadeOut.map { $0.t >= $0.duration } ?? false }
            tracks[tr] = list
            if let top = list.last, !top.exiting, !top.held {
                let lead = top.clip.clip.next.flatMap { playable[$0] }?.clip.fadeIn ?? top.clip.clip.fadeOut
                if top.t >= top.clip.clip.duration - lead - 1e-9 { beginExit(track: tr, &events) }
            }
        }
    }

    // MARK: - IK target spaces

    func origin(_ space: FigureClip.Space, anchorX: Double, _ p: ChannelPose, _ j: LabJoints?) -> SpaceOrigin? {
        switch space {
        case .ground: return .level(x: anchorX)
        case .root: return .level(x: p[ChannelPose.rootX])
        case .seat: return seatPlace.map { .seatTop(x: $0.x, y: groundY($0.x) + $0.height) }
        case .head: return j.map { .frame(ClipKinematics.Axes($0.headBase, angle: $0.headAngle)) }
        case .chest: return j.map { .frame(ClipKinematics.Axes($0.spineMid, angle: ClipKinematics.angleUp($0.spineMid, $0.neck))) }
        }
    }

    /// A point given in a space, in the world. Ground and root: x along the level from the origin, y above the ground there.
    func world(_ origin: SpaceOrigin, _ x: Double, _ y: Double) -> Vec2 {
        switch origin {
        case .frame(let axes): return axes.point(x: x, y: y)
        case .level(let ox):
            let wx = ox + x
            return Vec2(x: wx, y: groundY(wx) + y)
        case .seatTop(let ox, let oy): return Vec2(x: ox + x, y: oy + y)
        }
    }

    func local(_ origin: SpaceOrigin, _ p: Vec2) -> (x: Double, y: Double) {
        switch origin {
        case .frame(let axes): return axes.local(p)
        case .level(let ox): return (p.x - ox, p.y - groundY(p.x))
        case .seatTop(let ox, let oy): return (p.x - ox, p.y - oy)
        }
    }

    func supportAngle(_ space: FigureClip.Space) -> Double { space == .seat ? 0 : parameters.slopeDegrees }

    /// The effector's current position in its space (captured when an activation starts).
    func capture(_ e: FigureClip.Effector, _ space: FigureClip.Space, _ origin: SpaceOrigin, _ p: ChannelPose, _ j: LabJoints?) -> Instance.Capture {
        if e == .hip {
            let rootX = p[ChannelPose.rootX]
            let q = local(origin, Vec2(x: rootX + p[ChannelPose.hipX], y: groundY(rootX) + p[ChannelPose.rootY] + p[ChannelPose.hipY]))
            return Instance.Capture(x: q.x, y: q.y, roll: 0)
        }
        if e.isFoot {
            let c = ClipKinematics.contact(j!.legs[e.side], support: supportAngle(space))
            let q = local(origin, Vec2(x: c.x, y: c.y))
            return Instance.Capture(x: q.x, y: q.y, roll: c.roll)
        }
        let q = local(origin, j!.arms[e.side].wrist)
        return Instance.Capture(x: q.x, y: q.y, roll: 0)
    }

    /// A target's origin and channels: keyed channels as sampled, unkeyed ones from the capture (taken now if there is none).
    mutating func resolve(_ s: TargetSample, _ p: ChannelPose, _ j: LabJoints?) -> (origin: SpaceOrigin, x: Double, y: Double, roll: Double)? {
        let instance = tracks[s.track][s.instance]
        guard let origin = origin(s.space, anchorX: instance.anchorX, p, j) else { return nil }
        let needed = s.x == nil || s.y == nil || (s.effector.isFoot && s.roll == nil)
        var held = instance.captures[s.effector.index]
        if needed && held == nil {
            held = capture(s.effector, s.space, origin, p, j)
            tracks[s.track][s.instance].captures[s.effector.index] = held
        }
        return (origin, s.x ?? held!.x, s.y ?? held!.y, s.effector.isFoot ? (s.roll ?? held!.roll) : 0)
    }

    // MARK: - One step's pose

    /// The lab's `compose`: the locomotion, the tracks layered over it, follow-through on what the clips own, breathing, the
    /// hip targets, forward kinematics, the feet (the transition's or the stand's, then the clips'), the hands, the blink.
    mutating func compose() -> PlayerFrame {
        typealias C = ChannelPose
        let base = locomotionPose()
        var p = base.channels
        var own = [Double](repeating: 0, count: FigureClip.Bone.allCases.count)
        var targets: [TargetSample] = []
        var attachments: [String: String] = [:]
        var arrangement: String?
        for tr in 0..<2 {
            let below = p
            for k in tracks[tr].indices {
                let instance = tracks[tr][k], clip = instance.clip, w = instance.weight
                if clip.clip.mode == .additive {
                    for (c, keys) in clip.channels {
                        var v = FigureClip.value(of: keys, at: instance.t)
                        if c == C.rootX { v += instance.anchorX }
                        p[c] += v * w * clip.channelMask[c]
                    }
                } else {
                    var full = below
                    for (c, keys) in clip.channels {
                        var v = FigureClip.value(of: keys, at: instance.t)
                        if c == C.rootX { v += instance.anchorX }
                        full[c] = RigMath.lerp(below[c], v, clip.channelMask[c])
                    }
                    for c in 0..<C.count { p[c] = RigMath.lerp(p[c], full[c], w) }
                    for (b, m) in clip.maskBones { own[b] = 1 - (1 - own[b]) * (1 - w * m) }
                }
                for (e, target) in clip.targets {
                    let t = instance.t
                    let clipWeight = min(1, max(0, FigureClip.value(of: target.weight, at: t)))
                    targets.append(TargetSample(
                        effector: e, space: target.space, clipWeight: clipWeight,
                        x: target.x.map { FigureClip.value(of: $0, at: t) }, y: target.y.map { FigureClip.value(of: $0, at: t) },
                        roll: target.roll.map { FigureClip.value(of: $0, at: t) }, track: tr, instance: k, weight: clipWeight * w
                    ))
                    // Activation edges: an unkeyed channel is captured afresh each time the weight rises from zero.
                    if clipWeight <= 0 { tracks[tr][k].captures[e.index] = nil }
                }
                if w >= 0.5 {
                    for (slot, keys) in clip.swaps {
                        if let v = FigureClip.value(of: keys, at: instance.t) { attachments[slot] = v }
                    }
                    if !clip.clip.order.isEmpty, let v = FigureClip.value(of: clip.clip.order, at: instance.t) { arrangement = v }
                }
            }
        }
        let secondary = parameters.secondary
        // Follow-through of what the clips move (the walk and the stand bring their own): forearm and hand trail, the head
        // lags the chest.
        if secondary {
            for i in 0...1 {
                let a = own[FigureClip.Bone.upperArm(i).index], h = own[FigureClip.Bone.hand(i).index]
                p[C.forearm(i)] += a * auto.farm[i].x
                p[C.hand(i)] += (h != 0 ? h : a) * auto.hand[i].x
            }
            p[C.head] += own[FigureClip.Bone.head.index] * auto.head.x
        }
        // Breathing: the chest lifts and opens, the shoulders rise, the head keeps its gaze; less while walking.
        if options.breathing {
            let b = (Automatic.breathCurve(auto.breathPhase) - 0.5) * (1 - (1 - Tuning.breathWalking) * base.walkShare)
            p[C.chest] += Tuning.breathChest * b
            p[C.shoulderY(0)] += Tuning.breathShoulder * b
            p[C.shoulderY(1)] += Tuning.breathShoulder * b
            p[C.head] += Tuning.breathHead * b
        }
        // Hip targets move the hip before the forward kinematics.
        for s in targets where s.effector == .hip && s.weight > 0 {
            guard let tg = resolve(s, p, nil) else { continue }
            let q = world(tg.origin, tg.x, tg.y)
            p[C.hipX] = RigMath.lerp(p[C.hipX], q.x - p[C.rootX], s.weight)
            p[C.hipY] = RigMath.lerp(p[C.hipY], q.y - groundY(p[C.rootX]) - p[C.rootY], s.weight)
        }
        var j = ClipKinematics.forward(p, tangent: tangent)
        for i in 0...1 {
            j.arms[i].bow = RigMath.lerp(base.bow[i], secondary ? auto.bow[i].x : 0, own[FigureClip.Bone.upperArm(i).index])
        }
        // Feet: the transition's pins and steps (standing: the stand's planted feet, unless a clip takes the legs), then the
        // clips' targets; then the hands.
        let th = parameters.slopeDegrees
        let feet = loco.mode == .stand ? loco.standJoints.map { standPins($0, own: own) } ?? [] : base.feet
        for f in feet {
            let foot = ClipKinematics.foot(FootContact(x: f.x, y: groundY(f.x) + f.lift, roll: f.roll), support: th)
            ClipKinematics.leg(&j, f.i, to: foot, weight: f.w, soft: Tuning.legSoft)
        }
        for s in targets where s.effector.isFoot && s.weight > 0 {
            guard let tg = resolve(s, p, j) else { continue }
            let q = world(tg.origin, tg.x, tg.y)
            let foot = ClipKinematics.foot(FootContact(x: q.x, y: q.y, roll: tg.roll), support: supportAngle(s.space))
            ClipKinematics.leg(&j, s.effector.side, to: foot, weight: s.weight, soft: Tuning.legSoft)
        }
        for s in targets where s.effector.isHand && s.weight > 0 {
            guard let tg = resolve(s, p, j) else { continue }
            ClipKinematics.arm(&j, s.effector.side, to: world(tg.origin, tg.x, tg.y), weight: s.weight, soft: Tuning.armSoft)
        }
        // The blink, unless a clip shows its own eyes.
        if let blink = auto.blinkState(clock: clock), attachments[FigurePart.features.rawValue] == nil {
            attachments[FigurePart.features.rawValue] = blink
            if attachments[FigurePart.eyeHighlight.rawValue] == nil {
                attachments[FigurePart.eyeHighlight.rawValue] = blink == Automatic.eyesHalf ? Automatic.eyesHalf : PartPose.hidden
            }
        }
        j.phase = loco.mode == .walk ? loco.walk.phase : 0
        return PlayerFrame(joints: j, hairRotation: 0, channels: p, attachments: attachments, arrangement: arrangement,
                     walkShare: base.walkShare)
    }
}
