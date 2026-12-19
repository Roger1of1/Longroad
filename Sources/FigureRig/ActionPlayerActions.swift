import Foundation

/// A clip prepared for playing: its keyed channels of masked bones, its mask per channel and per bone, its targets in
/// solving order, and (version 2) its foot locks and spring settings. Version 3: a clip that names its feet by stance gets
/// them by side when an instance starts (`targets(front:)`, `pins(front:)`).
///
/// A final class (12 November 2026): it never changes once made, and as a struct it was 440 bytes that unoptimized builds copied
/// at every call that reads it, many times in each frame of the still's evaluation (`StillEvaluation`), which overflowed a
/// 512 KB worker stack on the Mac. Shared by reference, every value is the same.
final class PlayableClip: Sendable {
    let clip: FigureClip
    /// (channel index, keys) for each keyed channel of a bone whose mask weight is above 0.
    let channels: [(index: Int, keys: [FigureClip.Key])]
    /// Each channel's bone's mask weight (0 when the bone is not masked).
    let channelMask: [Double]
    /// (bone index, mask weight) for every bone in the mask.
    let maskBones: [(bone: Int, weight: Double)]
    /// The targets in the clip's solving order (`FigureClip.ikOrder`: hip, feet, the hands as listed, look).
    let targets: [(effector: FigureClip.Effector, target: FigureClip.Target)]
    let swaps: [(slot: String, keys: [FigureClip.StepKey])]
    let canInterruptTimes: [Double]
    /// Version 2: the foot locks by side, and the springs (fields, then the mix track) by name.
    let pins: [(side: Int, keys: [FigureClip.Key])]
    /// Version 3: whether the clip names a foot by stance.
    let feetByStance: Bool
    let springs: [(name: FigureClip.SpringName, fields: [(FigureClip.SpringField, Double)], mix: [FigureClip.Key]?)]
    /// Version 4: the cyclic loop every numeric channel is sampled with (`FigureClip.cyclicSeam`), or nil.
    let seam: FigureClip.Loop?
    /// The points whose gap sizes the clip's fades (the lab's `gapPoints`).
    let gapPoints: [GapPoint]
    /// Version 4, `overlap`: each channel's lag (s, the lab's `OVERLAP_LAG` × overlap; 0 for none) and its bone's index.
    let channelLag: [Double]
    let channelBone: [Int]
    /// Version 5: each deformed part (by the clip's part or slot name, in name order), its lattice and shapes, and the lag of
    /// the bone it is drawn on (s, the lab's `OVERLAP_LAG` of `DEFORM_BONE` × overlap; 0 for none) and that bone's index.
    let deforms: [(part: String, lag: Double, bone: Int, lattice: DeformLattice, shapes: [FigureClip.Deform.Shape])]

    /// The lab's `OVERLAP_LAG` and `OVERLAP_IK` (FORMAT.md, "Overlap").
    static let overlapLag: [FigureClip.Bone: Double] = [.neck: 0.02, .head: 0.04, .farm0: 0.03, .hand0: 0.06, .farm1: 0.03, .hand1: 0.06]
    static let overlapIK: [FigureClip.Effector: [FigureClip.Bone]] = [
        .hand0: [.uarm0, .farm0, .hand0], .hand1: [.uarm1, .farm1, .hand1], .look: [.neck, .head],
    ]

    init(_ clip: FigureClip) {
        self.clip = clip
        seam = clip.cyclicSeam
        gapPoints = GapPoint.owned(by: clip)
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
        let overlap = clip.overlap ?? 0
        channelBone = channels.map { ChannelPose.bone[$0.index].index }
        channelLag = channels.map { overlap > 0 ? (Self.overlapLag[ChannelPose.bone[$0.index]] ?? 0) * overlap : 0 }
        maskBones = FigureClip.Bone.allCases.compactMap { b in clip.mask[b].map { (b.index, $0) } }
        deforms = (clip.deform ?? [:]).keys.sorted().map { part in
            let d = clip.deform![part]!, bone = FigureClip.deformBone[part]
            let lag = overlap > 0 ? (bone.flatMap { Self.overlapLag[$0] } ?? 0) * overlap : 0
            return (part, lag, bone?.index ?? 0, d.lattice, d.shapes)
        }
        targets = clip.ikOrder.compactMap { e in clip.ik[e].map { (e, $0) } }
        swaps = clip.swaps.keys.sorted().map { ($0, clip.swaps[$0]!) }
        canInterruptTimes = clip.events.filter { $0.name == "canInterrupt" }.map(\.t)
        pins = (0...1).compactMap { side in clip.pins?.keys(side).map { (side, $0) } }
        feetByStance = clip.feetByStance
        springs = FigureClip.SpringName.allCases.compactMap { name in
            guard let setting = clip.springs?[name] else { return nil }
            let fields = FigureClip.SpringField.allCases.compactMap { f in setting.fields[f].map { (f, $0) } }
            return (name, fields, setting.mix)
        }
    }

    /// Version 4, `overlap`: each bone's IK weight at `t` (the largest of the targets that take it over), or nil without overlap.
    func overlapWeights(_ targets: [(effector: FigureClip.Effector, target: FigureClip.Target)], at t: Double, c2Weights: Bool) -> [Double]? {
        guard (clip.overlap ?? 0) > 0 else { return nil }
        var w = [Double](repeating: 0, count: FigureClip.Bone.allCases.count)
        for (e, target) in targets {
            guard let bones = Self.overlapIK[e] else { continue }
            let v = min(1, max(0, FigureClip.value(of: target.weight, at: t, seam: seam, weight: c2Weights)))
            for b in bones { w[b.index] = max(w[b.index], v) }
        }
        return w
    }

    /// The time channel `k` is sampled at (the lab's `sampleClip`): `t`, or with overlap `t` less its lag, given way by its bone's
    /// IK weight; once the instance has wrapped its loop, a lagging time inside the loop wraps too.
    func time(_ k: Int, at t: Double, ik: [Double]?, wrapped: Bool) -> Double {
        guard let ik else { return t }
        let lag = channelLag[k] * (1 - ik[channelBone[k]])
        guard lag > 0 else { return t }
        var tb = t - lag
        if wrapped, let loop = clip.loop, t >= loop.start, tb < loop.start { tb += loop.end - loop.start }
        return tb
    }

    /// Version 5: the time deformed part `k`'s weights are sampled at: as `time(_:at:ik:wrapped:)`, with the lag of the bone the
    /// part is drawn on (the lab's `sampleClip`).
    func deformTime(_ k: Int, at t: Double, ik: [Double]?, wrapped: Bool) -> Double {
        guard let ik else { return t }
        let lag = deforms[k].lag * (1 - ik[deforms[k].bone])
        guard lag > 0 else { return t }
        var tp = t - lag
        if wrapped, let loop = clip.loop, t >= loop.start, tp < loop.start { tp += loop.end - loop.start }
        return tp
    }

    /// Version 5: the clip's deformations at `t`, each shape's weight clamped to 0…1 and multiplied by `weight` (the lab's
    /// `sampleClip`'s `deform`).
    func deformations(at t: Double, ik: [Double]?, wrapped: Bool, weight: Double) -> [(part: String, terms: [DeformTerm])] {
        deforms.indices.map { k in
            let d = deforms[k], tp = deformTime(k, at: t, ik: ik, wrapped: wrapped)
            return (d.part, d.shapes.map { shape in
                let v = min(1, max(0, FigureClip.value(of: shape.weight, at: tp, seam: seam)))
                return DeformTerm(lattice: d.lattice, offsets: shape.offsets, weight: v * weight)
            })
        }
    }

    /// The clip's root x at time 0 (its anchor is the pose's root minus this), or 0 without root x keys.
    var rootStart: Double { clip.bones[.root]?[.x].map { FigureClip.value(of: $0, at: 0) } ?? 0 }

    /// Whether the clip moves the figure (owns `root` and keys `root.x`): it hands its final root to the stand.
    var movesRoot: Bool { (clip.mask[.root] ?? 0) > 0 && clip.bones[.root]?[.x] != nil }

    /// The targets with the feet by side, the front foot on side `front` (version 3; the lab's `stanceClip`). The order stays
    /// the solving order: a foot's target reads and moves only its own leg.
    func targets(front: Int) -> [(effector: FigureClip.Effector, target: FigureClip.Target)] {
        feetByStance ? targets.map { ($0.effector.bySide(front: front), $0.target) } : targets
    }

    /// The foot locks with the feet by side, the front foot on side `front` (version 3).
    func pins(front: Int) -> [(side: Int, keys: [FigureClip.Key])] {
        guard feetByStance, let p = clip.pins else { return pins }
        return (0...1).compactMap { side in p.keys(side, front: front).map { (side, $0) } }
    }
}

/// A point a fade's pose gap is measured at (the lab's `GAP_POINTS`, as the transition audit measures a crossfade): the head,
/// the hands and elbows from the neck, the hip from the root on the ground.
enum GapPoint: CaseIterable, Sendable {
    case head, hand0, hand1, elbow0, elbow1, hip

    func point(_ j: LabJoints) -> Vec2 {
        switch self {
        case .head: j.head
        case .hand0: j.arms[0].hand
        case .hand1: j.arms[1].hand
        case .elbow0: j.arms[0].elbow
        case .elbow1: j.arms[1].elbow
        case .hip: j.hip
        }
    }

    /// The points a clip moves: the head with the spine or the neck (or a look), an arm's hand and elbow with that arm (or its
    /// hand target), the hip with the hip or the pelvis (or a hip target).
    static func owned(by clip: FigureClip) -> [GapPoint] {
        func has(_ bones: [FigureClip.Bone]) -> Bool {
            bones.contains { (clip.mask[$0] ?? 0) > 0 } && bones.contains { clip.bones[$0] != nil }
        }
        return allCases.filter { p in
            switch p {
            case .head: has([.chest, .neck, .head]) || clip.ik[.look] != nil
            case .hip: has([.hip, .pelvis]) || clip.ik[.hip] != nil
            case .hand0, .elbow0: has([.uarm0, .farm0, .hand0]) || clip.ik[.hand0] != nil
            case .hand1, .elbow1: has([.uarm1, .farm1, .hand1]) || clip.ik[.hand1] != nil
            }
        }
    }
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
    /// Version 3: the side of the front foot when the instance started (a clip that names its feet by stance), else nil;
    /// and the clip's targets and foot locks with the feet by side.
    let front: Int?
    let targets: [(effector: FigureClip.Effector, target: FigureClip.Target)]
    let pins: [(side: Int, keys: [FigureClip.Key])]
    var t = 0.0
    var fadeIn: Fade?
    var fadeOut: Fade?
    /// `root.x` keys are relative to this; ground-space targets start from it.
    let anchorX: Double
    var held: Bool
    /// Version 4, `overlap`: whether the instance has wrapped its loop.
    var wrapped = false
    var exiting = false
    var captures = [Capture?](repeating: nil, count: FigureClip.Effector.allCases.count)
    /// Each target's weight at its highest so far (`FigureActionPlayer.coverTargets` tells a target letting go from one taking hold).
    var peaks = [Double](repeating: 0, count: FigureClip.Effector.allCases.count)
    /// The clip that follows: its `next`, or (version 2) the one drawn from its weighted list when it started.
    let next: String?
    /// Version 2, an additive clip with `layer.reference`: each channel's reference value (the others are unused).
    let reference: [Double]?
    /// The fade it leaves with, decided when it starts (the lab's `inst.out`): into its next clip (that clip's fade in) or to the
    /// stand (its fade out), sized by the gap.
    let out: Double

    /// smoother(fade-in progress) × (1 − smoother(fade-out progress)).
    var weight: Double {
        (fadeIn.map { RigMath.smoother($0.share) } ?? 1) * (fadeOut.map { 1 - RigMath.smoother($0.share) } ?? 1)
    }

    /// A clip with `canInterrupt` events can be interrupted from the first one on; one without, always.
    var interruptible: Bool {
        exiting || clip.canInterruptTimes.isEmpty || clip.canInterruptTimes.contains { t >= $0 }
    }
}

/// A queued `play`, or a chained clip (`chain`: the track whose clip's exit queued it).
struct Request: Sendable {
    let name: String
    let fade: Double?
    var cut: [FigureClip.Track] = []
    var chain: Int?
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
    let rot: Double?
    let reach: FigureClip.Reach?
    let fold: FigureClip.Fold?
    let eyes: Bool?
    /// Version 3: the keyed channels are offsets from the capture.
    let relative: Bool
    /// The instance's track and position, and the effective weight (the clip's weight × the instance's; a covered clip's
    /// target may give way, `FigureActionPlayer.coverTargets`).
    let track: Int
    let instance: Int
    var weight: Double

    /// Whether the target follows the head (a hand in the head's or the neck's space): solved after a look-at turns it.
    var onHead: Bool { space == .head || space == .neck }
}

/// Where a target space's origin is: a point along the level (ground and root: y above the ground there), the seat's top
/// corner, or a frame on a bone with the bone's turn from the drawn pose (degrees, counterclockwise +).
enum SpaceOrigin {
    case level(x: Double)
    case seatTop(x: Double, y: Double)
    case frame(ClipKinematics.Axes, turn: Double)

    var turn: Double { if case .frame(_, let turn) = self { turn } else { 0 } }
}

/// What the IK target spaces of a player stand on (the lab's spaces): the seat, the ground's slope and the body's kinematics.
/// The player's `origin`, `world`, `local`, `supportAngle` and `capture` are these; a still's evaluation (`StillEvaluation`)
/// keeps one instead of calling through the whole player, which an unoptimized build copies at every call (12 November 2026).
struct TargetSpaces: Sendable {
    /// The seat (`FigureActionPlayer.seatPlace`), lab units.
    let seat: FigureClip.Seat?
    /// The ground's slope (the tangent of its angle) and its angle, degrees.
    let tangent: Double
    let slopeDegrees: Double
    let kin: ClipKinematics

    var skeleton: RigSkeleton { kin.K }

    func groundY(_ x: Double) -> Double { x * tangent }

    func origin(_ space: FigureClip.Space, anchorX: Double, _ p: ChannelPose, _ j: LabJoints?) -> SpaceOrigin? {
        switch space {
        case .ground: return .level(x: anchorX)
        case .root: return .level(x: p[ChannelPose.rootX])
        case .seat: return seat.map { .seatTop(x: $0.x, y: groundY($0.x) + $0.height) }
        case .head:
            guard let j else { return nil }
            let head = ClipKinematics.Axes(j.headBase, angle: j.headAngle)
            // On a body whose face is drawn otherwise than the reference's, the head's space is its face's (`RigSkeleton.faceMap`):
            // the head's frame turned and moved so the reference's mouth and brow land on the body's.
            guard let face = skeleton.faceMap else { return .frame(head, turn: -(j.headAngle - skeleton.restHeadAngle)) }
            let angle: Double = j.headAngle + face.turn
            return .frame(ClipKinematics.Axes(head.point(x: face.origin.x, y: face.origin.y), angle: angle),
                          turn: -(angle - skeleton.restHeadAngle))
        case .chest:
            return j.map { j in
                let a = ClipKinematics.angleUp(j.spineMid, j.neck)
                return .frame(ClipKinematics.Axes(j.spineMid, angle: a), turn: -(a - skeleton.restChestAngle))
            }
        default:
            // Version 2 bone spaces: origin at the bone's start, y along it, x to its front.
            guard let j, let axes = ClipKinematics.boneFrame(space, j) else { return nil }
            return .frame(axes, turn: kin.boneTurn(space, j))
        }
    }

    /// A point given in a space, in the world. Ground and root: x along the level from the origin, y above the ground there.
    func world(_ origin: SpaceOrigin, _ x: Double, _ y: Double) -> Vec2 {
        switch origin {
        case .frame(let axes, _): return axes.point(x: x, y: y)
        case .level(let ox):
            let wx = ox + x
            return Vec2(x: wx, y: groundY(wx) + y)
        case .seatTop(let ox, let oy): return Vec2(x: ox + x, y: oy + y)
        }
    }

    func local(_ origin: SpaceOrigin, _ p: Vec2) -> (x: Double, y: Double) {
        switch origin {
        case .frame(let axes, _): return axes.local(p)
        case .level(let ox): return (p.x - ox, p.y - groundY(p.x))
        case .seatTop(let ox, let oy): return (p.x - ox, p.y - oy)
        }
    }

    func supportAngle(_ space: FigureClip.Space) -> Double { space == .seat ? 0 : slopeDegrees }

    /// The effector's current position in its space (captured when an activation starts): the hip, a foot's contact, a
    /// hand's wrist (or, with `reach: hand`, its end), or (version 2) the point one unit along the gaze.
    func capture(_ s: TargetSample, _ origin: SpaceOrigin, _ p: ChannelPose, _ j: LabJoints?) -> Instance.Capture {
        let e = s.effector
        if e == .hip {
            let rootX = p[ChannelPose.rootX]
            let q = local(origin, Vec2(x: rootX + p[ChannelPose.hipX], y: groundY(rootX) + p[ChannelPose.rootY] + p[ChannelPose.hipY]))
            return Instance.Capture(x: q.x, y: q.y, roll: 0)
        }
        if e.isFoot {
            let c = kin.contact(j!.legs[e.side], support: supportAngle(s.space), ground: tangent)
            let q = local(origin, Vec2(x: c.x, y: c.y))
            return Instance.Capture(x: q.x, y: q.y, roll: c.roll)
        }
        if e == .look {
            let eye = kin.eye(headBase: j!.headBase, headAngle: j!.headAngle)
            let g = kin.gaze(j!.headAngle) * Double.pi / 180
            let q = local(origin, Vec2(x: eye.x + cos(g), y: eye.y + sin(g)))
            return Instance.Capture(x: q.x, y: q.y, roll: 0)
        }
        let arm = j!.arms[e.side]
        let q = local(origin, s.reach == .hand ? arm.hand : arm.wrist)
        return Instance.Capture(x: q.x, y: q.y, roll: 0)
    }
}

/// The swaps of a step, in the order they were first set (a later instance replaces a value in place, as a JS object does).
struct SwapList: Sendable, Equatable {
    private(set) var keys: [String] = []
    private(set) var values: [String: String] = [:]

    mutating func set(_ key: String, _ value: String) {
        if values.updateValue(value, forKey: key) == nil { keys.append(key) }
    }

    mutating func remove(_ key: String) {
        if values.removeValue(forKey: key) != nil { keys.removeAll { $0 == key } }
    }

    var pairs: [(String, String)] { keys.map { ($0, values[$0]!) } }
}

/// The look-at of a step (the lab's `look`): the world target (lab space), the weight it took (lower for a target behind the
/// face), the elevation still missing at full weight (degrees, + higher), and the eyes it asks for ("up") or nil.
struct LookResult: Sendable, Equatable {
    var target: Vec2
    var weight: Double
    var error: Double
    var eyes: String?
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
            let fade = startInstance(clip, fade: request.fade, &events)
            // play(clip:cut:): the clip fades out the clips on the other tracks as it fades in.
            for other in request.cut where other != clip.clip.track {
                cutTrack(other == .body ? 0 : 1, fade: fade, &events)
            }
        }
        if loco.walkRequested && loco.mode == .stand && !isBusy { beginWalk() }
    }

    /// Version 3: the side of the foot further forward in the last pose (its flat-heel point; before any pose, or with the feet
    /// level, the stand's front foot), the lab's `frontNow`.
    func frontNow() -> Int {
        guard let j = lastJoints else { return loco.standFront }
        let th = parameters.slopeDegrees
        let x0 = kin.contact(j.legs[0], support: th, ground: tangent).x, x1 = kin.contact(j.legs[1], support: th, ground: tangent).x
        return abs(x0 - x1) < 1e-9 ? loco.standFront : x0 > x1 ? 0 : 1
    }

    /// Starts an instance of `clip`; returns its fade in.
    @discardableResult
    mutating func startInstance(_ clip: PlayableClip, fade: Double?, _ events: inout [Event]) -> Double {
        let p = lastPose ?? locomotionPose().channels
        let anchorX = p[ChannelPose.rootX] - clip.rootStart
        // Version 3: a clip that names its feet by stance plays with them by side, the front foot being the one in front now.
        let front = clip.feetByStance ? frontNow() : nil
        let next = pickNext(clip.clip)
        let fadeIn = fade ?? fadeIn(for: clip, front: front ?? 0)
        let reference = reference(clip)
        let out = fadeOut(for: clip, next: next.flatMap { playable[$0] }, front: front ?? 0)
        let instance = Instance(clip: clip, front: front, targets: clip.targets(front: front ?? 0), pins: clip.pins(front: front ?? 0),
                                fadeIn: Instance.Fade(t: 0, duration: fadeIn), anchorX: anchorX,
                                held: clip.clip.loop != nil, next: next, reference: reference, out: out)
        if seatPlace == nil && clip.clip.usesSeat, let s = clip.clip.stageSeat {
            seatPlace = FigureClip.Seat(x: anchorX + s.x, height: s.height, depth: s.depth)
        }
        tracks[clip.clip.track == .body ? 0 : 1].append(instance)
        events.append(Event(time: stepTime, name: "clipStart", source: clip.clip.name))
        return fadeIn
    }

    // MARK: - Fades sized by the pose gap (FORMAT.md, "Player", "Fades from the gap")

    /// The gap (lab units) between two poses over `points`: the arms and the head from the neck, the hip from the root on the
    /// ground (each pose from its own root and neck).
    func poseGap(_ points: [GapPoint], _ a: LabJoints, _ rootA: Double, _ b: LabJoints, _ rootB: Double) -> Double {
        var g = 0.0
        for point in points {
            let p = point.point(a), q = point.point(b), hip = point == .hip
            let ax = p.x - (hip ? rootA : a.neck.x), ay = p.y - (hip ? groundY(rootA) : a.neck.y)
            let bx = q.x - (hip ? rootB : b.neck.x), by = q.y - (hip ? groundY(rootB) : b.neck.y)
            g = max(g, hypot(ax - bx, ay - by))
        }
        return g
    }

    /// A fade over gap `g`: at least `own`, long enough that the crossfade's peak speed stays at `fadeSpeed`, at most
    /// `fadeLongest` (the lab's `gapFade`).
    func gapFade(_ own: Double, _ g: Double) -> Double {
        options.gapFades ? max(own, min(Tuning.fadeLongest, 1.875 * g / Tuning.fadeSpeed)) : own
    }

    /// The empty clip whose still is the still stand.
    static let stillStand = FigureClip(name: "still_stand", duration: 1)

    /// `clip`'s still at `t` with `front` in front, on the player's slope and with the clip's own seat (the lab's `stillOf`,
    /// its `evalStatic`), kept.
    mutating func still(_ clip: FigureClip, at t: Double, front: Int) -> (joints: LabJoints, rootX: Double) {
        let key = "\(clip.name)|\(t)|\(front)|\(parameters.slopeDegrees)"
        if let hit = stillCache[key] { return hit }
        let (frame, _) = Self.stillFrame(of: clip, at: t, parameters: parameters, seat: nil, front: front,
                                         stripTolerance: FigureRig.defaultStripTolerance, c2Weights: options.c2Weights, body: body,
                                         onBody: true)
        let value = (joints: frame.joints, rootX: frame.channels[ChannelPose.rootX])
        stillCache[key] = value
        return value
    }

    /// A clip's fade in (the lab's `fadeInFor`): from the figure as it is (an additive clip, or before any step: from the still
    /// stand) to the clip's first still.
    mutating func fadeIn(for clip: PlayableClip, front: Int) -> Double {
        let own = clip.clip.fadeIn
        guard options.gapFades, !clip.gapPoints.isEmpty else { return own }
        let first = still(clip.clip, at: 0, front: front)
        let from: (joints: LabJoints, rootX: Double)
        if clip.clip.mode == .additive || lastJoints == nil {
            from = still(Self.stillStand, at: 0, front: front)
        } else {
            from = (lastJoints!, lastPose![ChannelPose.rootX])
        }
        return gapFade(own, poseGap(clip.gapPoints, first.joints, first.rootX, from.joints, from.rootX))
    }

    /// A clip's way out, decided when it starts (the lab's `fadeOutFor`): into `next` (its fade in, over the gap from this clip's
    /// last still to that clip's first) or to the stand (its own fade out, over the gap from its last still to the still stand).
    mutating func fadeOut(for clip: PlayableClip, next: PlayableClip?, front: Int) -> Double {
        let own = next?.clip.fadeIn ?? clip.clip.fadeOut
        guard options.gapFades else { return own }
        var points = clip.gapPoints
        if let next { points += next.gapPoints.filter { !points.contains($0) } }
        guard !points.isEmpty else { return own }
        let end = still(clip.clip, at: clip.clip.duration, front: front)
        let to: (joints: LabJoints, rootX: Double)
        if let next, next.clip.mode != .additive {
            to = still(next.clip, at: 0, front: front)
        } else {
            to = still(Self.stillStand, at: 0, front: front)
        }
        return gapFade(own, poseGap(points, end.joints, end.rootX, to.joints, to.rootX))
    }

    /// What instance `k` of track `tr` fades out to when no other clip is under it (the lab's `belowNow`): the locomotion as it
    /// is now, without IK; nil when a clip is under it.
    func belowNow(track tr: Int, _ k: Int) -> (joints: LabJoints, rootX: Double)? {
        if k > 0 || (tr == 1 && !tracks[0].isEmpty) { return nil }
        let p = locomotionPose().channels
        return (kin.forward(p, tangent: tangent), p[ChannelPose.rootX])
    }

    /// A fade out as it begins (the lab's `exitFade`): at least `own`, long enough for the gap to what it fades to (the
    /// locomotion now; with a clip under it, the still stand), from the clip's last still, or (`cut`) from the figure as it is.
    mutating func exitFade(track tr: Int, _ k: Int, own: Double, cut: Bool) -> Double {
        let instance = tracks[tr][k], clip = instance.clip
        let below = belowNow(track: tr, k)
        guard options.gapFades, !clip.gapPoints.isEmpty, let joints = lastJoints, cut || below != nil else { return own }
        let to = below ?? still(Self.stillStand, at: 0, front: instance.front ?? 0)
        let from = cut ? (joints: joints, rootX: lastPose![ChannelPose.rootX]) : still(clip.clip, at: clip.clip.duration, front: instance.front ?? 0)
        return gapFade(own, poseGap(clip.gapPoints, from.joints, from.rootX, to.joints, to.rootX))
    }

    /// The clip that follows (the lab's `pickNext`): `next`, or one drawn from the weighted list (version 2): the first whose
    /// running sum of weights exceeds `r` × the total, `r` from the exits' own generator.
    mutating func pickNext(_ clip: FigureClip) -> String? {
        guard let choices = clip.nextChoices, let last = choices.last else { return clip.next }
        let total = choices.reduce(0) { $0 + $1.weight }
        var r = auto.exitRandom.next() * total
        for choice in choices {
            r -= choice.weight
            if r < 0 { return choice.name }
        }
        return last.name
    }

    /// An additive clip's reference values (version 2, `layer.reference`, the lab's `referenceOf`): the still stand's channels
    /// (computed once, on the slope of the time), or the clip's own at time 0.
    mutating func reference(_ clip: PlayableClip) -> [Double]? {
        guard clip.clip.mode == .additive, let kind = clip.clip.reference else { return nil }
        if kind == .stand && standReference == nil {
            var still = WalkState(slopeDegrees: parameters.slopeDegrees)
            var p = parameters
            p.secondary = false
            let j = WalkSolver.step(&still, parameters: p, dt: 0, posture: .standing(front: 0), breathing: false, skeleton: skeleton)
            standReference = kin.decompose(j, rootX: 0, tangent: tangent)
        }
        var reference = [Double](repeating: 0, count: ChannelPose.count)
        for (c, keys) in clip.channels { reference[c] = kind == .stand ? standReference![c] : FigureClip.value(of: keys, at: 0) }
        return reference
    }

    /// The hand-over to the stand as a clip fades out (the lab's `handOff`): an override clip that moved the figure (it owns
    /// `root` and keys `root.x`) leaves the stand at `rootX` (where it ends, or where it is when cut); version 3: a clip that
    /// moved a foot by stance or relative to its contact leaves the stand with the foot further forward as its front. An
    /// additive clip hands nothing over: what it adds fades out with it (before, it moved the stand, and the stand's pinned
    /// feet, by its last root offset in one step). The stand moves at its next step (`stepLocomotion`): this step's stand pose
    /// was solved where it was, and moving it now would leave its hip behind for a step.
    mutating func handOff(_ instance: Instance, rootX: () -> Double?) {
        let clip = instance.clip.clip
        guard loco.mode == .stand, clip.mode != .additive else { return }
        var h = loco.handOver ?? Loco.HandOver()
        if instance.clip.movesRoot, let x = rootX() { h.hipX = x }
        if lastJoints != nil && clip.movesFeetByStanceOrContact { h.front = frontNow() }
        if h.hipX != nil || h.front != nil { loco.handOver = h }
    }

    /// The top instance of track `tr` leaves: into its `next` (queued first), or fading out, handing over to the stand.
    mutating func beginExit(track tr: Int, _ events: inout [Event]) {
        let last = tracks[tr].count - 1
        tracks[tr][last].exiting = true
        let instance = tracks[tr][last], clip = instance.clip.clip
        if let name = instance.next, playable[name] != nil {
            queue.insert(Request(name: name, fade: instance.out, chain: tr), at: 0)
            return
        }
        tracks[tr][last].fadeOut = Instance.Fade(t: 0, duration: exitFade(track: tr, last, own: instance.out, cut: false))
        handOff(instance) { clip.bones[.root]?[.x].map { instance.anchorX + FigureClip.value(of: $0, at: clip.duration) } }
        events.append(Event(time: stepTime, name: "clipEnd", source: clip.name))
    }

    /// Fades out every clip on track `tr` now (the lab's `cutTrack`), held or not, past its `canInterrupt` or not, without
    /// starting its `next` (a chained clip not yet started is dropped); the top clip hands over to the stand where the figure is.
    mutating func cutTrack(_ tr: Int, fade: Double?, _ events: inout [Event]) {
        queue.removeAll { $0.chain == tr }
        for k in tracks[tr].indices where tracks[tr][k].fadeOut == nil {
            tracks[tr][k].held = false
            tracks[tr][k].exiting = true
            let instance = tracks[tr][k]
            tracks[tr][k].fadeOut = Instance.Fade(t: 0, duration: fade ?? exitFade(track: tr, k, own: instance.clip.clip.fadeOut, cut: true))
            if k == tracks[tr].count - 1 {
                let root = lastPose?[ChannelPose.rootX]
                handOff(instance) { root }
            }
            events.append(Event(time: stepTime, name: "clipEnd", source: instance.clip.clip.name, data: .object(["cut": .bool(true)])))
        }
    }

    /// Advances every instance: events, loops, fades; drops covered and faded-out instances; starts the top one's exit.
    mutating func stepActions(_ events: inout [Event]) {
        let dt = Self.dt
        // Clip time: tempo 1 plays as written; another body's style may play slower (character.json `style.tempo`).
        let clipStep = body.isReference ? dt : dt / body.tempo
        for tr in 0..<2 {
            for k in tracks[tr].indices {
                var instance = tracks[tr][k]
                let clip = instance.clip.clip, t0 = instance.t
                var t1 = t0 + clipStep
                func cross(_ a: Double, _ b: Double) {
                    for e in clip.events where e.t > a && e.t <= b {
                        events.append(Event(time: stepTime, name: e.name, source: clip.name, data: e.data))
                    }
                }
                // Held, time wraps at the loop's end. Version 4: a released cyclic loop that ends with the clip keeps wrapping
                // while it leaves (its seam keys carry speed, and at the clip's end the motion would stop at once), without a
                // `loopStart` event.
                if let loop = clip.loop, t1 >= loop.end,
                   instance.held || (loop.cyclic == true && loop.end >= clip.duration - 1e-9) {
                    cross(t0, loop.end)
                    t1 = loop.start + (t1 - loop.end)
                    if instance.held { events.append(Event(time: stepTime, name: "loopStart", source: clip.name)) }
                    instance.wrapped = true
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
            // Fully faded in: the instances under it on this track are covered and leave; fully faded out: it leaves. An additive
            // clip covers nothing: it adds to what is under it (before 10 November 2026 it covered it too, so `shift_weight` over
            // the held `idle_breathe` dropped the breath in one step as its fade in ended, a pop of about 57 PSD px).
            var list = tracks[tr]
            for k in stride(from: list.count - 1, to: 0, by: -1)
            where list[k].fadeIn == nil && list[k].fadeOut == nil && list[k].clip.clip.mode != .additive {
                list.removeFirst(k)
                break
            }
            list.removeAll { $0.fadeOut.map { $0.t >= $0.duration } ?? false }
            tracks[tr] = list
            if let top = list.last, !top.exiting, !top.held {
                if top.t >= top.clip.clip.duration - top.out - 1e-9 { beginExit(track: tr, &events) }
            }
        }
    }

    // MARK: - IK target spaces

    /// The player's target spaces now (`TargetSpaces`).
    var spaces: TargetSpaces {
        TargetSpaces(seat: seatPlace, tangent: tangent, slopeDegrees: parameters.slopeDegrees, kin: kin)
    }

    func origin(_ space: FigureClip.Space, anchorX: Double, _ p: ChannelPose, _ j: LabJoints?) -> SpaceOrigin? {
        spaces.origin(space, anchorX: anchorX, p, j)
    }

    /// A point given in a space, in the world (`TargetSpaces.world`).
    func world(_ origin: SpaceOrigin, _ x: Double, _ y: Double) -> Vec2 { spaces.world(origin, x, y) }

    func local(_ origin: SpaceOrigin, _ p: Vec2) -> (x: Double, y: Double) { spaces.local(origin, p) }

    func supportAngle(_ space: FigureClip.Space) -> Double { spaces.supportAngle(space) }

    /// The effector's current position in its space (`TargetSpaces.capture`).
    func capture(_ s: TargetSample, _ origin: SpaceOrigin, _ p: ChannelPose, _ j: LabJoints?) -> Instance.Capture {
        spaces.capture(s, origin, p, j)
    }

    /// A target's origin and channels: keyed channels as sampled, unkeyed ones from the capture (taken now if there is none);
    /// version 3, a relative target: the capture plus the keyed channels as offsets.
    mutating func resolve(_ s: TargetSample, _ p: ChannelPose, _ j: LabJoints?) -> (origin: SpaceOrigin, x: Double, y: Double, roll: Double)? {
        let instance = tracks[s.track][s.instance]
        guard let origin = origin(s.space, anchorX: instance.anchorX, p, j) else { return nil }
        let needed = s.relative || s.x == nil || s.y == nil || (s.effector.isFoot && s.roll == nil)
        var held = instance.captures[s.effector.index]
        if needed && held == nil {
            held = capture(s, origin, p, j)
            tracks[s.track][s.instance].captures[s.effector.index] = held
        }
        if s.relative {
            return (origin, held!.x + (s.x ?? 0), held!.y + (s.y ?? 0), held!.roll + (s.roll ?? 0))
        }
        return (origin, s.x ?? held!.x, s.y ?? held!.y, s.effector.isFoot ? (s.roll ?? held!.roll) : 0)
    }

    /// A hand towards its target (the lab's `reachHand`): version 1's wrist IK, or (version 2) with the hand's angle set (its
    /// `rot` plus the space's turn) or its end landing on the target; `fold` fixes the elbow's side. A hand resting on a leg or
    /// below the shoulder keeps the elbow's limits (`ClipKinematics.resting(onLeg:)`, `opened`).
    mutating func reachHand(_ j: inout LabJoints, _ s: TargetSample, _ p: ChannelPose) {
        guard let tg = resolve(s, p, j) else { return }
        let side = s.effector.side
        let onLeg = kin.resting(onLeg: world(tg.origin, tg.x, tg.y), space: s.space, arm: side, hand: s.reach == .hand, rot: s.rot.map { $0 + tg.origin.turn },
                                fold: s.fold, soft: Tuning.armSoft, j)
        let point = kin.opened(onLeg, arm: side, hand: s.reach == .hand, rot: s.rot.map { $0 + tg.origin.turn }, fold: s.fold, soft: Tuning.armSoft, j)
        if s.rot == nil && s.reach != .hand {
            kin.arm(&j, side, to: point, weight: s.weight, soft: Tuning.armSoft, fold: s.fold)
        } else {
            kin.reach(&j, side, to: point, weight: s.weight, soft: Tuning.armSoft, hand: s.reach == .hand,
                                 rot: s.rot.map { $0 + tg.origin.turn }, fold: s.fold)
        }
    }

    // MARK: - One step's pose

    /// A clip covered by an override clip fading in over it on its track keeps its IK targets at full weight until that clip is in
    /// and then leaves, so the new clip's targets carry the limbs over (clips/FORMAT.md, "Sitting on the ground"). Where the new
    /// clip's own target on the same effector is letting go while it fades in (its weight `b` below its highest so far, `p`), the
    /// covered target gives way with it: its weight times (1 − w) / (1 − w · b / p), `w` the new clip's fade, so the limb is the
    /// crossfade of the two clips' results and nothing is left to end in one step when the covered clip leaves (the lab's
    /// `coverTargets`; 15 November 2026: on the grown-up on the steep tier the stand-up's fade in, stretched by the gap from his
    /// seat, outlasts its far hand's hold on the knee, and the rest's knee target ended in one frame, the far hand dropping 68 PSD
    /// px). While the new clip's target holds or takes hold (`b` at its peak: the book's hand coming up as reading begins) the factor
    /// is 1, as before.
    func coverTargets(_ targets: inout [TargetSample]) {
        for tr in 0..<2 {
            let list = tracks[tr]
            for top in list.indices.dropFirst() {
                let instance = list[top]
                guard instance.fadeIn != nil, instance.fadeOut == nil, instance.clip.clip.mode != .additive else { continue }
                let w = instance.weight
                for g in targets where g.track == tr && g.instance == top && g.clipWeight < instance.peaks[g.effector.index] {
                    let k = (1 - w) / (1 - w * g.clipWeight / instance.peaks[g.effector.index])
                    for n in targets.indices where targets[n].track == tr && targets[n].instance < top && targets[n].effector == g.effector
                        && list[targets[n].instance].fadeOut == nil {
                        targets[n].weight *= k
                    }
                }
            }
        }
    }

    /// The seat the stick leans in for this step, or nil (`FigureActionPlayer.seatCane`); the tip's place is worked out once per
    /// slope.
    mutating func seatCaneNow(_ targets: [TargetSample]) -> RigSkeleton.SeatCane? {
        guard skeleton.hold?.plant != nil else { return nil }
        let tracks = self.tracks
        return Self.seatCane(targets, anchor: { tracks[$0.track][$0.instance].anchorX }, tipOffset: {
            let slope = parameters.slopeDegrees
            if let hit = seatTipCache[slope] { return hit }
            let offset = Self.seatTipOffset(parameters: parameters, body: body)
            if let offset { seatTipCache[slope] = offset }
            return offset
        })
    }

    /// The lab's `compose`: the locomotion, the tracks layered over it, follow-through on what the clips own, breathing, the
    /// hip targets, forward kinematics, the feet (the transition's or the stand's, then the clips'), the hands and the look-at,
    /// then the swaps, the draw order and the blink.
    mutating func compose() -> PlayerFrame {
        typealias C = ChannelPose
        // What does not change while the step is composed, read once: in a mutating method an unoptimized build copies the
        // whole player into a stack temporary at every read of a computed property, and this frame read these some forty times.
        // (Only the targets' captures, in `resolve`, and their peaks change here.)
        let options: Options = self.options, kin: ClipKinematics = self.kin, skeleton: RigSkeleton = self.skeleton
        let retarget: ClipRetarget? = self.retarget, auto: Automatic = self.auto, spaces: TargetSpaces = self.spaces
        let base = locomotionPose()
        var p = base.channels
        var own = [Double](repeating: 0, count: FigureClip.Bone.allCases.count)
        var targets: [TargetSample] = []
        var swaps = SwapList()
        // A body holding a prop keeps its near hand as drawn, on the prop.
        var drawOrder: FigureClip.DrawOrder?
        var locks: [(side: Int, value: Double, weight: Double)] = []
        var springList: [(settings: [(FigureClip.SpringName, [(FigureClip.SpringField?, Double)])], weight: Double)] = []
        var deform: [String: [DeformTerm]]?
        for tr in 0..<2 {
            let below = p
            // A clip's look-at leaves with the clip (the hand-over, 14 November 2026): the instances above an override clip, crossfading in
            // over it, take its look's weight by how far they are in (an old hold keeps weight 1 under the entering clip, and its look would
            // drop in one step when it ends: the reader's head jumped 82 px as he rose). `lookShare`: the product of (1 - weight) over the
            // override instances above.
            var lookShare = [Double](repeating: 1, count: tracks[tr].count)
            var above = 1.0
            for k in tracks[tr].indices.reversed() {
                lookShare[k] = above
                if tracks[tr][k].clip.clip.mode != .additive { above *= 1 - tracks[tr][k].weight }
            }
            // And the body track's look gives way to an override gesture that turns the head, by its weight and its mask's share of
            // the head (17 November 2026, the merge: the reading hold's look on the book held the head down through the seated yawn,
            // so the hand that came to the mouth folded the arm shut, a 290 px pop on the grown-up).
            if tr == 0 {
                var gesture = 1.0
                for instance in tracks[1] where instance.clip.clip.mode != .additive {
                    gesture *= 1 - instance.weight * (instance.clip.clip.mask[.head] ?? 0)
                }
                for k in lookShare.indices { lookShare[k] *= gesture }
            }
            for k in tracks[tr].indices {
                let instance = tracks[tr][k], clip = instance.clip, w = instance.weight, t = instance.t, seam = clip.seam
                let lagIK = clip.overlapWeights(instance.targets, at: t, c2Weights: options.c2Weights), wrapped = instance.wrapped
                if clip.clip.mode == .additive {
                    if let reference = instance.reference {
                        // Version 2: the keys are absolute; the clip adds its difference from the reference (no anchor).
                        for (n, (c, keys)) in clip.channels.enumerated() {
                            let tc = clip.time(n, at: t, ik: lagIK, wrapped: wrapped)
                            p[c] += (FigureClip.value(of: keys, at: tc, seam: seam) - reference[c]) * w * clip.channelMask[c]
                        }
                    } else {
                        for (n, (c, keys)) in clip.channels.enumerated() {
                            var v = FigureClip.value(of: keys, at: clip.time(n, at: t, ik: lagIK, wrapped: wrapped), seam: seam)
                            if c == C.rootX { v += instance.anchorX }
                            p[c] += v * w * clip.channelMask[c]
                        }
                    }
                } else {
                    var full = below
                    for (n, (c, keys)) in clip.channels.enumerated() {
                        var v = FigureClip.value(of: keys, at: clip.time(n, at: t, ik: lagIK, wrapped: wrapped), seam: seam)
                        if c == C.rootX { v += instance.anchorX }
                        full[c] = RigMath.lerp(below[c], v, clip.channelMask[c])
                    }
                    for c in 0..<C.count { p[c] = RigMath.lerp(p[c], full[c], w) }
                    for (b, m) in clip.maskBones { own[b] = 1 - (1 - own[b]) * (1 - w * m) }
                }
                for (e, target) in instance.targets {
                    let clipWeight = min(1, max(0, FigureClip.value(of: target.weight, at: t, seam: seam, weight: options.c2Weights)))
                    targets.append(TargetSample(
                        effector: e, space: target.space, clipWeight: clipWeight,
                        x: target.x.map { FigureClip.value(of: $0, at: t, seam: seam) }, y: target.y.map { FigureClip.value(of: $0, at: t, seam: seam) },
                        roll: target.roll.map { FigureClip.value(of: $0, at: t, seam: seam) },
                        rot: target.rot.map { FigureClip.value(of: $0, at: t, seam: seam) },
                        reach: target.reach, fold: target.fold, eyes: target.eyes, relative: target.relative == true,
                        track: tr, instance: k, weight: clipWeight * w * (e == .look ? lookShare[k] : 1)
                    ))
                    // Activation edges: an unkeyed channel is captured afresh each time the weight rises from zero.
                    if clipWeight <= 0 { tracks[tr][k].captures[e.index] = nil }
                    tracks[tr][k].peaks[e.index] = max(tracks[tr][k].peaks[e.index], clipWeight)
                }
                if w >= 0.5 {
                    for (slot, keys) in clip.swaps {
                        if let v = FigureClip.value(of: keys, at: t) { swaps.set(slot, v) }
                    }
                    if !clip.clip.order.isEmpty, let v = FigureClip.value(of: clip.clip.order, at: t) { drawOrder = v }
                }
                // Version 2: the stand's foot locks and the spring settings, blended in the order the instances started.
                for (side, keys) in instance.pins {
                    locks.append((side, min(1, max(0, FigureClip.value(of: keys, at: t, seam: seam, weight: options.c2Weights))), w))
                }
                if !clip.springs.isEmpty {
                    let settings = clip.springs.map { spring -> (FigureClip.SpringName, [(FigureClip.SpringField?, Double)]) in
                        var fields: [(FigureClip.SpringField?, Double)] = spring.fields.map { ($0.0, $0.1) }
                        if let mix = spring.mix { fields.append((nil, FigureClip.value(of: mix, at: t, seam: seam))) }
                        return (spring.name, fields)
                    }
                    springList.append((settings, w))
                }
                // Version 5: the parts' deformations, layered as the channels are: an override clip's part replaces what is
                // below by its weight (the shapes below scaled by 1 − w, its own by w), an additive clip's adds its own by w.
                if !clip.deforms.isEmpty {
                    var layered = deform ?? [:]
                    let additive = clip.clip.mode == .additive
                    for (part, terms) in clip.deformations(at: t, ik: lagIK, wrapped: wrapped, weight: w) {
                        var below = layered[part] ?? []
                        if !additive { for k in below.indices { below[k].weight *= 1 - w } }
                        layered[part] = below + terms
                    }
                    deform = layered
                }
            }
        }
        if var layered = deform {
            for part in Array(layered.keys) {
                let kept = layered[part]!.filter { $0.weight > 0 }
                layered[part] = kept.isEmpty ? nil : kept
            }
            deform = layered.isEmpty ? nil : layered
        }
        coverTargets(&targets)
        let springs = springBase.blended(springList)
        let secondary = parameters.secondary
        // Follow-through of what the clips move (the walk and the stand bring their own): forearm and hand trail, the head
        // lags the chest.
        if secondary {
            for i in 0...1 {
                let a = own[FigureClip.Bone.upperArm(i).index], h = own[FigureClip.Bone.hand(i).index]
                p[C.forearm(i)] += a * (auto.farm[i].x * springs[.forearm(i)].mix)
                p[C.hand(i)] += (h != 0 ? h : a) * (auto.hand[i].x * springs[.hand(i)].mix)
            }
            p[C.head] += own[FigureClip.Bone.head.index] * (auto.head.x * springs[.head].mix)
        }
        // Breathing: the chest lifts and opens, the shoulders rise, the head keeps its gaze; less while walking; `breath` deep.
        if options.breathing {
            let b = (Automatic.breathCurve(auto.breathPhase) - 0.5) * (1 - (1 - Tuning.breathWalking) * base.walkShare) * options.breath
            p[C.chest] += Tuning.breathChest * b
            p[C.shoulderY(0)] += breathShoulder * b
            p[C.shoulderY(1)] += breathShoulder * b
            p[C.head] += Tuning.breathHead * b
        }
        // The layered idle (opt-in): the sines, less while walking; the stand's pinned feet hold the legs.
        if options.idle > 0 {
            let a = options.idle * (1 - base.walkShare)
            for (k, layer) in Automatic.idleLayers.enumerated() {
                p[layer.channel] += a * layer.amplitude * sin(2 * Double.pi * clock / layer.period + auto.idlePhase[k])
            }
        }
        // Hip targets move the hip before the forward kinematics.
        for s in targets where s.effector == .hip && s.weight > 0 {
            guard let tg = resolve(s, p, nil) else { continue }
            let q = spaces.world(tg.origin, tg.x, tg.y)
            p[C.hipX] = RigMath.lerp(p[C.hipX], q.x - p[C.rootX], s.weight)
            p[C.hipY] = RigMath.lerp(p[C.hipY], q.y - spaces.groundY(p[C.rootX]) - p[C.rootY], s.weight)
        }
        var j = kin.forward(p, tangent: tangent)
        for i in 0...1 {
            let bow = secondary ? auto.bow[i].x * springs[.bow(i)].mix : 0
            j.arms[i].bow = RigMath.lerp(base.bow[i], bow, own[FigureClip.Bone.upperArm(i).index])
        }
        // Feet: the transition's pins and steps (standing: the stand's planted feet, unless a clip takes the legs or locks
        // them), then the clips' targets.
        let th = parameters.slopeDegrees
        let feet = loco.mode == .stand ? standPins(own: own, locks: locks) : base.feet
        for f in feet {
            let foot = kin.foot(FootContact(x: f.x, y: spaces.groundY(f.x) + f.lift, roll: f.roll), support: th, ground: tangent)
            kin.leg(&j, f.i, to: foot, weight: f.w, soft: Tuning.legSoft)
        }
        // Another body: the feet of the legs the clips move, and the hands they bring near the ground, where the reference's are.
        retarget?.keepContacts(p, &j, own: own, kin: kin, slope: th, tangent: tangent, legSoft: Tuning.legSoft, armSoft: Tuning.armSoft)
        for s in targets where s.effector.isFoot && s.weight > 0 {
            guard let tg = resolve(s, p, j) else { continue }
            let q = spaces.world(tg.origin, tg.x, tg.y)
            let foot = kin.foot(FootContact(x: q.x, y: q.y, roll: tg.roll), support: spaces.supportAngle(s.space), ground: tangent)
            kin.leg(&j, s.effector.side, to: foot, weight: s.weight, soft: Tuning.legSoft)
        }
        // Hands, and the look-at: hands in the head's or the neck's space follow the head after the look turns it.
        let looks = targets.filter { $0.effector == .look && $0.weight > 0 }
        var look: LookResult?
        if looks.isEmpty {
            for s in targets where s.effector.isHand && s.weight > 0 { reachHand(&j, s, p) }
        } else {
            for s in targets where s.effector.isHand && s.weight > 0 && !s.onHead { reachHand(&j, s, p) }
            for s in looks {
                guard let tg = resolve(s, p, j) else { continue }
                let point = spaces.world(tg.origin, tg.x, tg.y)
                let r = kin.look(&p, neck: j.neck, at: point, weight: s.weight)
                look = LookResult(target: point, weight: r.weight, error: r.error,
                                  eyes: s.eyes == false || r.weight < 0.5 || !r.eyesUp ? nil : "up")
            }
            kin.headFromChannels(&j, p)
            for s in targets where s.effector.isHand && s.weight > 0 && s.onHead { reachHand(&j, s, p) }
        }
        retarget?.restHands(&j, kin: kin, tangent: tangent, armSoft: Tuning.armSoft)
        // The clips' bow as the arm ends folded (`ClipKinematics.bowRoom`: a folded arm does not bow); the walk's and the stand's
        // own, under no clip, as before.
        if secondary {
            for i in 0...1 {
                let owned = own[FigureClip.Bone.upperArm(i).index]
                let room: Double = owned > 0 ? ClipKinematics.bowRoom(j.arms[i]) : 1
                if room < 1 {
                    j.arms[i].bow = RigMath.lerp(base.bow[i], auto.bow[i].x * springs[.bow(i)].mix * room, owned)
                }
            }
        }
        // A body holding a prop: the near arm on it, whatever the walk and the clips did (the lab's `holdArm`), planted where the
        // locomotion puts its tip (`plantNow`).
        let plan = plantNow(walkShare: base.walkShare, rootX: p[C.rootX], ownRoot: own[FigureClip.Bone.root.index])
        // Down on the ground the stick leans on his near shoulder, its tip set once and kept (`RigSkeleton.plantSeated`); the near arm
        // is the clips' there when they bring that hand to the chest (the book).
        let seat = seatCaneNow(targets)
        skeleton.plantSeated(&j, plan: plan, seat: seat, walk: base.walkShare, tangent: tangent)
        if skeleton.hold != nil && (seat?.release ?? 0) < 0.5 { swaps.remove(FigureSlot.handNear.rawValue) }
        j.phase = loco.mode == .walk ? loco.walk.phase : 0
        return PlayerFrame(joints: j, hairRotation: 0, tuftRotation: Sides(0, 0), channels: p, swaps: swaps,
                           blink: auto.blinkState(clock: clock, shape: options.blinkShape), look: look, drawOrder: drawOrder, walkShare: base.walkShare,
                           springs: springs, deform: deform)
    }
}
