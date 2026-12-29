import Foundation

/// Plays action clips (`FigureClip`, clips/FORMAT.md versions 1 to 5) over the walk and the stand: sit down, sit idle, stand
/// up, scratch the head, stretch, kick a stone, step forward or back. A port of the parts lab's `createActionPlayer`
/// (`lab/rig.js`, rig v2), matching it within 0.01 px.
///
/// Each 1/240 s step, in the lab's order: the clock, breathing and the blink schedule; pending requests (a clip that needs the
/// stand stops the walk on the next foot plant first); the locomotion (the walk, the stand, or a foot-plant transition between
/// them); the clips' time, events, loops, fades and chains; then the pose: the locomotion as channels, the tracks (`body`, then
/// `gesture`) layered over it, follow-through on what the clips move, breathing, the IK targets after the forward kinematics
/// (hip, then feet, then hands and the look-at), and the secondary motion on the final pose (follow-through springs, hair,
/// hair tufts, scarf), with the per-bone spring settings of the player and of the clips playing.
///
/// Time and determinism: as `FigureRig`, it integrates whole steps up to `advance(to:)`'s time and `pose()` interpolates the
/// skeleton between the last two steps; `update(by:)` is the lab's `update(dt)` (round(dt × 240) steps, at least one). Nothing
/// reads a clock or a system random source: blinks, breaths and weighted exits come from the lab's seeded mulberry32 (the same
/// numbers, in the same order), so the same clips, seed and calls give the same poses, bit for bit. A gap over `maxCatchUp`
/// (the app was away) is not simulated: the player carries on from where it was.
///
/// Inputs a caller could get wrong are refused or held in range, as `main`'s first port of the player did (merged into this
/// one on 31 October 2026, `claude/animation-main`): a slope that is not finite or is 89° or steeper reads as level, a gait
/// that would divide by zero walks with the default set's values (`WalkParameters.walkable`), positions, phases and fades
/// that are not finite read as 0, a seat with a negative height or no depth is ignored, and a time the step count cannot
/// hold is ignored.
///
/// ```swift
/// var player = FigureActionPlayer(parameters: WalkParameters())   // standing at x = 0, the bundled clips
/// player.placeWalking()                                           // or walking, at once
/// player.play(clip: "sit_down")                                   // stops on the next foot plant, sits, then sits idle
/// let events = player.advance(to: seconds)
/// let pose = player.pose()                                        // figure space: origin on the ground under the root
/// player.release()                                                // ends sit_idle's loop: stand up
/// player.startWalking()                                           // one step into the walk once the clips are done
/// ```
///
/// Figure space here has its origin on the ground under the root (the figure's ground point, FORMAT.md's `root`), which
/// while walking is the hip, as in `FigureRig` (`FigureOrigin`, the rule every pose source follows). `distance` is where the
/// root is from where the player started, so a scene keeps the feet planted by placing the figure there. Widgets and Reduce
/// Motion take a clip's still without the clock: `still(of:at:)`.
public struct FigureActionPlayer: Sendable {
    /// Simulation steps per second.
    public static let stepRate = 240.0
    /// The longest stretch (s) that is simulated; the rest of a longer gap is skipped.
    public static let maxCatchUp = 2.0
    /// PSD px per lab unit: positions given to the player (`placeWalking(at:)`, `placeStanding(at:)`, `seat`) are in lab units,
    /// those it gives (`distance`, `joints()`, `pose()`) in PSD px.
    public static let pixelsPerUnit = RigSkeleton.unit

    /// The automatic motion that can be switched off (the lab player's `breathing` and `blinks`), and (rig v2) the player's
    /// spring settings over the defaults (the lab's `springs` option). Follow-through and the scarf follow
    /// `WalkParameters.secondary`. `gapFades` (the lab's option of the same name, on by default): a clip's fades are sized by
    /// the pose gap they cover (FORMAT.md, "Player", "Fades from the gap"); off, every fade is the clip's own. `c2Weights` (the
    /// lab's, off by default): IK weights and foot locks ramp with the quintic smoother where a ramp leaves and arrives flat.
    /// `idle` (the lab's, 0 by default: off): the layered idle's amplitude, small sines with unrelated periods on the head, the
    /// chest, the neck and the hip, less while walking (FORMAT.md, "Player"). `blinkShape` (the lab's): how a blink closes and
    /// opens. `breath` (the lab's, 1 by default): the breath's depth, a factor on the chest's, the shoulders' and the head's
    /// breathing. `breeze` (the lab's, 0 by default: off): a light breeze's strength, a slowly varying gust (`Automatic.gust`) that
    /// lifts the scarf's tail back and waves it, and lifts the hair's tips (FORMAT.md, "Player"; Home's standing holds play with
    /// both, `FigureActionStage.standingBreath` and `standingBreeze`). `blinkProfile` (the lab's, `.normal` by default): the blink
    /// profile the player starts with; unlike the other options it can change on a live player (`setBlinkProfile(_:)`).
    public struct Options: Sendable, Equatable {
        public var breathing: Bool
        public var blinks: Bool
        public var springs: [FigureClip.SpringName: [FigureClip.SpringField: Double]]
        public var gapFades: Bool
        public var c2Weights: Bool
        public var idle: Double
        public var blinkShape: BlinkShape
        public var breath: Double
        public var breeze: Double
        public var blinkProfile: BlinkProfile

        public init(breathing: Bool = true, blinks: Bool = true, springs: [FigureClip.SpringName: [FigureClip.SpringField: Double]] = [:],
                    gapFades: Bool = true, c2Weights: Bool = false, idle: Double = 0, blinkShape: BlinkShape = .even,
                    breath: Double = 1, breeze: Double = 0, blinkProfile: BlinkProfile = .normal) {
            self.breathing = breathing
            self.blinks = blinks
            self.springs = springs
            self.gapFades = gapFades
            self.c2Weights = c2Weights
            self.idle = idle.isFinite ? max(0, idle) : 0
            self.blinkShape = blinkShape
            self.breath = breath.isFinite ? max(0, breath) : 1
            self.breeze = breeze.isFinite ? max(0, breeze) : 0
            self.blinkProfile = blinkProfile
        }
    }

    /// How heavy the blinks are (the lab's `blinkProfile`; the action pruning, 14 November 2026: a tired body's blinks).
    public enum BlinkProfile: String, Sendable, Equatable, CaseIterable {
        /// The blinks as `Options.blinkShape` makes them (the default).
        case normal
        /// A tired body's: each blink 2.4 times the drawn length (0.24–0.36 s), closing fast and opening slowly (half closed for
        /// its first 15 %, closed to 55 %, half for the rest), and now and then (three blinks in ten, from a generator of its own)
        /// the lid held half closed for 0.6–1.2 s before it opens (`PlayerTuning.heavyBlink…`). The blinks come on the same draws, so
        /// they start at the same times until the first longer one has passed. Only a body with painted half and closed lids shows
        /// it (the reference figure; the other bodies' lids are stand-ins of the open eye until the illustrator's paint arrives).
        case heavy
    }

    /// How a blink closes and opens (the lab's `blinkShape`).
    public enum BlinkShape: String, Sendable, Equatable {
        /// Half closed, closed, half closed over 30, 40 and 30 % of 0.10–0.15 s (the default).
        case even
        /// Closing fast, opening slowly (as people blink): 20, 30 and 50 % of 0.16–0.24 s.
        case asymmetric
    }

    /// What the legs are doing.
    public enum Locomotion: String, Sendable, Equatable {
        case standing
        case walking
        /// Stopping on a foot plant: the planted foot stays, the other steps up, the hip brakes.
        case stopping
        /// Starting with one step that hands over to the walk at its heel strike.
        case starting
    }

    /// Something that happened during `advance(to:)`.
    public struct Event: Sendable, Equatable {
        /// The animation time of the step it happened in.
        public var time: Double
        /// A clip's own event (`footPlant`, `loopStart`, `canInterrupt`, `contact`, `x…`), or the player's: `clipStart`,
        /// `clipEnd` (`data.cut` when cut short), `loopStart`, `footPlant` (the walk's, `data.foot`), `stopped`, `walking`.
        public var name: String
        /// The clip's name, "walk" or "locomotion".
        public var source: String
        public var data: FigureClip.Value?

        public init(time: Double, name: String, source: String, data: FigureClip.Value? = nil) {
            self.time = time
            self.name = name
            self.source = source
            self.data = data
        }
    }

    /// A clip on a track.
    public struct Playing: Sendable, Equatable {
        public var track: FigureClip.Track
        public var clip: String
        /// The clip's own time (s).
        public var time: Double
        /// Its weight now (fades), 0…1.
        public var weight: Double
        /// Held in its loop until `release`.
        public var held: Bool
    }

    /// The head's look-at now (version 2, `ik.look`).
    public struct Look: Sendable, Equatable {
        /// The point looked at, in world PSD px (x along the level from where the player started, y down).
        public var x: Double
        public var y: Double
        /// The weight it took: lower for a target behind the face.
        public var weight: Double
        /// The elevation (degrees, + higher) the head could not reach.
        public var error: Double
        /// The eyes it asks for: "up" past the head's range, or nil.
        public var eyes: String?
    }

    /// The walk: body, spirit, gait, flex, secondary motion and the slope (`loopSeconds` does not apply).
    public internal(set) var parameters: WalkParameters {
        unsafeAddress { boxedParameters.address }
        unsafeMutableAddress { boxedParameters.uniqueAddress }
    }
    public let seed: UInt32
    public var options: Options { fixed.options }
    /// The blink profile now: `Options.blinkProfile` until `setBlinkProfile(_:)` changes it (and `reset()` keeps it).
    public var blinkProfile: BlinkProfile { auto.blinkProfile }
    /// The clips `play(clip:)` and clips' `next` can name.
    public internal(set) var library: FigureClipLibrary
    /// The animation time of the current pose (s).
    public internal(set) var time: Double
    /// The strip tolerance (PSD px), as `FigureRig`'s.
    public let stripTolerance: Double
    /// The body it plays (the reference by default): every clip is written for the reference and retargeted onto another body
    /// (`ClipRetarget`, nil for the reference), whose contacts it keeps.
    public let body: FigureBody
    var retarget: ClipRetarget? { fixed.retarget }

    let startTime: Double
    /// Steps since `startTime`, including those a long gap skipped; `current` is the frame after them, `previous` the one before.
    var steps = 0
    var previous: PlayerFrame {
        unsafeAddress { boxedPrevious.address }
        unsafeMutableAddress { boxedPrevious.uniqueAddress }
    }
    var current: PlayerFrame {
        unsafeAddress { boxedCurrent.address }
        unsafeMutableAddress { boxedCurrent.uniqueAddress }
    }
    var layout: StripLayout { fixed.layout }

    // The simulation (the lab player's closure state).
    var clock = 0.0
    var tangent: Double
    var seatPlace: FigureClip.Seat?
    /// The seat set from outside (the lab's `userSeat`): `reset()` goes back to it.
    var userSeat: FigureClip.Seat?
    var loco: Loco {
        unsafeAddress { boxedLoco.address }
        unsafeMutableAddress { boxedLoco.uniqueAddress }
    }
    var playable: [String: PlayableClip] = [:]
    var tracks: [[Instance]] = [[], []]
    var queue: [Request] = []
    var lastPose: ChannelPose?
    /// The last step's joints (the lab's `frame.J`): nil before the first step and after a placement or `reset`. Version 3
    /// reads which foot is in front from it.
    var lastJoints: LabJoints? {
        unsafeAddress { boxedLastJoints.address }
        unsafeMutableAddress { boxedLastJoints.uniqueAddress }
    }
    var auto: Automatic {
        unsafeAddress { boxedAuto.address }
        unsafeMutableAddress { boxedAuto.uniqueAddress }
    }
    /// The spring settings without clips: the defaults and `options.springs`.
    let springBase: SpringTable
    /// The still stand's channels, the reference of `layer.reference: stand` (computed once, as the lab does).
    var standReference: ChannelPose?
    /// Events raised between steps (`cut`), returned with the next `advance`.
    var pendingEvents: [Event] = []
    /// The stills the gap fades measure against (the lab's `stillOf`), by clip name, time, front and slope.
    var stillCache: [String: (joints: LabJoints, rootX: Double)] = [:]
    /// Where the older man's stick is set for the seat on the ground, by slope (`seatTipOffset`).
    var seatTipCache: [Double: Double] = [:]

    // MARK: Kept small inline

    // Unoptimized builds copy the whole player into a stack temporary at every call on it, dozens of times in one frame of
    // the player's own steps or of a still's evaluation (`StillEvaluation`). At 1,120 bytes inline the player overflowed a
    // 512 KB worker stack on the Mac (12 November 2026, SIGBUS in a focus-end stretch; 4,408 bytes overflowed it on 8 November).
    // So its largest members live on the heap: the walk's parameters, the two frames, the locomotion, the last step's joints and
    // the automatic state each in a copy-on-write box (`CopyOnWriteBox`), read and written in place through the properties
    // above (a property wrapper's own accessors copied the whole value at every read), and what never changes after `init`
    // shared by reference (`Fixed`). Every value is as before (`SmallStackTests.smallValues` keeps the size in check).
    private var boxedParameters: CopyOnWriteBox<WalkParameters>
    private var boxedPrevious: CopyOnWriteBox<PlayerFrame>
    private var boxedCurrent: CopyOnWriteBox<PlayerFrame>
    private var boxedLoco: CopyOnWriteBox<Loco>
    private var boxedLastJoints = CopyOnWriteBox<LabJoints?>(wrappedValue: nil)
    private var boxedAuto: CopyOnWriteBox<Automatic>
    private let fixed: Fixed

    /// The options, the retargeting and the strip layout: set once, held by reference.
    final class Fixed: Sendable {
        let options: Options
        let retarget: ClipRetarget?
        let layout: StripLayout

        init(options: Options, retarget: ClipRetarget?, layout: StripLayout) {
            self.options = options
            self.retarget = retarget
            self.layout = layout
        }
    }

    static let dt = 1 / stepRate
    private static let defaultLayout = StripLayout(tolerance: FigureRig.defaultStripTolerance, hairBends: true)

    /// A player standing at x = 0 (its near foot in front) at animation time `time`, with `clips` (default: the bundled
    /// ones). `seed` drives the blinks, the breaths and the weighted exits.
    ///
    /// `body`: the body it plays (another body's clips are retargeted onto it as they are added, and play at its tempo).
    public init(
        parameters: WalkParameters = WalkParameters(), clips: FigureClipLibrary = .bundled, seed: UInt32 = 1,
        options: Options = Options(), stripTolerance: Double = FigureRig.defaultStripTolerance, time: Double = 0,
        body: FigureBody = .reference
    ) {
        self.init(parameters: parameters, clips: clips, seed: seed, options: options, stripTolerance: stripTolerance, time: time,
                  body: body, clipsOnBody: false)
    }

    /// `clipsOnBody`: the clips are already on the body (a still of a clip the player has retargeted), so they are not again.
    /// `keepsCorners`: false for a still's player, which cuts one frame (`StripLayout.keepsCorners`).
    init(
        parameters: WalkParameters, clips: FigureClipLibrary, seed: UInt32 = 1, options: Options, stripTolerance: Double,
        time: Double = 0, body: FigureBody, clipsOnBody: Bool, keepsCorners: Bool = true
    ) {
        var walk = parameters.walkable
        walk.loopSeconds = nil
        walk.arms = .round2   // the lab's player walks with the round-2 arm swing
        if !walk.slopeDegrees.isFinite || abs(walk.slopeDegrees) >= 89 { walk.slopeDegrees = 0 }
        boxedParameters = CopyOnWriteBox(wrappedValue: walk)
        self.seed = seed
        library = clips
        self.time = time
        startTime = time
        self.stripTolerance = max(0.25, stripTolerance)
        self.body = body
        let tolerance: Double = max(0.25, stripTolerance)
        fixed = Fixed(
            options: options, retarget: body.isReference ? nil : ClipRetarget(body: body.skeleton, parameters: walk),
            layout: tolerance == FigureRig.defaultStripTolerance && body.isReference && keepsCorners
                ? Self.defaultLayout : StripLayout(tolerance: tolerance, hairBends: true, keepsCorners: keepsCorners, body: body)
        )
        tangent = tan(walk.slopeDegrees * RigMath.degree)
        // Each boxed value is made in the box's own frame (`making:`), not in this one, which stays on the stack while the
        // player places itself (`placeStanding()`: a whole step).
        boxedLoco = CopyOnWriteBox(making: Loco(slope: walk.slopeDegrees))
        boxedAuto = CopyOnWriteBox(making: Automatic(seed: seed, blinkProfile: options.blinkProfile))
        springBase = SpringTable.base(options.springs)
        boxedPrevious = CopyOnWriteBox(making: PlayerFrame.empty)
        boxedCurrent = CopyOnWriteBox(making: PlayerFrame.empty)
        for clip in clips.clips.values { playable[clip.name] = PlayableClip(clipsOnBody ? clip : onBody(clip)) }
        placeStanding()
    }

    // MARK: - Commands

    /// Puts the figure in the stand at once, at `x` (lab units along the level), `front` (0 near, 1 far) foot ahead. Clips
    /// keep playing.
    public mutating func placeStanding(at x: Double = 0, front: Int = 0) {
        startStanding(x: x.isFinite ? x : 0, front: front == 0 ? 0 : 1)
        lastJoints = nil
        peek()
    }

    /// Puts the figure in the walk at once, its hip at `x`, at gait `phase` (0: the near heel strikes). Clips keep playing.
    public mutating func placeWalking(at x: Double = 0, phase: Double = 0) {
        startWalking(x: x.isFinite ? x : 0, phase: phase.isFinite ? phase - phase.rounded(.down) : 0)
        lastJoints = nil
        peek()
    }

    /// Stops the walk at its next foot plant (the lab's `stop()`). Only while walking.
    public mutating func stopWalking() {
        if loco.mode == .walk { loco.stopRequested = true }
    }

    /// Starts walking with one step (the lab's `walk()`), once the stand is reached and no clip is playing or waiting.
    public mutating func startWalking() {
        loco.walkRequested = true
    }

    /// Queues the clip named `name`, crossfading in over `fade` seconds (default: its own `fadeIn`). It starts when its entry
    /// allows (a clip that needs the stand first stops the walk) and its track's current clip may be interrupted. When it
    /// starts, it fades out the clips on the tracks in `cut` other than its own over its fade (rig v2: a body clip that must
    /// end a gesture; all tracks: every other one). Returns false, and does nothing, when the library has no such clip.
    @discardableResult
    public mutating func play(clip name: String, fade: Double? = nil, cut: [FigureClip.Track] = []) -> Bool {
        guard playable[name] != nil else { return false }
        queue.append(Request(name: name, fade: Self.fade(fade), cut: cut))
        return true
    }

    /// Adds `clip` to the library (replacing one of the same name) and queues it.
    @discardableResult
    public mutating func play(clip: FigureClip, fade: Double? = nil, cut: [FigureClip.Track] = []) -> Bool {
        library.add(clip)
        playable[clip.name] = PlayableClip(onBody(clip))
        stillCache = stillCache.filter { !$0.key.hasPrefix(clip.name + "|") }
        return play(clip: clip.name, fade: fade, cut: cut)
    }

    /// Ends the hold of the clip on top of `track`, if it is held in its loop: a loop that spans the whole clip leaves at once
    /// (to its `next`, or fading out); an inner loop plays on to the end. As in the lab, the `clipEnd` of a clip that leaves
    /// at once is not reported.
    public mutating func release(track: FigureClip.Track = .body) {
        let tr = track == .body ? 0 : 1
        guard let top = tracks[tr].last, top.held else { return }
        tracks[tr][tracks[tr].count - 1].held = false
        var dropped: [Event] = []
        if let loop = top.clip.clip.loop, loop.end >= top.clip.clip.duration - 1e-9, !top.exiting { beginExit(track: tr, &dropped) }
    }

    /// Rig v2: fades out the clips on `track` now (over `fade` seconds, default each clip's `fadeOut`), even one that does not
    /// loop or has not reached its `canInterrupt`; its `next` does not start (the lab's `cut`). The `clipEnd` events (with
    /// `data.cut`) come with the next `advance`.
    public mutating func cut(track: FigureClip.Track = .body, fade: Double? = nil) {
        var events: [Event] = []
        cutTrack(track == .body ? 0 : 1, fade: Self.fade(fade), &events)
        pendingEvents += events
    }

    /// `clip` on the player's body: retargeted onto another body (`ClipRetarget.clip`), as written on the reference.
    func onBody(_ clip: FigureClip) -> FigureClip { retarget.map { $0.clip(clip) } ?? clip }

    /// A fade given by a caller: at least 0, and 0 when it is not finite.
    static func fade(_ fade: Double?) -> Double? { fade.map { $0.isFinite ? max(0, $0) : 0 } }

    /// Rig v2: back to the state the player was made in (the lab's `reset`): no clips playing or queued, the clock, the
    /// generators and the springs restarted, the seat set from outside, standing at x = 0; it keeps its clips, options, slope,
    /// blink profile and the animation time. Place the figure next as wanted.
    public mutating func reset() {
        clock = 0
        seatPlace = userSeat
        lastPose = nil
        pendingEvents = []
        loco = Loco(slope: parameters.slopeDegrees)
        tracks = [[], []]
        queue = []
        auto = Automatic(seed: seed, blinkProfile: auto.blinkProfile)
        placeStanding()
    }

    /// The seat in the scene (lab units: the front top corner's x along the level, its height, its depth). A clip with seat
    /// targets that starts without one places its own (`stageSeat`, relative to where it starts), and it stays until set. A
    /// seat that is not finite, has a negative height or no depth is ignored.
    public var seat: FigureClip.Seat? {
        get { seatPlace }
        set {
            if let s = newValue, !Self.isValid(s) { return }
            seatPlace = newValue
            userSeat = newValue
        }
    }

    static func isValid(_ s: FigureClip.Seat) -> Bool {
        s.x.isFinite && s.height.isFinite && s.depth.isFinite && s.height >= 0 && s.depth > 0
    }

    /// Changes the blink profile on the live player (the lab's `setBlinkProfile`): the next blink to start takes it, a blink under
    /// way ends as it began. Deterministic as the blinks are: the same calls at the same times give the same eyes.
    public mutating func setBlinkProfile(_ profile: BlinkProfile) {
        auto.blinkProfile = profile
    }

    /// The ground's slope (degrees), at once for the walk, the stand and the clips (the lab's `setSlope`).
    public var slopeDegrees: Double { parameters.slopeDegrees }

    /// A slope that is not finite, or 89° or steeper either way, is ignored.
    public mutating func setSlope(_ degrees: Double) {
        guard degrees.isFinite, abs(degrees) < 89 else { return }
        parameters.slopeDegrees = degrees
        tangent = tan(degrees * RigMath.degree)
        loco.walk.slopeShown = degrees
        loco.stand.slopeShown = degrees
    }

    // MARK: - Time

    /// Moves the animation to `time` (s), simulating the steps since the last time, and returns what happened. An earlier
    /// time is ignored, and so is one the step count cannot hold (some 600 million years after the start).
    @discardableResult
    public mutating func advance(to time: Double) -> [Event] {
        guard time.isFinite, time > self.time else { return [] }
        var target = (time - startTime) * Self.stepRate
        if abs(target - target.rounded()) < 1e-6 { target = target.rounded() }
        guard target.isFinite, target < Self.maxSteps else { return [] }
        self.time = time
        let needed = Int(target.rounded(.up))
        let catchUp = Int(Self.maxCatchUp * Self.stepRate)
        if needed - steps > catchUp { steps = needed - catchUp }
        var events = pendingEvents
        pendingEvents = []
        while steps < needed {
            steps += 1
            previous = current
            substep(&events)
        }
        return events
    }

    /// Advances `seconds` in round(seconds × 240) whole steps, at least one (the lab's `update(dt)`), and returns what
    /// happened; the pose is then the last step's. At most `maxCatchUp` seconds are simulated in one call.
    @discardableResult
    public mutating func update(by seconds: Double) -> [Event] {
        let wanted = seconds.isFinite ? (seconds * Self.stepRate).rounded(.toNearestOrAwayFromZero) : 1
        let n = Int(min(max(1, wanted), Self.maxCatchUp * Self.stepRate))
        guard Double(steps) + Double(n) < Self.maxSteps else { return [] }
        var events = pendingEvents
        pendingEvents = []
        for _ in 0..<n {
            steps += 1
            previous = current
            substep(&events)
        }
        time = stepTime
        return events
    }

    /// The most steps the player counts (2⁶², well inside `Int`), as `FigureRig`.
    static let maxSteps = Double(1 << 62)

    /// One step of the lab's player (`substep`).
    mutating func substep(_ events: inout [Event]) {
        clock += Self.dt
        stepAutomatic()
        processQueue(&events)
        stepLocomotion(&events)
        stepActions(&events)
        var frame = compose()
        secondary(&frame)
        lastPose = frame.channels
        lastJoints = frame.joints
        current = frame
    }

    /// After a placement: the pose there, from a copy, so the simulation's state is as the lab leaves it (no frame yet).
    mutating func peek() {
        var copy = self
        var frame = copy.compose()
        copy.secondary(&frame)
        current = frame
        previous = frame
    }

    /// The event-time of the step being simulated.
    var stepTime: Double { startTime + Double(steps) / Self.stepRate }

    // MARK: - Output

    /// The figure now in the first PSD's 20 parts: every part once, back to front (a clip's draw order applied), each with its
    /// attachment.
    public func pose() -> FigurePose {
        Self.pose(interpolated(), flex: parameters.flex, layout: layout, skeleton: skeleton)
    }

    /// A frame drawn in the first PSD's parts: skinned and cut by `layout`, each part with its attachment, in the frame's draw
    /// order. `pose()`, `pose(handingOverTo:weight:)`, `pose(layout:)` and the stills share it. A body drawn in its own slots is
    /// drawn in them (`PartPose.image`), each slot's attachment's image, in the frame's draw order.
    static func pose(_ frame: PlayerFrame, flex: Double, layout: StripLayout, skeleton: RigSkeleton) -> FigurePose {
        let skin = FigureSkin(joints: frame.joints, flex: flex, hairRotation: frame.hairRotation, tuftRotation: frame.tuftRotation,
                              skeleton: skeleton)
        if layout.drawsSlots {
            return FigurePose(layout.slotPose(skin, attachments: frame.attachments(.slots), order: frame.drawOrder))
        }
        var pose = layout.pose(skin, deformation: FigureDeformation(frame.deform))
        let attachments = frame.attachments(.firstPSD)
        for k in pose.parts.indices { pose.parts[k].attachment = attachments[pose.parts[k].part.rawValue] }
        if let order = frame.drawOrder {
            let names = ArtSet.order(pose.parts.map(\.part.rawValue), order.moves)
            pose.parts = names.compactMap { name in pose.parts.first { $0.part.rawValue == name } }
        }
        return pose
    }

    /// The figure now in the step 2 slots (rig v2): the slots with art (the illustrator's step 2 parts, or stand-ins cut from
    /// the first PSD until they arrive), back to front with the clip's draw order applied, each with its attachment's image:
    /// the pelvis and the chest rigid with a blend across the waist, the shoulder cap turning with the chest and the arm, the
    /// eyes and mouth on the head.
    public func slotPose() -> FigureSlotPose {
        let frame = interpolated()
        let skin = FigureSkin(joints: frame.joints, flex: parameters.flex, hairRotation: frame.hairRotation, tuftRotation: frame.tuftRotation,
                              skeleton: skeleton)
        return layout.slotPose(skin, attachments: frame.attachments(.slots), order: frame.drawOrder)
    }

    /// The figure `weight` of the way from this player's pose to `rig`'s walk (0: the player's, 1: the rig's), joint by joint,
    /// each skeleton taken about its own figure-space origin: a walk that takes over from the player after an action blends in
    /// over a moment instead of cutting (SceneRendering's `RigPoseSource`, after the stretch at a focus session's end). Their
    /// bodies agree within a fraction of a pixel once the player walks; the scarf, the breath and the arms' follow-through are
    /// each simulated on their own (up to 20 px apart at the scarf's tip). The hair's and the tufts' turns fade out (the walk's
    /// hair is rigid); the attachments and the draw order are this frame's. A weight that is not finite counts as 1.
    public func pose(handingOverTo rig: FigureRig, weight: Double) -> FigurePose {
        let (frame, flex) = handOver(to: rig, weight: weight)
        return Self.pose(frame, flex: flex, layout: layout, skeleton: skeleton)
    }

    /// The frame and torso flex `pose(handingOverTo:weight:)` draws (and `meshFrame(handingOverTo:weight:mesh:)`).
    func handOver(to rig: FigureRig, weight: Double) -> (frame: PlayerFrame, flex: Double) {
        let w = weight.isFinite ? min(max(weight, 0), 1) : 1
        var frame = interpolated()
        frame.joints = LabJoints.interpolate(frame.joints.aboutOrigin, rig.skeleton().aboutOrigin, w)
        frame.hairRotation *= 1 - w
        frame.tuftRotation = Sides(frame.tuftRotation.near * (1 - w), frame.tuftRotation.far * (1 - w))
        // Version 5: a deformation fades out with the hand-over (the walk has none).
        frame.deform = frame.deform.map { $0.mapValues { $0.map { term in var term = term; term.weight *= 1 - w; return term } } }
        return (frame, RigMath.lerp(parameters.flex, rig.parameters.flex, w))
    }

    /// The skeleton's joints now, in figure space.
    public func joints() -> FigureJoints { FigureJoints(interpolated().joints) }

    /// Where the root is (PSD px along the horizontal) from where the player started: figure space's origin.
    public var distance: Double { interpolated().joints.originX * RigSkeleton.unit }

    /// The attachments by part now (part swaps and blinks) in the first PSD's names: a part's file name to an attachment name,
    /// "none" for hidden. A clip's step 2 slot swaps show through their aliases (`eye: half` as `features: eyesHalf`).
    public var attachments: [String: String] { current.attachments(.firstPSD) }

    /// The attachments by step 2 slot now (rig v2): a slot's name (`FigureSlot.rawValue`) to an attachment name, "none" for
    /// hidden; first-PSD swaps show through their aliases, the blink and the look-at's eyes as the `eye` slot's.
    public var slotAttachments: [String: String] { current.attachments(.slots) }

    /// The draw order now, or nil for the rig's order.
    public var drawOrder: FigureClip.DrawOrder? { current.drawOrder }

    /// The draw order's name now when it is a named arrangement (`FigureClip.Arrangement`'s raw value), or nil.
    public var arrangement: String? {
        if case .named(let a)? = current.drawOrder { a.rawValue } else { nil }
    }

    /// The hair's follow-through now, degrees counterclockwise about the crown.
    public var hairRotation: Double { interpolated().hairRotation }

    /// The hair tufts' follow-through now (back, front), degrees counterclockwise about their roots (drawn once the step 2
    /// tufts exist).
    public var tuftRotation: (back: Double, front: Double) {
        let t = interpolated().tuftRotation
        return (t.near, t.far)
    }

    /// The head's look-at now, or nil when no clip aims it.
    public var look: Look? {
        current.look.map { Look(x: $0.target.x * RigSkeleton.unit, y: -$0.target.y * RigSkeleton.unit, weight: $0.weight, error: $0.error, eyes: $0.eyes) }
    }

    /// How much of the pose is the walk (1 walking, 0 standing).
    public var walkShare: Double { current.walkShare }

    public var locomotion: Locomotion {
        switch loco.mode {
        case .stand: .standing
        case .walk: .walking
        case .toStand: .stopping
        case .toWalk: .starting
        }
    }

    /// Whether a clip is playing or waiting.
    public var isBusy: Bool { tracks.contains { !$0.isEmpty } || !queue.isEmpty }

    /// The clips on the tracks, `body` first, each track bottom to top.
    public var playing: [Playing] {
        (0..<2).flatMap { tr in
            tracks[tr].map {
                Playing(track: tr == 0 ? .body : .gesture, clip: $0.clip.clip.name, time: $0.t, weight: $0.weight, held: $0.held)
            }
        }
    }

    /// The frame now: the last step's, or between the last two steps.
    func interpolated() -> PlayerFrame {
        guard steps > 0 else { return current }
        var target = (time - startTime) * Self.stepRate
        if abs(target - target.rounded()) < 1e-6 { target = target.rounded() }
        let t = target - Double(steps - 1)
        if t >= 1 { return current }
        if t <= 0 { return previous }
        var frame = current
        frame.joints = LabJoints.interpolate(previous.joints, current.joints, t)
        frame.hairRotation = RigMath.lerp(previous.hairRotation, current.hairRotation, t)
        frame.tuftRotation = Sides(RigMath.lerp(previous.tuftRotation.near, current.tuftRotation.near, t),
                                   RigMath.lerp(previous.tuftRotation.far, current.tuftRotation.far, t))
        return frame
    }
}

/// One step's result.
struct PlayerFrame: Sendable {
    /// The final joints in lab space (world: x along the level from where the player started), the scarf hung, figure space's
    /// origin under the root.
    var joints: LabJoints
    var hairRotation: Double
    var tuftRotation: Sides<Double>
    /// The composed channels (the look-at's turn included, before the other IK): the next clip's anchor reads its root.
    var channels: ChannelPose
    /// The clips' swaps (their own names), the blink and the look-at: `attachments(_:)` names them for an art set.
    var swaps: SwapList
    var blink: String?
    var look: LookResult?
    var drawOrder: FigureClip.DrawOrder?
    var walkShare: Double
    /// The step's spring settings.
    var springs: SpringTable
    /// Version 5: the parts' deformations (by the clips' part or slot names), or nil while none weighs anything. The pose between
    /// two steps draws the later step's (a shape's weight moves under 1 % a step).
    var deform: [String: [DeformTerm]]? = nil

    /// The attachments in an art set's names (the lab's `swapsFor`, then the blink, then the look-at's eyes).
    func attachments(_ set: ArtSet) -> [String: String] {
        var out = set.names(swaps.pairs)
        set.addEyes(&out, blink: blink, lookEyes: look?.eyes)
        return out
    }

    static let empty = PlayerFrame(
        joints: ClipKinematics.reference.forward(ChannelPose(), tangent: 0), hairRotation: 0, tuftRotation: Sides(0, 0), channels: ChannelPose(),
        swaps: SwapList(), blink: nil, look: nil, drawOrder: nil, walkShare: 0, springs: .defaults
    )
}
