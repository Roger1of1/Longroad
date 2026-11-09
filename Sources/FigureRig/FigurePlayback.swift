import Foundation

/// The moving figure's playback on a display link (the GPU mesh plan, docs/research/2026-11-01-gpu-mesh-and-pacing-plan.md,
/// "Frame pacing: a display link with the cap kept"; phase P2): the frame rate it asks for, which scene time each frame is posed
/// at (`FigurePlaybackClock`), when the link runs (`FigurePlaybackGate`), when a frame needs drawing at all (`FigureRedraw`), and
/// the three together frame by frame (`FigurePlaybackLoop`). Pure: SceneRendering's `FigureMetalView` reads the host clock and the
/// view's state, poses and encodes, and does what these say, so the decisions are tested here, on Linux.
public enum FigurePlayback {
    /// A display link's frame-rate request (Core Animation's `CAFrameRateRange`), in frames a second.
    public struct FrameRate: Sendable, Equatable {
        public var minimum: Float
        public var maximum: Float
        public var preferred: Float

        public init(minimum: Float, maximum: Float, preferred: Float) {
            self.minimum = minimum
            self.maximum = maximum
            self.preferred = preferred
        }

        /// Exactly `rate` frames a second, asked of the system: Roger's 30 fps cap (D-UI-16) is `exactly(30)`. The system picks a
        /// factor of the panel's rate, 30 on a 60 Hz and on a 120 Hz panel; in Low Power Mode or when the device is hot it may give
        /// less, and posing at each frame's target time keeps the motion right at any rate.
        public static func exactly(_ rate: Float) -> FrameRate {
            FrameRate(minimum: rate, maximum: rate, preferred: rate)
        }

        /// The request for a clock's shortest interval between two frames (s): exactly its rate, rounded to whole frames a second
        /// (1/30 s: 30; 2/30 s: 15, SceneRendering's `SceneEnergy` under Low Power Mode or heat); nil for no interval (the still)
        /// or one that is not a positive finite number.
        public static func every(_ interval: Double?) -> FrameRate? {
            guard let interval, interval.isFinite, interval > 0 else { return nil }
            return exactly(Float((1 / interval).rounded()))
        }
    }
}

/// Maps a display link's host times (`CACurrentMediaTime()`, monotonic, s) onto the scene clock (s since the reference date, the
/// clock the pose source, a focus session's end and a walking segment's travel use), so that each frame is posed at the time it
/// will be shown (the link's `targetTimestamp`) and the motion never follows a wall-clock correction.
///
/// - The mapping is one offset, scene = host + offset, read from both clocks at the start (`anchor`).
/// - At each resume it is read again. A reading within `resync` of the mapping in use keeps that mapping, so a correction of the
///   wall clock while the figure was paused (a network time adjustment) moves nothing. A reading further off is taken: the device
///   slept (the host clock stops while it sleeps) or the clock was set. A clock set back then gives an earlier scene time once,
///   which the pose source handles as it does today (`RigPoseSource.Walk.clockSetBack`).
/// - Between two anchors the scene time follows the host clock alone and never goes back: a target earlier than the last one
///   handed out gives the last one again.
public struct FigurePlaybackClock: Sendable, Equatable {
    /// How far (s) a new reading may differ from the mapping in use before it replaces it.
    public static let resync: Double = 1

    /// scene = host + `offset`; nil before the first anchor.
    public private(set) var offset: Double?
    /// The latest scene time handed out under the current offset.
    public private(set) var latest: Double?

    public init() {}

    /// Reads the mapping from one reading of both clocks (`host`: the host clock now; `wall`: the scene clock now).
    public mutating func anchor(host: Double, wall: Double) {
        guard host.isFinite, wall.isFinite else { return }
        let reading = wall - host
        if let offset, abs(reading - offset) <= Self.resync { return }
        offset = reading
        latest = nil
    }

    /// The scene time a frame shown at host time `target` is posed at, or nil before the first anchor (or for a time that is
    /// not finite).
    public mutating func time(atTarget target: Double) -> Double? {
        guard let offset, target.isFinite else { return nil }
        let time = max(target + offset, latest ?? -.infinity)
        latest = time
        return time
    }
}

/// When the display link runs: the pause rules of `SceneAnimationClock` (the app not active, a full-height sheet over the picture,
/// the figure scrolled out of sight), and those of a view that draws itself: out of a window, the renderer not ready yet, or the
/// last frame holding (its pose does not change with time and the figure does not travel, so the next frame would be the same
/// picture), or the device critically hot (`isAnimating`: SceneRendering's `SceneEnergy` says still; the context normally turns
/// the animation off before, as for Reduce Motion). Reduce Motion never makes the view (the scene's context has already turned limb
/// animation off). While it does not run, the layer keeps its last frame.
public struct FigurePlaybackGate: Sendable, Equatable {
    /// The app is active (`scenePhase == .active`).
    public var isActive = false
    /// The host hides the picture (`sceneAnimationPaused`: Home under a full-height sheet).
    public var isCovered = false
    /// Some of where the figure can draw lies in the scroll view's sight (`SceneViewport`).
    public var isInViewport = true
    /// The view is in a window.
    public var isInWindow = false
    /// The renderer is ready (its first-use work done, off the main thread).
    public var isReady = false
    /// The last frame drawn holds; cleared when anything the frame is made from changes.
    public var holds = false
    /// The device's power and heat let the figure move (false: the still).
    public var isAnimating = true

    public init() {}

    /// Whether the link runs.
    public var runs: Bool {
        isActive && !isCovered && isInViewport && isInWindow && isReady && !holds && isAnimating
    }

    /// Whether going from `old` to `new` starts the link again (the clock is anchored afresh then).
    public static func resumes(from old: FigurePlaybackGate, to new: FigurePlaybackGate) -> Bool {
        !old.runs && new.runs
    }

    /// Whether the first frame after going from `old` to `new` follows a frame held in sight: the link had stopped only because
    /// its frame held, and it runs again because the scene changed. The pose source then counts the held pose as shown until that
    /// frame (SceneRendering's `FigurePoseRequest.resumesHold`, as `SceneAnimationHold` does for the `Canvas` clock), so a posture
    /// change blends from it. A frame held out of sight (the app not active, a sheet over it, scrolled away) does not count.
    public static func resumesHold(from old: FigurePlaybackGate, to new: FigurePlaybackGate) -> Bool {
        var inSight: FigurePlaybackGate = old
        inSight.holds = false
        return old.holds && inSight.runs && new.runs
    }
}

/// The last frame drawn, so that a frame equal to it is not encoded again (a pose that holds, a link that fires once more before
/// it pauses). `drew` is called only once a frame was really encoded: a frame skipped for want of a free buffer is drawn next time.
public struct FigureRedraw<Frame: Equatable & Sendable>: Sendable {
    public private(set) var last: Frame?

    public init() {}

    /// Whether `frame` differs from the last frame drawn.
    public func needsDraw(_ frame: Frame) -> Bool {
        last != frame
    }

    /// Records `frame` as drawn.
    public mutating func drew(_ frame: Frame) {
        last = frame
    }

    /// Forgets the last frame (the drawable was resized or lost its contents): the next frame is drawn whatever it is.
    public mutating func forget() {
        last = nil
    }
}

/// The Metal path's decisions, call by call, as SceneRendering's `FigureMetalPlayer` makes them (the integration review's F8,
/// 8 November 2026: the view's own logic, which only a phone runs, as a pure type tested on Linux): the clock, the gate and the
/// redraw check composed. The player is a shell around it: it reads both clocks (`Now`) and the view's state, poses and encodes
/// the frame, and pauses its display link when a call returns that the link does not run.
///
/// - **Changes** (`update`, `windowChanged`, `resized`, `prepared`, or any `change`): the gate takes them; when the link starts
///   again the clock is anchored afresh (`FigurePlaybackGate.resumes`); a frame held in sight that is let go marks the next frame
///   as following it (`resumesHold`); a scene that changed lets a held frame go; back in a window, back from the background or
///   resized, the layer may have let its contents go, so the next frame is drawn whatever it is.
/// - **A frame** (`frame(atTarget:)`, then `needsDraw`, then `finish`): posed at the link's target time on the scene clock, with
///   `resumesHold` said once; encoded unless it is the frame on screen; then, if it may be held (`FigureHold`'s rule, from the
///   caller), the link pauses until something changes. A frame skipped (no free buffer or drawable) is drawn next time and never
///   holds.
public struct FigurePlaybackLoop<Key: Equatable & Sendable>: Sendable {
    /// One reading of both clocks: the host clock (`CACurrentMediaTime()`, s) and the scene clock (s since the reference date).
    /// Read by the caller at each change; used only when the link starts again.
    public struct Now: Sendable, Equatable {
        public var host: Double
        public var wall: Double

        public init(host: Double, wall: Double) {
            self.host = host
            self.wall = wall
        }
    }

    public private(set) var clock = FigurePlaybackClock()
    public private(set) var gate = FigurePlaybackGate()
    public private(set) var redraw = FigureRedraw<Key>()
    /// The next frame follows a frame held in sight (`FigurePlaybackGate.resumesHold`).
    public private(set) var resumesHold = false

    public init() {}

    /// Whether the link runs.
    public var runs: Bool { gate.runs }

    /// Applies `edit` to the gate (see the type). Returns whether the link runs.
    @discardableResult
    public mutating func change(at now: Now, _ edit: (inout FigurePlaybackGate) -> Void) -> Bool {
        let old: FigurePlaybackGate = gate
        edit(&gate)
        if FigurePlaybackGate.resumes(from: old, to: gate) { clock.anchor(host: now.host, wall: now.wall) }
        if FigurePlaybackGate.resumesHold(from: old, to: gate) { resumesHold = true }
        if !gate.runs && !gate.holds { resumesHold = false }
        return gate.runs
    }

    /// The scene's inputs at a SwiftUI update: whether the scene changed (a frame that held is drawn anew), the app active, the
    /// picture covered and in sight, and whether the device's power and heat let the figure move. Back from the background the
    /// next frame is drawn whatever it is. Returns whether the link runs.
    @discardableResult
    public mutating func update(sceneChanged: Bool, isActive: Bool, isCovered: Bool, isInViewport: Bool, isAnimating: Bool, at now: Now) -> Bool {
        let reactivated: Bool = isActive && !gate.isActive
        if reactivated { redraw.forget() }
        return change(at: now) { gate in
            gate.isActive = isActive
            gate.isCovered = isCovered
            gate.isInViewport = isInViewport
            gate.isAnimating = isAnimating
            if sceneChanged || reactivated { gate.holds = false }
        }
    }

    /// The view entered (`inWindow`) or left a window; back in one, one fresh frame, whatever it is. Returns whether the link runs.
    @discardableResult
    public mutating func windowChanged(inWindow: Bool, at now: Now) -> Bool {
        if inWindow { redraw.forget() }
        return change(at: now) { gate in
            gate.isInWindow = inWindow
            if inWindow { gate.holds = false }
        }
    }

    /// The drawable was resized: one fresh frame. Returns whether the link runs.
    @discardableResult
    public mutating func resized(at now: Now) -> Bool {
        redraw.forget()
        return change(at: now) { $0.holds = false }
    }

    /// The renderer's first-use work is over: `ready`, it was made. Returns whether the link runs.
    @discardableResult
    public mutating func prepared(_ ready: Bool, at now: Now) -> Bool {
        change(at: now) { $0.isReady = ready }
    }

    /// A display-link callback for the frame shown at host time `target`: the scene time to pose it at, and whether it follows a
    /// frame held in sight (said once, by the first frame after the hold); nil while the link should not run or before the clock's
    /// first anchor (nothing is posed then).
    public mutating func frame(atTarget target: Double) -> (time: Double, resumesHold: Bool)? {
        guard gate.runs, let time = clock.time(atTarget: target) else { return nil }
        let resumes: Bool = resumesHold
        resumesHold = false
        return (time, resumes)
    }

    /// Whether the frame `key` is to be encoded: it differs from the frame drawn last.
    public func needsDraw(_ key: Key) -> Bool {
        redraw.needsDraw(key)
    }

    /// After posing a frame: `drawn` is nil when it was the frame on screen (nothing encoded), true when it was encoded, false
    /// when it was skipped (no free vertex buffer or drawable: drawn next time, never held); `mayStop`, whether it may be held
    /// (`FigureHold`). A frame that may be held pauses the link until something changes. Returns whether the link runs.
    @discardableResult
    public mutating func finish(_ key: Key, drawn: Bool?, mayStop: Bool, at now: Now) -> Bool {
        if drawn == true { redraw.drew(key) }
        guard drawn != false, mayStop else { return gate.runs }
        return change(at: now) { $0.holds = true }
    }
}
