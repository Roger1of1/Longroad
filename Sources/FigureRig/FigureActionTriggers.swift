import Foundation

/// When the figure plays actions in the product: a table from what happens in the app to what the figure does, played over a
/// posture's held loop (`FigureActionStage.Program.posture(_:triggers:)`). Which posture plays which table is
/// `FigurePostureTriggers`; the product's is `FigurePostureTriggers.recommended` (SceneRendering's `FigurePoseSources.triggers`).
///
/// - **Idle**: while the figure idles in its hold with nothing else playing, it waits a time drawn uniformly from `idleWait`
///   (seconds), then plays one of `idle`, drawn by weight; the wait starts again when that action ends. The first wait of a stage,
///   and the first after the figure was away (the app in the background, the picture out of sight), is drawn from `firstWait`
///   instead when the table has one, so a glance at Home sees the figure do something within a few seconds. The draws are seeded
///   (`FigureIdleSchedule`).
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
        /// The figure has been seated (reading) for `longSeatedSeconds` without a break.
        case longSeated
    }

    /// Seconds of idling before an idle action, drawn uniformly from this range.
    public var idleWait: ClosedRange<Double>
    /// Seconds before the first idle action of a stage, and the first after the figure was away, drawn uniformly from this range;
    /// nil: `idleWait`.
    public var firstWait: ClosedRange<Double>?
    /// The idle actions, drawn by weight.
    public var idle: [Pick]
    /// The clip each cue plays.
    public var cues: [Cue: String]
    /// How long a seated stretch lasts before `longSeated` (seconds).
    public var longSeatedSeconds: Double

    public init(
        idleWait: ClosedRange<Double>, firstWait: ClosedRange<Double>? = nil, idle: [Pick], cues: [Cue: String] = [:],
        longSeatedSeconds: Double = 25 * 60
    ) {
        self.idleWait = idleWait
        self.firstWait = firstWait
        self.idle = idle
        self.cues = cues
        self.longSeatedSeconds = longSeatedSeconds
    }

    /// The standing figure's table (站着看路; Home shares it with reading while reading stands too, `FigurePostureTriggers`):
    /// Roger, 9 November 2026 ("现在首页还是没在动，你尝试让它动起来我看看"). Within 2–5 s of Home showing the figure, then every
    /// 6–15 s, a seeded pick of a calm action that keeps the feet where they are: a look around (twice as often), a look up at
    /// the sky, a deep breath, a nod. Each moves the head or the hands 5–17 pt on Home, where the breath alone moves them about
    /// 2–3 pt in 10 s. A stretch when a focus session ends; a head scratch after 25 minutes seated (on a seated hold only). The
    /// 4 November table waited 20–40 s from every start and return and drew the breath itself a quarter of the time, so a fresh
    /// Home showed its first visible action after about a minute. `shift_weight` is left out: started over the breath it pops the
    /// upper body about 57 PSD px (5 pt on Home) in one frame, 0.27 s in (the additive clip over the held override; the
    /// figure-animation handoff, "The figure visibly alive").
    public static let recommended = FigureActionTriggers(
        idleWait: 6...15,
        firstWait: 2...5,
        idle: [Pick("look_around", weight: 2), Pick("look_up_sky"), Pick("deep_breath"), Pick("nod")],
        cues: [.focusEnded: "stretch", .longSeated: "scratch_head"],
        longSeatedSeconds: 25 * 60
    )

    /// The resting figure's table (歇着: before bed, after exercise, a Recover morning; 9 November 2026): quieter, the same feet
    /// kept, a little less often. Within 3–6 s of Home showing the figure, then every 8–18 s: a deep breath (twice as often), a
    /// look up at the sky, a look around, a yawn. A stretch when a focus session ends.
    public static let resting = FigureActionTriggers(
        idleWait: 8...18,
        firstWait: 3...6,
        idle: [Pick("deep_breath", weight: 2), Pick("look_up_sky"), Pick("look_around"), Pick("yawn")],
        cues: [.focusEnded: "stretch"],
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

/// Which trigger table each of the scene's postures plays over its clips (postures by their `Posture` raw values; a posture
/// without one only holds its loop). SceneRendering's `RigPoseSource` gives a posture's stage its table
/// (`FigureActionStage.Program.posture(_:triggers:)`); two postures with the same clips and the same table share one stage, so a
/// change between them is no change at all.
public struct FigurePostureTriggers: Sendable, Hashable {
    /// The tables by posture.
    public var tables: [String: FigureActionTriggers]

    public init(_ tables: [String: FigureActionTriggers]) {
        self.tables = tables
    }

    /// The table `posture` plays, or nil.
    public func table(for posture: String) -> FigureActionTriggers? {
        tables[posture]
    }

    /// One table for the standing figure alone (the arrangement of 4 November 2026).
    public static func standing(_ table: FigureActionTriggers) -> FigurePostureTriggers {
        FigurePostureTriggers(["standing": table])
    }

    /// The product's (Roger, 9 November 2026): standing and reading (which stands until the art has a seat) play
    /// `FigureActionTriggers.recommended`, resting `FigureActionTriggers.resting`.
    public static let recommended = FigurePostureTriggers([
        "standing": .recommended, "reading": .recommended, "resting": .resting,
    ])

    /// Every clip the tables name, once each, sorted.
    public var clips: [String] {
        Array(Set(tables.values.flatMap(\.clips))).sorted()
    }

    /// How long a seated stretch lasts before `longSeated` (seconds), for the one cue detector that serves every posture: the
    /// shortest of the tables that cue it, 25 minutes when none does.
    public var longSeatedSeconds: Double {
        tables.values.filter { $0.cues[.longSeated] != nil }.map(\.longSeatedSeconds).min() ?? 25 * 60
    }
}

/// The idle draws of a `FigureActionTriggers` table, seeded (mulberry32, as the player's blinks): when the next idle action is
/// due and which clip it is. Pure and deterministic: the same seed and calls give the same picks.
public struct FigureIdleSchedule: Sendable, Equatable {
    public let triggers: FigureActionTriggers
    var random: Mulberry32
    /// When the next idle action is due (the caller's clock, seconds), or nil while an action plays.
    public private(set) var due: Double?
    /// Whether no idle action has been picked since the schedule was made or `refresh()`ed: its waits are then drawn from the
    /// table's `firstWait`.
    public internal(set) var isFresh = true

    /// Armed at `time`: the first idle action is due after one first wait.
    public init(triggers: FigureActionTriggers, seed: UInt32, time: Double) {
        self.triggers = triggers
        random = Mulberry32(seed: seed)
        due = nil
        rearm(at: time)
    }

    /// Starts a new wait at `time` (when the figure is idle again): a first wait while the schedule is fresh, else an idle wait.
    public mutating func rearm(at time: Double) {
        let wait = isFresh ? (triggers.firstWait ?? triggers.idleWait) : triggers.idleWait
        due = time + random.uniform((wait.lowerBound, wait.upperBound))
    }

    /// Stops waiting (an action plays); `rearm` starts the next wait.
    public mutating func disarm() {
        due = nil
    }

    /// The figure was away (no frames for a while): the next wait is a first wait again.
    public mutating func refresh() {
        isFresh = true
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
        isFresh = false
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
