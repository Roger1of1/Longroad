import Foundation

/// The moving figure's playback on a display link (the GPU mesh plan, docs/research/2026-11-01-gpu-mesh-and-pacing-plan.md,
/// "Frame pacing: a display link with the cap kept"; phase P2): the frame rate it asks for, which scene time each frame is posed
/// at (`FigurePlaybackClock`), when the link runs (`FigurePlaybackGate`) and when a frame needs drawing at all
/// (`FigureRedraw`). Pure: SceneRendering's `FigureMetalView` reads the host clock and the view's state and does what these say,
/// so the decisions are tested here, on Linux.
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
