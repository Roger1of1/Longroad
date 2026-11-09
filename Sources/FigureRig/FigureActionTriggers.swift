import Foundation

/// When the figure plays actions in the product: a table from what happens in the app to what the figure does. When actions
/// play is Roger's decision (the figure-animation handoff, open question 2); `recommended` is the proposal written there for
/// him to approve, and nothing in the app uses a table until he does (`FigurePoseSources.triggers` in SceneRendering is nil).
///
/// - **Idle**: while the figure stands with nothing playing, it waits a time drawn uniformly from `idleWait` (seconds), then
///   plays one of `idle`, drawn by weight; the wait starts again when that action ends. The draws are seeded (`FigureIdleSchedule`).
/// - **Cues**: a moment in the app (`Cue`) plays its clip, once per cue (`FigureCueDetector` finds them in what the scene draws).
public struct FigureActionTriggers: Sendable, Hashable {
    /// A clip and its weight in a draw.
    public struct Pick: Sendable, Hashable {
        public var clip: String
        public var weight: Double

        public init(_ clip: String, weight: Double = 1) {
            self.clip = clip
            self.weight = weight
        }
    }

    /// The app's moments that play a clip.
    public enum Cue: String, Sendable, CaseIterable {
        /// A focus session has just ended.
        case focusEnded
        /// The figure has been seated (resting or reading on the ground, since 9 November 2026) for `longSeatedSeconds` without
        /// a break.
        case longSeated
    }

    /// Seconds of standing before an idle action, drawn uniformly from this range.
    public var idleWait: ClosedRange<Double>
    /// The idle actions, drawn by weight.
    public var idle: [Pick]
    /// The clip each cue plays.
    public var cues: [Cue: String]
    /// How long a seated stretch lasts before `longSeated` (seconds).
    public var longSeatedSeconds: Double

    public init(idleWait: ClosedRange<Double>, idle: [Pick], cues: [Cue: String] = [:], longSeatedSeconds: Double = 25 * 60) {
        self.idleWait = idleWait
        self.idle = idle
        self.cues = cues
        self.longSeatedSeconds = longSeatedSeconds
    }

    /// The proposal for Roger (the figure-animation handoff, "Triggers"): every 20–40 s of standing on Home, a seeded pick of a
    /// breath, a look around, a nod or a shift of weight (small actions that keep the feet where they are); a stretch when a
    /// focus session ends; a head scratch after 25 minutes seated.
    public static let recommended = FigureActionTriggers(
        idleWait: 20...40,
        idle: [Pick("idle_breathe"), Pick("look_around"), Pick("nod"), Pick("shift_weight")],
        cues: [.focusEnded: "stretch", .longSeated: "scratch_head"],
        longSeatedSeconds: 25 * 60
    )

    /// Every clip the table names, in a fixed order (idle picks, then the cues by name).
    public var clips: [String] {
        idle.map(\.clip) + Cue.allCases.compactMap { cues[$0] }
    }

    /// The clips the table names that `library` lacks; empty when the table can play.
    public func missingClips(in library: FigureClipLibrary) -> [String] {
        clips.filter { library[$0] == nil }
    }
}

/// The idle draws of a `FigureActionTriggers` table, seeded (mulberry32, as the player's blinks): when the next idle action is
/// due and which clip it is. Pure and deterministic: the same seed and calls give the same picks.
public struct FigureIdleSchedule: Sendable, Equatable {
    public let triggers: FigureActionTriggers
    var random: Mulberry32
    /// When the next idle action is due (the caller's clock, seconds), or nil while an action plays.
    public private(set) var due: Double?

    /// Armed at `time`: the first idle action is due after one wait.
    public init(triggers: FigureActionTriggers, seed: UInt32, time: Double) {
        self.triggers = triggers
        random = Mulberry32(seed: seed)
        due = nil
        rearm(at: time)
    }

    /// Starts a new wait at `time` (when the figure is idle again).
    public mutating func rearm(at time: Double) {
        let wait = triggers.idleWait
        due = time + random.uniform((wait.lowerBound, wait.upperBound))
    }

    /// Stops waiting (an action plays); `rearm` starts the next wait.
    public mutating func disarm() {
        due = nil
    }

    /// The idle clip to play at `time`, if one is due (the schedule then waits for `rearm`), drawn by weight.
    public mutating func pick(at time: Double) -> String? {
        guard let due, time >= due else { return nil }
        let choices = triggers.idle.filter { $0.weight > 0 && $0.weight.isFinite }
        guard let last = choices.last else {
            self.due = nil
            return nil
        }
        self.due = nil
        let total = choices.reduce(0) { $0 + $1.weight }
        var r = random.next() * total
        for choice in choices {
            r -= choice.weight
            if r < 0 { return choice.clip }
        }
        return last.clip
    }
}

/// Finds a trigger table's cues in what the scene draws, frame by frame: `focusEnded` once for each focus session's end, read
/// from the moment the session ended (SceneRendering's `SceneRenderContext.focusEnd`, the same moment the walk's stretch after
/// a session starts from), and only within `focusEndWindow` seconds of it; `longSeated` once per seated stretch that reaches
/// the table's length. Pure; feed it every frame's request.
public struct FigureCueDetector: Sendable, Equatable {
    public let longSeatedSeconds: Double
    /// How long after a session's end (s) it is still cued: an end first seen later (Home opened minutes after the session
    /// ended) is not, as the stretch it asks for would long be over.
    public let focusEndWindow: Double
    var lastFocusEnd: Double?
    var seatedSince: Double?
    var seatedCued = false

    public init(longSeatedSeconds: Double, focusEndWindow: Double = 10) {
        self.longSeatedSeconds = longSeatedSeconds
        self.focusEndWindow = focusEndWindow
    }

    /// The cues at `time`, given when the focus session shown last ended (nil: none, or one still running) and whether the
    /// figure is seated.
    public mutating func observe(time: Double, focusEnd: Double?, seated: Bool) -> [FigureActionTriggers.Cue] {
        var cues: [FigureActionTriggers.Cue] = []
        if let end = focusEnd, end.isFinite, end != lastFocusEnd, time >= end {
            lastFocusEnd = end
            if time - end <= focusEndWindow { cues.append(.focusEnded) }
        }
        if seated {
            if seatedSince == nil || time < seatedSince! {
                seatedSince = time
                seatedCued = false
            }
            if !seatedCued, let since = seatedSince, time - since >= longSeatedSeconds {
                seatedCued = true
                cues.append(.longSeated)
            }
        } else {
            seatedSince = nil
            seatedCued = false
        }
        return cues
    }
}
