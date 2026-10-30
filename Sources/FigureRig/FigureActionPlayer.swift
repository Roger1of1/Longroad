import Foundation

/// Plays action clips (`FigureClip`, FORMAT.md) over the walk: the parts lab's `createActionPlayer` (`lab/rig.js`) ported to
/// Swift. It stops the walk on a foot plant before a clip that needs the stand and starts it again with one step; crossfades
/// clips on two tracks (body, gesture), loops held clips, follows `exit.next`; solves the clips' IK targets (feet on the ground,
/// hips on a seat, a hand on the head) with pins captured from the pose; swaps parts and the draw order; and adds the automatic
/// motion: breathing, seeded blinks, the follow-through of what the clips move, the hair and the scarf.
///
/// Time. It steps at a fixed 240 Hz like the walk (`FigureRig`), and is deterministic: the same parameters, clips, seed and
/// calls give the same frames, bit for bit; nothing reads a clock or a system random source. `update(by:)` is the lab's
/// `update(dt)` (round(dt × 240) steps, at least one); `advance(to:)` follows a clock and interpolates between steps.
///
/// ```swift
/// var player = FigureActionPlayer(parameters: WalkParameters(), clips: [sitDown, sitIdle, standUp])
/// player.startWalking()
/// player.play("sit_down")                // stops on the next foot plant, sits, idles until released
/// let events = player.update(by: 1 / 30)
/// let pose = player.pose()               // FigurePose: figure space's origin is the ground under the root (`rootX`)
/// ```
///
/// Units: positions given to and read from the player are PSD px along the horizontal (`rootX`, `startWalking(atX:)`, the
/// seat), like `FigureRig.distanceWalked`; clips themselves are in the lab's units (FORMAT.md).
///
/// Left out from the lab: the editor's helpers (`effectorIn`, `toWorld`), the old body's cane (as in `FigureRig`), and the
/// attachments' art: `swaps` names them, the renderer draws a part's own art until they exist (FORMAT.md, "Part swaps").
public struct FigureActionPlayer: Sendable {
    /// Simulation steps per second.
    public static let stepRate = 240.0
    static let dt = 1 / stepRate
    /// The longest stretch (s) one call simulates; beyond it the actions pause (the app was away).
    public static let maxCatchUp = 2.0

    /// The automatic motion's switches and the blinks' seed.
    public struct Options: Sendable, Equatable {
        /// Seeds the blinks (and, as `seed ^ 0x9E3779B9`, the breaths).
        public var seed: UInt32
        public var breathing: Bool
        public var blinks: Bool

        public init(seed: UInt32 = 1, breathing: Bool = true, blinks: Bool = true) {
            self.seed = seed
            self.breathing = breathing
            self.blinks = blinks
        }
    }

    /// What the legs are doing.
    public enum Locomotion: String, Sendable {
        case stand, walk
        /// Stopping on a foot plant, and starting with one step.
        case toStand, toWalk
    }

    /// Something that happened in the last call: a clip's events (`footPlant`, `loopStart`, `canInterrupt`, `contact`,
    /// custom `x…`), and the player's own: `clipStart`, `clipEnd`, `loopStart`, `footPlant` (source `walk`), `stopped` and
    /// `walking` (source `locomotion`).
    public struct Event: Sendable, Equatable {
        public let time: Double
        public let name: String
        /// The clip's name, `walk` or `locomotion`.
        public let source: String
        public let data: ClipValue?
    }

    /// A clip instance on a track.
    public struct Playing: Sendable, Equatable {
        public let track: FigureClip.Track
        public let name: String
        /// The clip's own time (s) and its crossfade weight.
        public let time: Double
        public let weight: Double
        /// Whether its loop is held (`release(_:)` ends it).
        public let held: Bool
    }

    /// A seat in the scene, PSD px: the x of its front top corner along the horizontal, its height above the ground there,
    /// and its depth.
    public struct Seat: Sendable, Equatable {
        public var x: Double
        public var height: Double
        public var depth: Double

        public init(x: Double, height: Double, depth: Double) {
            self.x = x
            self.height = height
            self.depth = depth
        }
    }

    /// The lab's `PLAYER_DEFAULTS` (FORMAT.md, "Player").
    enum Tuning {
        static let stepLift = 0.1, standFront = 0.08, standBack = -0.22
        static let breathPeriod = 4.0, breathJitter = 0.1, breathChest = -1.6, breathShoulder = 0.03, breathHead = 1.2
        static let breathWalking = 0.3
        static let blinkFirst = (1.5, 3.5), blinkGap = (3.0, 6.0), blinkDuration = (0.1, 0.15)
        static let blinkDouble = 0.15, blinkDoubleGap = 0.15
        static let legSoft = 0.997, armSoft = 0.99
    }

    // MARK: - State

    /// The walk and the stand (body, spirit, gait, `flex`, `secondary`); the slope is `slope`.
    public private(set) var parameters: WalkParameters
    public let options: Options
    public let stripTolerance: Double
    public private(set) var clips: [String: FigureClip] = [:]
    /// The ground's slope, degrees.
    public private(set) var slope: Double
    /// Seconds simulated.
    public private(set) var time = 0.0

    private var kinematics: ClipKinematics
    var seat: ClipSeat?
    private let layout: StripLayout

    // Locomotion
    struct Fade: Sendable {
        var t: Double
        let duration: Double
        /// The hip's path along the ground: a cubic from `x0` to `x1` with end slopes `m0`, `m1` (per unit of progress).
        let x0: Double, x1: Double, m0: Double, m1: Double
        /// The foot whose heel strike starts the walk.
        let foot: Int
    }

    enum Pin: Sendable {
        /// The foot stays where it struck, rolling flat.
        case planted(x: Double)
        /// The foot steps: push off (`off` of the way), swing, land (at `land`).
        case step(from: FootContact, toX: Double, toRoll: Double, off: Double, land: Double, push: Double)
    }

    struct FootTarget: Sendable {
        let side: Int
        let x: Double
        let lift: Double
        let roll: Double
        let weight: Double
    }

    /// What the legs are doing now.
    public private(set) var locomotion: Locomotion = .stand
    private var fade: Fade?
    private var pins: [Pin?] = [nil, nil]
    private var stopRequested = false
    private var walkRequested = false
    private var walkState: WalkState
    private var standState: WalkState
    private var standFront = 0
    private var walkJoints: LabJoints
    private var standJoints: LabJoints

    // Actions
    struct Instance: Sendable {
        let clip: FigureClip
        var t = 0.0
        var fadeIn: (t: Double, duration: Double)?
        var fadeOut: (t: Double, duration: Double)?
        let anchorX: Double
        var held: Bool
        var exiting = false
        var captures = [ClipTargeting.Capture?](repeating: nil, count: ClipEffector.allCases.count)

        var weight: Double {
            let fin = fadeIn.map { RigMath.smoother($0.duration > 0 ? $0.t / $0.duration : 1) } ?? 1
            let fout = fadeOut.map { 1 - RigMath.smoother($0.duration > 0 ? $0.t / $0.duration : 1) } ?? 1
            return fin * fout
        }

        var interruptible: Bool {
            let times = clip.interruptTimes
            return exiting || times.isEmpty || times.contains { t >= $0 }
        }
    }

    private var tracks: [[Instance]] = [[], []]
    private var queue: [(name: String, fade: Double?)] = []
    private var lastPose: ChannelPose?

    // Automatic motion
    private var rngBlink: Mulberry32
    private var rngBreath: Mulberry32
    private var breathPhase = 0.0
    private var breathPeriod: Double
    private var blinkNext: Double
    private var blinkStart = -1.0
    private var blinkDuration = 0.0
    private var blinkDouble = false

    private struct FollowThrough: Sendable {
        var farm = Sides(DampedSpring(), DampedSpring())
        var hand = Sides(DampedSpring(), DampedSpring())
        var bow = Sides(DampedSpring(), DampedSpring())
        var head = DampedSpring()
        var hair = DampedSpring()
        var previous: Reading?

        /// What the springs read off the last final pose.
        struct Reading: Sendable {
            let upper: Sides<Double>
            let fore: Sides<Double>
            let chest: Double
            let head: Double
            let neckY: Double
            let headY: Double
            var neckVelocity: Double?
            var headVelocity: Double?
        }
    }

    private var followThrough = FollowThrough()
    private var scarf = ClipScarf()

    // The last steps' final poses
    struct Frame: Sendable {
        var pose: ChannelPose
        var joints: LabJoints
        var hairRotation = 0.0
        var swaps: [FigurePart: String] = [:]
        var order: String?
        var walkShare: Double
    }

    private var current: Frame
    private var previous: Frame
    /// Steps simulated, and the clock time of step 0 for `advance(to:)`.
    private var steps = 0
    private var clockStart: Double?
    private var clockTime: Double?

    // MARK: - Setting up

    /// A player standing at the origin. `parameters`: the walk (its loop mode is ignored, and the arm swing is the round-2
    /// one, as in the lab's player); `clips` by their names; `stripTolerance` as `FigureRig`'s.
    public init(parameters: WalkParameters = WalkParameters(), clips: [FigureClip] = [], options: Options = Options(),
                stripTolerance: Double = FigureRig.defaultStripTolerance) {
        var p = parameters.walkable
        p.loopSeconds = nil
        p.arms = .round2
        if !p.slopeDegrees.isFinite || abs(p.slopeDegrees) >= 89 { p.slopeDegrees = 0 }
        self.parameters = p
        self.options = options
        self.stripTolerance = max(0.25, stripTolerance)
        layout = StripLayout(tolerance: self.stripTolerance, hairBends: true)
        slope = p.slopeDegrees
        kinematics = ClipKinematics(slope: slope)
        for clip in clips { self.clips[clip.name] = clip }
        rngBlink = Mulberry32(seed: options.seed)
        rngBreath = Mulberry32(seed: options.seed ^ 0x9E37_79B9)
        breathPeriod = Tuning.breathPeriod * (1 - Tuning.breathJitter + 2 * Tuning.breathJitter * rngBreath.next())
        blinkNext = rngBlink.next(Tuning.blinkFirst.0, Tuning.blinkFirst.1)
        walkState = WalkState(slopeDegrees: slope)
        standState = WalkState(slopeDegrees: slope)
        var peek = standState
        let still = StandSolver.step(&peek, parameters: p, front: 0, dt: 0, still: true)
        walkJoints = still
        standJoints = still
        let frame = Frame(pose: kinematics.channels(still, rootX: 0), joints: still, walkShare: 0)
        current = frame
        previous = frame
        startStanding(atX: 0)
    }

    /// Adds a clip (or replaces the one of its name).
    public mutating func add(_ clip: FigureClip) { clips[clip.name] = clip }

    /// Walks from `x` (PSD px) at gait `phase`, already in stride (the springs settled over three cycles).
    public mutating func startWalking(atX x: Double = 0, phase: Double = 0) {
        let phase = phase.isFinite ? phase - phase.rounded(.down) : 0
        startWalking(labX: x.isFinite ? x / RigSkeleton.unit : 0, phase: phase)
    }

    /// Stands at `x` (PSD px) with foot `front` (0 near, 1 far) in front, the arms settled.
    public mutating func startStanding(atX x: Double = 0, front: Int = 0) {
        startStanding(labX: x.isFinite ? x / RigSkeleton.unit : 0, front: front == 1 ? 1 : 0)
    }

    mutating func startWalking(labX x: Double, phase: Double) {
        warmWalk(phase: phase, hipX: x)
        locomotion = .walk
        fade = nil
        pins = [nil, nil]
        walkJoints = stepWalk()
    }

    mutating func startStanding(labX x: Double, front: Int) {
        warmStand(x, front: front)
        locomotion = .stand
        fade = nil
        pins = [nil, nil]
    }

    /// Stops on the next foot plant (while walking).
    public mutating func stop() {
        if locomotion == .walk { stopRequested = true }
    }

    /// Walks on once no clip plays, starting with one step.
    public mutating func walk() { walkRequested = true }

    /// Queues a clip by name; it starts when its entry allows (a `stand` clip stops the walk first) and the clip on its track
    /// may be interrupted. `fade`: its crossfade in (s), instead of the clip's. False for a clip the player does not have.
    @discardableResult
    public mutating func play(_ name: String, fade: Double? = nil) -> Bool {
        guard clips[name] != nil else { return false }
        queue.append((name, fade.map { $0.isFinite ? max(0, $0) : 0 }))
        return true
    }

    /// Ends the held loop of the top clip on `track`: a loop that spans the whole clip leaves at once (to `exit.next`, or
    /// fading out); an inner loop plays on to the end.
    public mutating func release(_ track: FigureClip.Track = .body) {
        let tr = Self.index(track)
        guard let k = tracks[tr].indices.last, tracks[tr][k].held, let loop = tracks[tr][k].clip.loop else { return }
        tracks[tr][k].held = false
        if loop.end >= tracks[tr][k].clip.duration - 1e-9 && !tracks[tr][k].exiting {
            var discarded: [Event] = []
            beginExit(tr, k, &discarded)
        }
    }

    /// The scene's seat (PSD px), or nil: then a clip with seat targets uses the seat it was authored with, placed where it
    /// starts. A seat with a negative height or no depth is ignored.
    public mutating func setSeat(_ seat: Seat?) {
        guard let seat else { self.seat = nil; return }
        let u = RigSkeleton.unit
        guard seat.x.isFinite, seat.height.isFinite, seat.depth.isFinite, seat.height >= 0, seat.depth > 0 else { return }
        self.seat = ClipSeat(x: seat.x / u, height: seat.height / u, depth: seat.depth / u)
    }

    mutating func setSeat(lab seat: ClipSeat?) { self.seat = seat }

    /// The ground's slope (degrees, below 89 either way), at once.
    public mutating func setSlope(_ degrees: Double) {
        guard degrees.isFinite, abs(degrees) < 89 else { return }
        slope = degrees
        parameters.slopeDegrees = degrees
        kinematics = ClipKinematics(slope: degrees)
        walkState.slopeShown = degrees
        standState.slopeShown = degrees
    }

    // MARK: - Reading

    /// The figure at the current time: every part once, back to front in the frame's draw order. Figure space's origin is
    /// the ground under the root (`rootX`), PSD px, x forward, y down.
    public func pose() -> FigurePose {
        let frame = displayed()
        let skin = FigureSkin(joints: frame.joints, flex: parameters.flex, hairRotation: frame.hairRotation)
        return Self.arranged(layout.pose(skin), current.order)
    }

    /// The figure `weight` of the way from this player's pose to `rig`'s (0: the player's, 1: the rig's), joint by joint, each
    /// skeleton taken about its own figure-space origin: a walk that takes over from the player after an action blends in over a
    /// moment instead of cutting (SceneRendering's `RigPoseSource`, after the stretch at a focus session's end). Their bodies
    /// agree within a fraction of a pixel once the player walks; the scarf, the breath and the arms' follow-through are each
    /// simulated on their own (up to 20 px apart at the scarf's tip). The hair's turn fades out (the walk's hair is rigid), the
    /// draw order is this frame's. A weight that is not finite counts as 1.
    public func pose(handingOverTo rig: FigureRig, weight: Double) -> FigurePose {
        let w = weight.isFinite ? min(max(weight, 0), 1) : 1
        let frame = displayed()
        let joints = LabJoints.interpolate(frame.joints.aboutOrigin, rig.skeleton().aboutOrigin, w)
        let skin = FigureSkin(joints: joints, flex: RigMath.lerp(parameters.flex, rig.parameters.flex, w),
                              hairRotation: frame.hairRotation * (1 - w))
        return Self.arranged(layout.pose(skin), current.order)
    }

    /// The skeleton at the current time, in figure space.
    public func joints() -> FigureJoints { FigureJoints(displayed().joints) }

    /// Part swaps this frame: an attachment's name, or `FigureClip.hidden`. Parts not listed draw their own art.
    public var swaps: [FigurePart: String] { current.swaps }

    /// The parts back to front this frame.
    public var drawOrder: [FigurePart] {
        guard let name = current.order, let arrangement = ClipArrangement(rawValue: name) else { return FigureSkin.drawOrder }
        return arrangement.apply(to: FigureSkin.drawOrder)
    }

    /// The figure's root along the horizontal, PSD px from the player's origin: where figure space's origin lies.
    public var rootX: Double { (lastPose?[.rootX] ?? 0) * RigSkeleton.unit }

    /// How much of the pose is the walk (1 walking, 0 standing).
    public var walkShare: Double { current.walkShare }

    /// Whether a clip plays or waits.
    public var isBusy: Bool { tracks.contains { !$0.isEmpty } || !queue.isEmpty }

    /// The clips on the tracks, bottom up.
    public var playing: [Playing] {
        FigureClip.Track.allCases.flatMap { track in
            tracks[Self.index(track)].map { Playing(track: track, name: $0.clip.name, time: $0.t, weight: $0.weight, held: $0.held) }
        }
    }

    /// The scene's seat (PSD px), if any.
    public var currentSeat: Seat? {
        seat.map { Seat(x: $0.x * RigSkeleton.unit, height: $0.height * RigSkeleton.unit, depth: $0.depth * RigSkeleton.unit) }
    }

    /// The walk's speed, PSD px per second along the horizontal.
    public var walkSpeed: Double {
        let g = gaitInfo()
        return g.distance / g.cycle * RigSkeleton.unit
    }

    static func index(_ track: FigureClip.Track) -> Int { track == .body ? 0 : 1 }

    static func arranged(_ pose: FigurePose, _ order: String?) -> FigurePose {
        guard let name = order, let arrangement = ClipArrangement(rawValue: name) else { return pose }
        let byPart = Dictionary(uniqueKeysWithValues: pose.parts.map { ($0.part, $0) })
        return FigurePose(parts: arrangement.apply(to: pose.parts.map(\.part)).compactMap { byPart[$0] })
    }

    /// The final joints and hair turn as shown: the current step's, or between the last two steps for `advance(to:)`.
    func displayed() -> Frame {
        guard let start = clockStart, let clock = clockTime, steps > 0 else { return current }
        var target = (clock - start) * Self.stepRate
        if abs(target - target.rounded()) < 1e-6 { target = target.rounded() }
        let t = target - Double(steps - 1)
        if t >= 1 { return current }
        if t <= 0 { return previous }
        var frame = current
        frame.joints = LabJoints.interpolate(previous.joints, current.joints, t)
        frame.hairRotation = RigMath.lerp(previous.hairRotation, current.hairRotation, t)
        return frame
    }

    /// The last step's final pose (lab space).
    var frame: Frame { current }

    // MARK: - Advancing

    /// Advances `seconds` in round(seconds × 240) steps, at least one (the lab's `update`), and returns the events of the
    /// interval. At most `maxCatchUp` seconds are simulated.
    @discardableResult
    public mutating func update(by seconds: Double) -> [Event] {
        let wanted = seconds.isFinite ? (seconds * Self.stepRate).rounded(.toNearestOrAwayFromZero) : 1
        let n = Int(min(max(1, wanted), Self.maxCatchUp * Self.stepRate))
        var events: [Event] = []
        for _ in 0..<n { substep(&events) }
        clockTime = nil
        return events
    }

    /// Advances to the clock time `time` (s; the first call sets where the clock is) and returns the events since the last
    /// call. An earlier time is ignored. After a gap over `maxCatchUp` the actions pause for the rest of it.
    @discardableResult
    public mutating func advance(to time: Double) -> [Event] {
        guard time.isFinite else { return [] }
        if clockStart == nil { clockStart = time - Double(steps) / Self.stepRate }
        guard var start = clockStart, time >= (clockTime ?? -.infinity) else { return [] }
        var target = (time - start) * Self.stepRate
        if abs(target - target.rounded()) < 1e-6 { target = target.rounded() }
        guard target.isFinite, target < Double(Int.max / 2) else { return [] }
        var needed = Int(target.rounded(.up))
        let catchUp = Int(Self.maxCatchUp * Self.stepRate)
        if needed - steps > catchUp {
            start += Double(needed - steps - catchUp) / Self.stepRate
            clockStart = start
            needed = steps + catchUp
        }
        var events: [Event] = []
        while steps < needed { substep(&events) }
        clockTime = time
        return events
    }

    private mutating func substep(_ events: inout [Event]) {
        time += Self.dt
        stepAutomatic()
        processQueue(&events)
        stepLocomotion(&events)
        stepActions(&events)
        var frame = compose()
        secondary(&frame)
        previous = current
        current = frame
        lastPose = frame.pose
        steps += 1
    }

    // MARK: - Locomotion

    struct GaitInfo {
        let cycle: Double
        let distance: Double
        let c0: Double
        let strike: Double
    }

    /// The walk's step geometry (the lab's `gaitInfo`): cycle, hip travel per cycle, where the heel lands ahead of the hip.
    func gaitInfo() -> GaitInfo {
        let w = parameters.gait, th = slope
        let distance = 2 * w.stepLen * w.stride * parameters.strideScale * cos(th * RigMath.degree)
        return GaitInfo(cycle: parameters.cycleDuration, distance: distance,
                        c0: 0.5 * distance * w.beta + w.bias + w.biasSlope * tan(th * RigMath.degree), strike: w.strike)
    }

    private mutating func stepWalk() -> LabJoints {
        WalkSolver.step(&walkState, parameters: parameters, dt: Self.dt, breathing: false)
    }

    private mutating func stepStand() -> LabJoints {
        StandSolver.step(&standState, parameters: parameters, front: standFront, dt: Self.dt)
    }

    /// The walk from rest over three cycles (the springs settle), then moved to `hipX` at gait `phase`.
    private mutating func warmWalk(phase: Double, hipX: Double) {
        walkState = WalkState(slopeDegrees: slope)
        let total = (3 + phase) * gaitInfo().cycle, n = Int((total * Self.stepRate).rounded(.up)), dt = total / Double(n)
        for _ in 0..<n { _ = WalkSolver.step(&walkState, parameters: parameters, dt: dt, breathing: false) }
        walkState.move(toHipX: hipX)
        walkState.phase = phase
    }

    /// The stand from rest for a second (the arms settle), then moved to `x`.
    private mutating func warmStand(_ x: Double, front: Int) {
        standFront = front
        standState = WalkState(slopeDegrees: slope)
        for _ in 0..<240 { _ = stepStand() }
        standState.move(toHipX: x)
        standJoints = stepStand()
    }

    /// Stops on the walk's foot plant: the struck foot stays (rolling flat), the hip brakes at a constant rate to stand over
    /// it, the other foot steps up beside it.
    private mutating func beginStop(lead: Int) {
        let j = walkJoints, g = gaitInfo()
        let cL = ClipKinematics.contact(j.legs[lead], support: slope), cT = ClipKinematics.contact(j.legs[1 - lead], support: slope)
        let root = cL.x - Tuning.standFront, h0 = walkState.hipX, v = g.distance / g.cycle, d = root - h0
        let duration = min(0.8, max(0.35, 2 * d / v))
        warmStand(root, front: lead)
        locomotion = .toStand
        stopRequested = false
        fade = Fade(t: -Self.dt, duration: duration, x0: h0, x1: root, m0: v * duration, m1: 0, foot: 0)
        pins[lead] = .planted(x: cL.x)
        pins[1 - lead] = .step(from: cT, toX: root + Tuning.standBack, toRoll: 0, off: 0.1, land: 0.85, push: min(cT.roll, -20))
    }

    /// Starts walking with one step: the back foot steps to where the walk's heel strikes, the hip speeds up at a constant
    /// rate, and the walk (run alongside from the right phase) takes over at that heel strike.
    private mutating func beginWalk() {
        let front = standFront, root = standState.hipX, g = gaitInfo(), v = g.distance / g.cycle
        let d = Tuning.standFront - g.c0 + 0.5 * g.distance
        let duration = min(0.8, max(0.35, 2 * d / v)), hw = root + d
        let handPhase = front == 0 ? 0.5 : 0
        warmWalk(phase: ((handPhase - duration / g.cycle).truncatingRemainder(dividingBy: 1) + 1).truncatingRemainder(dividingBy: 1),
                 hipX: hw - v * duration)
        walkJoints = stepWalk()
        locomotion = .toWalk
        walkRequested = false
        fade = Fade(t: Self.dt, duration: duration, x0: root, x1: hw, m0: 0, m1: v * duration, foot: 1 - front)
        let back = ClipKinematics.contact(standJoints.legs[1 - front], support: slope)
        pins[front] = .planted(x: ClipKinematics.contact(standJoints.legs[front], support: slope).x)
        pins[1 - front] = .step(from: back, toX: hw + g.c0, toRoll: g.strike, off: 0.15, land: 1, push: -22)
    }

    private mutating func stepLocomotion(_ events: inout [Event]) {
        if locomotion != .stand {
            let before = walkState.phase
            walkJoints = stepWalk()
            let ph = walkJoints.phase, plant = ph < before ? 0 : before < 0.5 && ph >= 0.5 ? 1 : -1
            if plant >= 0 && locomotion == .walk {
                events.append(Event(time: time, name: "footPlant", source: "walk", data: .object(["foot": .number(Double(plant))])))
                if stopRequested { beginStop(lead: plant) }
            }
        }
        if locomotion != .walk { standJoints = stepStand() }
        if var f = fade {
            f.t += Self.dt
            fade = f
            if f.t >= f.duration {
                let toStand = locomotion == .toStand
                if !toStand {
                    events.append(Event(time: time, name: "footPlant", source: "walk", data: .object(["foot": .number(Double(f.foot))])))
                }
                locomotion = toStand ? .stand : .walk
                fade = nil
                pins = [nil, nil]
                events.append(Event(time: time, name: toStand ? "stopped" : "walking", source: "locomotion", data: nil))
            }
        }
    }

    /// The locomotion pose as channels, the walk's share of it, the arms' bow, and the transition's foot targets.
    private func locomotionPose() -> (pose: ChannelPose, walkShare: Double, bow: Sides<Double>, feet: [FootTarget]) {
        let k = kinematics
        if locomotion == .walk {
            return (k.channels(walkJoints, rootX: walkState.hipX), 1, walkJoints.arms.map(\.bow), [])
        }
        let ps = k.channels(standJoints, rootX: standState.hipX)
        guard locomotion != .stand, let f = fade else { return (ps, 0, standJoints.arms.map(\.bow), []) }
        let pw = k.channels(walkJoints, rootX: walkState.hipX)
        let u = min(1, max(0, f.t / f.duration)), w = RigMath.smoother(u), ws = locomotion == .toStand ? w : 1 - w
        var p = ChannelPose()
        for c in ClipChannel.allCases { p[c] = RigMath.lerp(pw[c], ps[c], ws) }
        let u2 = u * u, u3 = u2 * u
        let hipX = (2 * u3 - 3 * u2 + 1) * f.x0 + (u3 - 2 * u2 + u) * f.m0 + (-2 * u3 + 3 * u2) * f.x1 + (u3 - u2) * f.m1
        p[.hipX] = hipX + ws * (standJoints.hip.x - standState.hipX) - p[.rootX]
        var feet: [FootTarget] = []
        for i in 0...1 {
            guard let pin = pins[i] else { continue }
            let cw = ClipKinematics.contact(walkJoints.legs[i], support: slope)
            switch pin {
            case .planted(let x):
                feet.append(FootTarget(side: i, x: x, lift: 0, roll: RigMath.lerp(0, cw.roll, 1 - ws), weight: 1))
            case let .step(from, toX, toRoll, off, land, push):
                // Push off (the heel rises), swing with a lift, land; the flat-heel point eases from start to end.
                let sx: Double, sLift: Double, sRoll: Double
                if u <= off {
                    sx = from.x
                    sLift = 0
                    sRoll = RigMath.lerp(from.roll, push, RigMath.smoother(u / off))
                } else {
                    let v = min(1, (u - off) / (land - off)), distance = abs(toX - from.x)
                    sx = RigMath.lerp(from.x, toX, RigMath.smoother(v))
                    sLift = Tuning.stepLift * min(1.5, 0.4 + distance) * 16 * v * v * (1 - v) * (1 - v)
                    sRoll = RigMath.lerp(push, toRoll, RigMath.smoother(v))
                }
                // The step grows out of the walk's own foot when stopping (it is still pushing off) and into it when
                // starting (its swing lands where the step does), so the foot never lags the moving hip.
                let b = locomotion == .toStand ? RigMath.smoother(u / 0.6) : 1 - RigMath.smoother((u - 0.4) / 0.6)
                let liftWalk = cw.y - k.groundY(cw.x)
                feet.append(FootTarget(side: i, x: RigMath.lerp(cw.x, sx, b), lift: max(0, RigMath.lerp(liftWalk, sLift, b)),
                                       roll: RigMath.lerp(cw.roll, sRoll, b), weight: 1))
            }
        }
        // As in the walk, the hip stays within reach of the feet on the ground: a smooth minimum of its height and what they
        // allow.
        let r = RigSkeleton.leg * 0.993, softness = 0.03, hipWorldX = p[.rootX] + p[.hipX]
        var candidates = [k.groundY(p[.rootX]) + p[.rootY] + p[.hipY]]
        for foot in feet where foot.lift < 1e-3 {
            let a = ClipKinematics.foot(FootContact(x: foot.x, y: k.groundY(foot.x), roll: foot.roll), support: slope).ankle
            let dx = max(-0.97 * r, min(0.97 * r, a.x - hipWorldX))
            candidates.append(a.y + (r * r - dx * dx).squareRoot())
        }
        let lowest = candidates.min()!
        let hy = lowest - softness * log(candidates.reduce(0) { $0 + exp(-($1 - lowest) / softness) })
        if candidates.count > 1 { p[.hipY] = min(p[.hipY], hy - k.groundY(p[.rootX]) - p[.rootY]) }
        let bow = Sides(RigMath.lerp(walkJoints.arms.near.bow, standJoints.arms.near.bow, ws),
                        RigMath.lerp(walkJoints.arms.far.bow, standJoints.arms.far.bow, ws))
        return (p, 1 - ws, bow, feet)
    }

    // MARK: - Actions

    private mutating func startInstance(_ name: String, fade: Double?, _ events: inout [Event]) {
        guard let clip = clips[name] else { return }
        let p = lastPose ?? locomotionPose().pose
        let r0 = clip.rootX?.sample(0) ?? 0
        let instance = Instance(clip: clip, fadeIn: (0, fade ?? clip.fadeIn), anchorX: p[.rootX] - r0, held: clip.loop != nil)
        if seat == nil, clip.usesSeat, let s = clip.stageSeat {
            seat = ClipSeat(x: instance.anchorX + s.x, height: s.height, depth: s.depth)
        }
        tracks[Self.index(clip.track)].append(instance)
        events.append(Event(time: time, name: "clipStart", source: name, data: nil))
    }

    private mutating func beginExit(_ tr: Int, _ k: Int, _ events: inout [Event]) {
        tracks[tr][k].exiting = true
        let clip = tracks[tr][k].clip
        if let nextName = clip.next, let next = clips[nextName] {
            queue.insert((nextName, next.fadeIn), at: 0)
            return
        }
        tracks[tr][k].fadeOut = (0, clip.fadeOut)
        // Root hand-off: a clip that moved the figure leaves the stand where it ends.
        if clip.mask[ClipBone.root.rawValue] > 0, let rootX = clip.rootX, locomotion == .stand {
            standState.move(toHipX: tracks[tr][k].anchorX + rootX.sample(clip.duration))
        }
        events.append(Event(time: time, name: "clipEnd", source: clip.name, data: nil))
    }

    private mutating func processQueue(_ events: inout [Event]) {
        var k = 0
        while k < queue.count {
            let request = queue[k]
            guard let clip = clips[request.name] else { queue.remove(at: k); continue }
            if clip.entry == .stand && locomotion != .stand {
                if locomotion == .walk { stopRequested = true }
                k += 1
                continue
            }
            if let top = tracks[Self.index(clip.track)].last, !top.interruptible {
                k += 1
                continue
            }
            queue.remove(at: k)
            startInstance(request.name, fade: request.fade, &events)
        }
        if walkRequested && locomotion == .stand && !isBusy { beginWalk() }
    }

    private mutating func stepActions(_ events: inout [Event]) {
        for tr in 0..<tracks.count {
            for k in tracks[tr].indices {
                var inst = tracks[tr][k]
                let clip = inst.clip, t0 = inst.t
                var t1 = t0 + Self.dt
                func cross(_ a: Double, _ b: Double) {
                    for e in clip.events where e.time > a && e.time <= b {
                        events.append(Event(time: time, name: e.name, source: clip.name, data: e.data))
                    }
                }
                if inst.held, let loop = clip.loop, t1 >= loop.end {
                    cross(t0, loop.end)
                    t1 = loop.start + (t1 - loop.end)
                    events.append(Event(time: time, name: "loopStart", source: clip.name, data: nil))
                    cross(loop.start - 1e-12, t1)
                } else {
                    cross(t0, t1)
                }
                inst.t = min(t1, clip.duration)
                if var f = inst.fadeIn {
                    f.t += Self.dt
                    inst.fadeIn = f.t >= f.duration ? nil : f
                }
                if var f = inst.fadeOut {
                    f.t += Self.dt
                    inst.fadeOut = f
                }
                tracks[tr][k] = inst
            }
            // Fully faded in: the instances under it on this track are covered and leave; fully faded out: it leaves.
            var list = tracks[tr]
            if list.count > 1 {
                for k in stride(from: list.count - 1, to: 0, by: -1) where list[k].fadeIn == nil && list[k].fadeOut == nil {
                    list.removeFirst(k)
                    break
                }
            }
            tracks[tr] = list.filter { inst in inst.fadeOut.map { $0.t < $0.duration } ?? true }
            if let k = tracks[tr].indices.last, !tracks[tr][k].exiting, !tracks[tr][k].held {
                let top = tracks[tr][k], next = top.clip.next.flatMap { clips[$0] }
                if top.t >= top.clip.duration - (next?.fadeIn ?? top.clip.fadeOut) - 1e-9 { beginExit(tr, k, &events) }
            }
        }
    }

    // MARK: - Automatic motion

    private mutating func stepAutomatic() {
        breathPhase += Self.dt / breathPeriod
        if breathPhase >= 1 {
            breathPhase -= 1
            breathPeriod = Tuning.breathPeriod * (1 - Tuning.breathJitter + 2 * Tuning.breathJitter * rngBreath.next())
        }
        guard options.blinks else { return }
        if blinkStart >= 0 && time >= blinkStart + blinkDuration {
            let end = blinkStart + blinkDuration
            blinkStart = -1
            blinkNext = end + (blinkDouble ? Tuning.blinkDoubleGap : rngBlink.next(Tuning.blinkGap.0, Tuning.blinkGap.1))
        }
        if blinkStart < 0 && time >= blinkNext {
            blinkStart = blinkNext
            blinkDuration = rngBlink.next(Tuning.blinkDuration.0, Tuning.blinkDuration.1)
            blinkDouble = rngBlink.next() < Tuning.blinkDouble
        }
    }

    /// The blink's eyes now, if blinking: half closed for its first and last 30 %, closed between.
    private var blinkEyes: String? {
        guard blinkStart >= 0 else { return nil }
        let u = (time - blinkStart) / blinkDuration
        return u < 0.3 || u > 0.7 ? "eyesHalf" : "eyesClosed"
    }

    /// Breathing: 0 exhaled … 1 inhaled over one breath; the inhale takes 40 % of it.
    static func breathCurve(_ p: Double) -> Double {
        0.5 - 0.5 * cos(2 * Double.pi * (p < 0.4 ? p / 0.4 * 0.5 : 0.5 + (p - 0.4) / 0.6 * 0.5))
    }

    // MARK: - One step's final pose

    private struct Effect {
        let effector: ClipEffector
        let target: ClipSample.SampledTarget
        let track: Int
        let instance: Int
        let weight: Double
    }

    private mutating func compose() -> Frame {
        let loco = locomotionPose()
        var p = loco.pose
        var own = [Double](repeating: 0, count: ClipBone.allCases.count)
        var effects: [Effect] = []
        var swaps: [FigurePart: String] = [:]
        var order: String?
        for tr in 0..<tracks.count {
            let below = p
            for k in tracks[tr].indices {
                let inst = tracks[tr][k], w = inst.weight, clip = inst.clip
                var sample = ClipSample(clip, at: inst.t)
                for n in sample.channels.indices where sample.channels[n].0 == .rootX { sample.channels[n].1 += inst.anchorX }
                if clip.mode == .additive {
                    for (c, v) in sample.channels { p[c] += v * w * clip.mask[c.bone.rawValue] }
                } else {
                    var full = below
                    for (c, v) in sample.channels { full[c] = RigMath.lerp(below[c], v, clip.mask[c.bone.rawValue]) }
                    for c in ClipChannel.allCases { p[c] = RigMath.lerp(p[c], full[c], w) }
                    for b in ClipBone.allCases where clip.maskListed[b.rawValue] {
                        own[b.rawValue] = 1 - (1 - own[b.rawValue]) * (1 - w * clip.mask[b.rawValue])
                    }
                }
                for e in ClipEffector.allCases {
                    guard let s = sample.targets[e.rawValue] else { continue }
                    effects.append(Effect(effector: e, target: s, track: tr, instance: k, weight: s.weight * w))
                }
                if w >= 0.5 {
                    for (part, value) in sample.swaps { if let value { swaps[part] = value } }
                    if let o = sample.order { order = o }
                }
                // Activation edges: an unkeyed target channel is captured afresh each time its weight rises from zero.
                for e in ClipEffector.allCases where (sample.targets[e.rawValue]?.weight ?? 1) <= 0 { tracks[tr][k].captures[e.rawValue] = nil }
            }
        }
        // Follow-through of what the clips move (the walk and stand bring their own): forearm and hand trail, the head lags.
        if parameters.secondary {
            for i in 0...1 {
                let a = own[ClipBone.uarm(i).rawValue], ownHand = own[ClipBone.hand(i).rawValue]
                p[.farm(i)] += a * followThrough.farm[i].x
                p[.hand(i)] += (ownHand != 0 ? ownHand : a) * followThrough.hand[i].x
            }
            p[.head] += own[ClipBone.head.rawValue] * followThrough.head.x
        }
        // Breathing: the chest lifts and opens, the shoulders rise, the head keeps its gaze; less while walking.
        if options.breathing {
            let b = (Self.breathCurve(breathPhase) - 0.5) * (1 - (1 - Tuning.breathWalking) * loco.walkShare)
            p[.chest] += Tuning.breathChest * b
            p[.shoulder0Y] += Tuning.breathShoulder * b
            p[.shoulder1Y] += Tuning.breathShoulder * b
            p[.head] += Tuning.breathHead * b
        }
        let targeting = ClipTargeting(kinematics: kinematics, seat: seat)
        // Hip targets move the hip before FK.
        for f in effects where f.effector == .hip && f.weight > 0 {
            guard let tg = target(f, targeting, p, nil) else { continue }
            let q = targeting.world(tg.origin, tg.x, tg.y)
            p[.hipX] = RigMath.lerp(p[.hipX], q.x - p[.rootX], f.weight)
            p[.hipY] = RigMath.lerp(p[.hipY], q.y - kinematics.groundY(p[.rootX]) - p[.rootY], f.weight)
        }
        var j = kinematics.joints(p)
        for i in 0...1 {
            j.arms[i].bow = RigMath.lerp(loco.bow[i], parameters.secondary ? followThrough.bow[i].x : 0, own[ClipBone.uarm(i).rawValue])
        }
        // Feet: the transition's pins and steps (standing: the stand's planted feet, unless a clip takes the legs), then the
        // clips' targets; then the hands.
        let feet = locomotion == .stand ? Self.pins(standJoints, own: own, kinematics) : loco.feet
        for f in feet {
            let foot = ClipKinematics.foot(FootContact(x: f.x, y: kinematics.groundY(f.x) + f.lift, roll: f.roll), support: slope)
            ClipKinematics.leg(&j, f.side, to: foot, weight: f.weight, soft: Tuning.legSoft)
        }
        for f in effects where f.effector.isFoot && f.weight > 0 {
            guard let tg = target(f, targeting, p, j) else { continue }
            let q = targeting.world(tg.origin, tg.x, tg.y)
            let foot = ClipKinematics.foot(FootContact(x: q.x, y: q.y, roll: tg.roll), support: targeting.supportAngle(f.target.space))
            ClipKinematics.leg(&j, f.effector.side, to: foot, weight: f.weight, soft: Tuning.legSoft)
        }
        for f in effects where f.effector.isHand && f.weight > 0 {
            guard let tg = target(f, targeting, p, j) else { continue }
            ClipKinematics.arm(&j, f.effector.side, to: targeting.world(tg.origin, tg.x, tg.y), weight: f.weight, soft: Tuning.armSoft)
        }
        // Swaps: the blink, unless a clip shows its own eyes.
        if let eyes = blinkEyes, swaps[.features] == nil {
            swaps[.features] = eyes
            if swaps[.eyeHighlight] == nil { swaps[.eyeHighlight] = eyes == "eyesHalf" ? "eyesHalf" : FigureClip.hidden }
        }
        j.phase = locomotion == .stand ? 0 : walkJoints.phase
        return Frame(pose: p, joints: j, swaps: swaps, order: order, walkShare: loco.walkShare)
    }

    /// The target of an effect in its space, capturing its unkeyed channels when its activation starts.
    private mutating func target(_ f: Effect, _ targeting: ClipTargeting, _ p: ChannelPose, _ j: LabJoints?) -> ClipTargeting.Target? {
        let s = f.target, e = f.effector
        guard let origin = targeting.origin(s.space, anchorX: tracks[f.track][f.instance].anchorX, pose: p, joints: j) else { return nil }
        if ClipTargeting.needsCapture(e, s) && tracks[f.track][f.instance].captures[e.rawValue] == nil {
            tracks[f.track][f.instance].captures[e.rawValue] = targeting.capture(e, s.space, origin, pose: p, joints: j)
        }
        let cap = tracks[f.track][f.instance].captures[e.rawValue]
        return ClipTargeting.Target(origin: origin, x: s.x ?? cap!.x, y: s.y ?? cap!.y, roll: e.hasRoll ? (s.roll ?? cap!.roll) : 0)
    }

    /// The stand's feet stay where they are while a clip moves the hip over them; a clip that owns a thigh or shin frees that
    /// foot.
    static func pins(_ stand: LabJoints, own: [Double], _ k: ClipKinematics) -> [FootTarget] {
        (0...1).compactMap { i in
            let c = ClipKinematics.contact(stand.legs[i], support: k.slope)
            let w = 1 - max(own[ClipBone.thigh(i).rawValue], own[ClipBone.shin(i).rawValue])
            return w > 0 ? FootTarget(side: i, x: c.x, lift: c.y - k.groundY(c.x), roll: c.roll, weight: w) : nil
        }
    }

    /// Secondary motion on the final pose: the follow-through springs read its velocities, then the hair and the scarf.
    private mutating func secondary(_ frame: inout Frame) {
        let j = frame.joints
        let reading = FollowThrough.Reading(
            upper: j.arms.map { ClipKinematics.angleDown($0.shoulder, $0.elbow) },
            fore: j.arms.map { ClipKinematics.angleDown($0.elbow, $0.wrist) },
            chest: ClipKinematics.angleUp(j.spineMid, j.neck), head: j.headAngle, neckY: j.neck.y, headY: j.head.y
        )
        var cur = reading
        let dt = Self.dt
        if let prev = followThrough.previous, parameters.secondary {
            func rate(_ a: Double, _ b: Double) -> Double { ClipKinematics.wrap(a - b) / dt }
            for i in 0...1 {
                let w0 = rate(cur.upper[i], prev.upper[i]), w1 = rate(cur.fore[i], prev.fore[i])
                followThrough.farm[i].step(to: max(-12, min(12, -0.05 * w0)), frequency: 2.5, damping: 0.55, dt: dt)
                followThrough.hand[i].step(to: max(-22, min(22, -0.07 * w1)), frequency: 3, damping: 0.45, dt: dt)
                followThrough.bow[i].step(to: max(-0.06, min(0.06, -0.0005 * w0)), frequency: 3, damping: 0.6, dt: dt)
            }
            let vN = (cur.neckY - prev.neckY) / dt, aN = prev.neckVelocity.map { (vN - $0) / dt } ?? 0
            let vH = (cur.headY - prev.headY) / dt, aH = prev.headVelocity.map { (vH - $0) / dt } ?? 0
            cur.neckVelocity = vN
            cur.headVelocity = vH
            // The head nods with the neck's vertical acceleration (heavier as a descent is braked) and lags the chest's turn;
            // the hair's tips lag the head.
            followThrough.head.step(to: max(-6, min(6, 0.3 * aN - 0.03 * rate(cur.chest, prev.chest))), frequency: 2.5, damping: 0.5, dt: dt)
            followThrough.hair.step(to: max(-6, min(6, 0.2 * aH + 0.025 * rate(cur.head, prev.head))), frequency: 2.2, damping: 0.3, dt: dt)
        }
        followThrough.previous = cur
        frame.hairRotation = parameters.secondary ? followThrough.hair.x : 0
        scarf.hang(&frame.joints, dt: dt, live: parameters.secondary, t: time)
    }
}
