import Foundation

/// Plays action clips (`FigureClip`, clips/FORMAT.md version 1) over the walk and the stand: sit down, sit idle, stand up,
/// scratch the head, stretch. A port of the parts lab's `createActionPlayer` (`lab/rig.js`), matching it within 0.01 px.
///
/// Each 1/240 s step, in the lab's order: the clock, breathing and the blink schedule; pending requests (a clip that needs the
/// stand stops the walk on the next foot plant first); the locomotion (the walk, the stand, or a foot-plant transition between
/// them); the clips' time, events, loops, fades and chains; then the pose: the locomotion as channels, the tracks (`body`, then
/// `gesture`) layered over it, follow-through on what the clips move, breathing, the IK targets after the forward kinematics
/// (hip, then feet, then hands), and the secondary motion on the final pose (follow-through springs, hair, scarf).
///
/// Time and determinism: as `FigureRig`, it integrates whole steps up to `advance(to:)`'s time and `pose()` interpolates the
/// skeleton between the last two steps. Nothing reads a clock or a system random source: blinks and breaths come from the
/// lab's seeded mulberry32 (the same numbers, in the same order), so the same clips, seed and calls give the same poses, bit
/// for bit. A gap over `maxCatchUp` (the app was away) is not simulated: the player carries on from where it was.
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
/// while walking is the hip, as in `FigureRig`. `distance` is where the root is from where the player started, so a scene
/// keeps the feet planted by placing the figure there.
public struct FigureActionPlayer: Sendable {
    /// Simulation steps per second.
    public static let stepRate = 240.0
    /// The longest stretch (s) that is simulated; the rest of a longer gap is skipped.
    public static let maxCatchUp = 2.0

    /// The automatic motion that can be switched off (the lab player's `breathing` and `blinks`). Follow-through and the
    /// scarf follow `WalkParameters.secondary`.
    public struct Options: Sendable, Equatable {
        public var breathing: Bool
        public var blinks: Bool

        public init(breathing: Bool = true, blinks: Bool = true) {
            self.breathing = breathing
            self.blinks = blinks
        }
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
        /// `clipEnd`, `loopStart`, `footPlant` (the walk's, `data.foot`), `stopped`, `walking`.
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

    /// The walk: body, spirit, gait, flex, secondary motion and the slope (`loopSeconds` does not apply).
    public internal(set) var parameters: WalkParameters
    public let seed: UInt32
    public let options: Options
    /// The clips `play(clip:)` and clips' `next` can name.
    public internal(set) var library: FigureClipLibrary
    /// The animation time of the current pose (s).
    public internal(set) var time: Double
    /// The strip tolerance (PSD px), as `FigureRig`'s.
    public let stripTolerance: Double

    let startTime: Double
    /// Steps since `startTime`, including those a long gap skipped; `current` is the frame after them, `previous` the one before.
    var steps = 0
    var previous: PlayerFrame
    var current: PlayerFrame
    let layout: StripLayout

    // The simulation (the lab player's closure state).
    var clock = 0.0
    var tangent: Double
    var seatPlace: FigureClip.Seat?
    var loco: Loco
    var playable: [String: PlayableClip] = [:]
    var tracks: [[Instance]] = [[], []]
    var queue: [Request] = []
    var lastPose: ChannelPose?
    var auto: Automatic

    static let dt = 1 / stepRate
    private static let defaultLayout = StripLayout(tolerance: FigureRig.defaultStripTolerance, hairBends: true)

    /// A player standing at x = 0 (its near foot in front) at animation time `time`, with `clips` (default: the bundled
    /// ones). `seed` drives the blinks and the breaths.
    public init(
        parameters: WalkParameters = WalkParameters(), clips: FigureClipLibrary = .bundled, seed: UInt32 = 1,
        options: Options = Options(), stripTolerance: Double = FigureRig.defaultStripTolerance, time: Double = 0
    ) {
        var walk = parameters
        walk.loopSeconds = nil
        self.parameters = walk
        self.seed = seed
        self.options = options
        library = clips
        self.time = time
        startTime = time
        self.stripTolerance = max(0.25, stripTolerance)
        layout = self.stripTolerance == FigureRig.defaultStripTolerance
            ? Self.defaultLayout : StripLayout(tolerance: self.stripTolerance, hairBends: true)
        tangent = tan(walk.slopeDegrees * RigMath.degree)
        loco = Loco(slope: walk.slopeDegrees)
        auto = Automatic(seed: seed)
        let empty = PlayerFrame.empty
        previous = empty
        current = empty
        for clip in clips.clips.values { playable[clip.name] = PlayableClip(clip) }
        placeStanding()
    }

    // MARK: - Commands

    /// Puts the figure in the stand at once, at `x` (lab units along the level), `front` (0 near, 1 far) foot ahead. Clips
    /// keep playing.
    public mutating func placeStanding(at x: Double = 0, front: Int = 0) {
        startStanding(x: x, front: front == 0 ? 0 : 1)
        peek()
    }

    /// Puts the figure in the walk at once, its hip at `x`, at gait `phase` (0: the near heel strikes). Clips keep playing.
    public mutating func placeWalking(at x: Double = 0, phase: Double = 0) {
        startWalking(x: x, phase: phase)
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
    /// allows (a clip that needs the stand first stops the walk) and its track's current clip may be interrupted. Returns
    /// false, and does nothing, when the library has no such clip.
    @discardableResult
    public mutating func play(clip name: String, fade: Double? = nil) -> Bool {
        guard playable[name] != nil else { return false }
        queue.append(Request(name: name, fade: fade))
        return true
    }

    /// Adds `clip` to the library (replacing one of the same name) and queues it.
    @discardableResult
    public mutating func play(clip: FigureClip, fade: Double? = nil) -> Bool {
        library.add(clip)
        playable[clip.name] = PlayableClip(clip)
        return play(clip: clip.name, fade: fade)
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

    /// The seat in the scene (lab units: the front top corner's x along the level, its height, its depth). A clip with seat
    /// targets that starts without one places its own (`stageSeat`, relative to where it starts), and it stays.
    public var seat: FigureClip.Seat? {
        get { seatPlace }
        set { seatPlace = newValue }
    }

    /// The ground's slope (degrees), at once for the walk, the stand and the clips (the lab's `setSlope`).
    public var slopeDegrees: Double { parameters.slopeDegrees }

    public mutating func setSlope(_ degrees: Double) {
        guard degrees.isFinite else { return }
        parameters.slopeDegrees = degrees
        tangent = tan(degrees * RigMath.degree)
        loco.walk.slopeShown = degrees
        loco.stand.slopeShown = degrees
    }

    // MARK: - Time

    /// Moves the animation to `time` (s), simulating the steps since the last time, and returns what happened. An earlier
    /// time is ignored.
    @discardableResult
    public mutating func advance(to time: Double) -> [Event] {
        guard time.isFinite, time > self.time else { return [] }
        self.time = time
        var target = (time - startTime) * Self.stepRate
        if abs(target - target.rounded()) < 1e-6 { target = target.rounded() }
        let needed = Int(target.rounded(.up))
        let catchUp = Int(Self.maxCatchUp * Self.stepRate)
        if needed - steps > catchUp { steps = needed - catchUp }
        var events: [Event] = []
        while steps < needed {
            steps += 1
            previous = current
            substep(&events)
        }
        return events
    }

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

    /// The figure now: every part once, back to front (a clip's draw-order arrangement applied), each with its attachment.
    public func pose() -> FigurePose {
        let frame = interpolated()
        var pose = layout.pose(FigureSkin(joints: frame.joints, flex: parameters.flex, hairRotation: frame.hairRotation))
        for k in pose.parts.indices { pose.parts[k].attachment = frame.attachments[pose.parts[k].part.rawValue] }
        if let name = frame.arrangement, let arrangement = FigureClip.Arrangement(rawValue: name) {
            let moved = arrangement.moved
            var rest = pose.parts.filter { !moved.contains($0.part) }
            let at = (rest.firstIndex { $0.part == arrangement.after } ?? rest.count - 1) + 1
            rest.insert(contentsOf: moved.compactMap { part in pose.parts.first { $0.part == part } }, at: at)
            pose.parts = rest
        }
        return pose
    }

    /// The skeleton's joints now, in figure space.
    public func joints() -> FigureJoints { FigureJoints(interpolated().joints) }

    /// Where the root is (PSD px along the horizontal) from where the player started: figure space's origin.
    public var distance: Double { interpolated().joints.originX * RigSkeleton.unit }

    /// The attachments by slot now (part swaps and blinks): a part's file name to an attachment name, "none" for hidden.
    public var attachments: [String: String] { current.attachments }

    /// The draw-order arrangement now (`FigureClip.Arrangement`'s raw value), or nil for the rig's order.
    public var arrangement: String? { current.arrangement }

    /// The hair's follow-through now, degrees counterclockwise about the crown.
    public var hairRotation: Double { interpolated().hairRotation }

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
        let t = (time - startTime) * Self.stepRate - Double(steps - 1)
        if t >= 1 { return current }
        if t <= 0 { return previous }
        var frame = current
        frame.joints = LabJoints.interpolate(previous.joints, current.joints, t)
        frame.hairRotation = RigMath.lerp(previous.hairRotation, current.hairRotation, t)
        return frame
    }
}

/// One step's result.
struct PlayerFrame: Sendable {
    /// The final joints in lab space (world: x along the level from where the player started), the scarf hung, figure space's
    /// origin under the root.
    var joints: LabJoints
    var hairRotation: Double
    /// The composed channels (before IK): the next clip's anchor reads its root.
    var channels: ChannelPose
    var attachments: [String: String]
    var arrangement: String?
    var walkShare: Double

    static let empty = PlayerFrame(
        joints: ClipKinematics.forward(ChannelPose(), tangent: 0), hairRotation: 0, channels: ChannelPose(), attachments: [:],
        arrangement: nil, walkShare: 0
    )
}
