import Foundation

/// When the figure plays actions in the product: a table from what happens in the app to what the figure does, played over a
/// posture's held loop (`FigureActionStage.Program.posture(_:triggers:)`). Which posture plays which table is
/// `FigurePostureTriggers`; the product's is `FigurePostureTriggers.recommended` (SceneRendering's `FigurePoseSources.triggers`).
///
/// - **Idle**: while the figure idles in its hold with nothing else playing, it waits a time drawn uniformly from `idleWait`
///   (seconds), then plays one of `idle`, drawn by weight; the wait starts again when that action ends. The first wait of a stage,
///   and the first after the figure was away (the app in the background, the picture out of sight), is drawn from `firstWait`
<<<<<<< ours
///   instead when the table has one, so a glance at Home sees the figure do something within a few seconds. A table that
///   `variesPicks` never draws the clip it drew last while it has another: the same gesture twice in a row reads as a tic. The
///   draws are seeded (`FigureIdleSchedule`).
||||||| base
///   instead when the table has one, so a glance at Home sees the figure do something within a few seconds. The draws are seeded
///   (`FigureIdleSchedule`).
=======
///   instead when the table has one, so a glance at Home sees the figure do something within a few seconds. The draws are seeded
///   (`FigureIdleSchedule`), and no clip is drawn twice in a row while the table has another (10 November 2026).
>>>>>>> theirs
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
    /// Whether an idle draw leaves out the clip drawn last while the table has another choice (10 November 2026: with the fixed
    /// seed a table of two drew the same gesture ten times running).
    public var variesPicks: Bool

    public init(
        idleWait: ClosedRange<Double>, firstWait: ClosedRange<Double>? = nil, idle: [Pick], cues: [Cue: String] = [:],
        longSeatedSeconds: Double = 25 * 60, variesPicks: Bool = false
    ) {
        self.idleWait = idleWait
        self.firstWait = firstWait
        self.idle = idle
        self.cues = cues
        self.longSeatedSeconds = longSeatedSeconds
        self.variesPicks = variesPicks
    }

<<<<<<< ours
    /// The standing figure's table (站着看路): Roger, 9 November 2026 ("现在首页还是没在动，你尝试让它动起来我看看"), calmer since
    /// 10 November 2026 (alive at a glance, calm when watched). Within 2–5 s of Home showing the figure, then after every
    /// 10–22 s of the breath alone (6–15 s on 9 November), a seeded pick of a calm action that keeps the feet where they are: a
    /// look around (twice as often), a look up at the sky, a deep breath, a nod, never the same one twice in a row. Each moves
    /// the head or the hands 5–17 pt on Home, where the breath alone moves them about 2–3 pt in 10 s. A stretch when a focus
    /// session ends; a head scratch after 25 minutes seated, on a seated hold only (no bundled posture seats this table: a DEBUG
    /// preview's, or another manifest's). The 4 November table waited 20–40 s from every start and return and drew the breath
    /// itself a quarter of the time, so a fresh Home showed its first visible action after about a minute. `shift_weight` is
    /// left out: started over the breath it pops the upper body about 57 PSD px (5 pt on Home) in one frame, 0.27 s in (the
    /// additive clip over the held override; the figure-animation handoff, "The figure visibly alive"). Its looks and its
    /// breath are standing clips of the whole body: none of them plays over a seat (`FigureActionStage.keepsSeat(_:over:)`).
||||||| base
    /// The standing figure's table (站着看路; Home shares it with reading while reading stands too, `FigurePostureTriggers`):
    /// Roger, 9 November 2026 ("现在首页还是没在动，你尝试让它动起来我看看"). Within 2–5 s of Home showing the figure, then every
    /// 6–15 s, a seeded pick of a calm action that keeps the feet where they are: a look around (twice as often), a look up at
    /// the sky, a deep breath, a nod. Each moves the head or the hands 5–17 pt on Home, where the breath alone moves them about
    /// 2–3 pt in 10 s. A stretch when a focus session ends; a head scratch after 25 minutes seated (on a seated hold only). The
    /// 4 November table waited 20–40 s from every start and return and drew the breath itself a quarter of the time, so a fresh
    /// Home showed its first visible action after about a minute. `shift_weight` is left out: started over the breath it pops the
    /// upper body about 57 PSD px (5 pt on Home) in one frame, 0.27 s in (the additive clip over the held override; the
    /// figure-animation handoff, "The figure visibly alive").
=======
    /// The standing figure's table (站着看路; Home shares it with reading while reading stands too, `FigurePostureTriggers`).
    /// Roger, 9 November 2026, on TestFlight 1594.2: the figure is "not active enough on the phone; it feels like it sometimes gets
    /// stuck" ("不够在手机里活动度，感觉有时候卡住了也不确定"). Within 1–3 s of Home showing the figure, then every 3–8 s, a seeded
    /// pick, never the same clip twice in a row (`FigureIdleSchedule`), of a calm action that keeps the feet where they are: a
    /// look around and a slow shift of the weight (each twice as often), a look up at the sky, a deep breath, a nod, a shrug, a
    /// head scratch, shading the eyes, kicking a pebble, and now and then a stretch. Between picks the breath is deeper and a
    /// breeze moves the scarf and the hair (`FigureActionStage.standingBreath`, `standingBreeze`). A stretch when a focus session
    /// ends; a head scratch after 25 minutes seated (on a seated hold only). Before (9 November 2026) the first pick came within
    /// 2–5 s and the next every 6–15 s from four clips, so the figure spent about three quarters of every minute in the breath
    /// alone; `shift_weight` was left out because it popped the upper body about 5 pt as it started over the breath, which the
    /// player's additive rule fixes (an additive clip covers nothing, 10 November 2026).
>>>>>>> theirs
    public static let recommended = FigureActionTriggers(
<<<<<<< ours
        idleWait: 10...22,
        firstWait: 2...5,
        idle: [Pick("look_around", weight: 2), Pick("look_up_sky"), Pick("deep_breath"), Pick("nod")],
||||||| base
        idleWait: 6...15,
        firstWait: 2...5,
        idle: [Pick("look_around", weight: 2), Pick("look_up_sky"), Pick("deep_breath"), Pick("nod")],
=======
        idleWait: 3...8,
        firstWait: 1...3,
        idle: [
            Pick("look_around", weight: 2), Pick("shift_weight", weight: 2), Pick("look_up_sky"), Pick("deep_breath"), Pick("nod"),
            Pick("shrug", weight: 0.75), Pick("scratch_head", weight: 0.75), Pick("shade_eyes", weight: 0.75),
            Pick("kick_stone", weight: 0.5), Pick("stretch", weight: 0.25),
        ],
>>>>>>> theirs
        cues: [.focusEnded: "stretch", .longSeated: "scratch_head"],
        longSeatedSeconds: 25 * 60,
        variesPicks: true
    )

<<<<<<< ours
    /// The resting figure's table (歇着: before bed, after exercise, a Recover morning), on the ground seat since 10 November
    /// 2026 (`sit_ground_idle`, whose own loop lets the gaze drift, leans and slides a hand on its knee). Only gestures measured
    /// on that seat on every slope tier (`GroundSitTests.seatedPicks`: the hips and the feet stay, no elbow turns over, the face
    /// and the near hand move at most 20 PSD px a frame, the far hand no faster than the same gesture moves it over the standing
    /// breath): a small nod, within 3–6 s of the figure settling on the seat or coming back into sight, then, after every 18–40 s
    /// of the seat alone, a yawn (the far hand to the mouth) and a nod in turn. No cue: a stretch starts from the stand, and the
    /// long seat's head scratch, played over this seat, swings the far arm round behind the back in three frames (the seat holds
    /// that hand on its knee until the scratch's own reach takes it: 170 PSD px in a frame, the elbow turned over).
||||||| base
    /// The resting figure's table (歇着: before bed, after exercise, a Recover morning; 9 November 2026): quieter, the same feet
    /// kept, a little less often. Within 3–6 s of Home showing the figure, then every 8–18 s: a deep breath (twice as often), a
    /// look up at the sky, a look around, a yawn. A stretch when a focus session ends.
=======
    /// The resting figure's table (歇着: before bed, after exercise, a Recover morning): calmer, the same feet kept. Within
    /// 2–5 s of Home showing the figure, then every 5–12 s, never the same clip twice in a row: a deep breath (twice as often),
    /// a slow shift of the weight, a look up at the sky, a look around, a yawn, wiping the brow, a nod. The same deeper breath and
    /// breeze between picks. A stretch when a focus session ends. Before (9 November 2026): within 3–6 s, then every 8–18 s, from
    /// four clips.
>>>>>>> theirs
    public static let resting = FigureActionTriggers(
<<<<<<< ours
        idleWait: 18...40,
        firstWait: 3...6,
        idle: [Pick("nod", weight: 2), Pick("yawn")],
        cues: [:],
        longSeatedSeconds: 25 * 60,
        variesPicks: true
    )

    /// The reading figure's table (坐着读书), on the ground seat with the book up since 10 November 2026: its loop
    /// (`read_ground_idle`) already tilts the head and turns a page now and then, and its far hand holds the book, so the table
    /// adds one rare gesture of the head alone, a small nod over the page after every 30–55 s of reading (no first wait: the
    /// sit-down, the book coming up and the first page turned are what a glance sees), and no cue.
    public static let reading = FigureActionTriggers(
        idleWait: 30...55,
        idle: [Pick("nod")],
        cues: [:],
||||||| base
        idleWait: 8...18,
        firstWait: 3...6,
        idle: [Pick("deep_breath", weight: 2), Pick("look_up_sky"), Pick("look_around"), Pick("yawn")],
        cues: [.focusEnded: "stretch"],
=======
        idleWait: 5...12,
        firstWait: 2...5,
        idle: [
            Pick("deep_breath", weight: 2), Pick("shift_weight", weight: 1.5), Pick("look_up_sky"), Pick("look_around"), Pick("yawn"),
            Pick("wipe_sweat", weight: 0.75), Pick("nod", weight: 0.5),
        ],
        cues: [.focusEnded: "stretch"],
>>>>>>> theirs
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
/// change between them is no change at all, and two of the same seat (resting and reading on the ground) change over on one
/// stage, which takes the new posture's table (`FigureActionStage.change(to:triggers:)`).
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

    /// The product's (Roger, 9 November 2026; reconciled with the ground seat on 10 November 2026): each posture of clips its own
    /// table. Standing `FigureActionTriggers.recommended`; resting, seated on the ground, `.resting`; reading, seated with the
    /// book, `.reading`.
    public static let recommended = FigurePostureTriggers([
        "standing": .recommended, "resting": .resting, "reading": .reading,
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
/// due and which clip it is. Pure and deterministic: the same seed and calls give the same picks. A clip is not drawn twice in a
/// row while the table has another to draw (Roger, 9 November 2026: the figure should look alive, not stuck in one action).
public struct FigureIdleSchedule: Sendable, Equatable {
    public let triggers: FigureActionTriggers
    var random: Mulberry32
    /// When the next idle action is due (the caller's clock, seconds), or nil while an action plays.
    public private(set) var due: Double?
    /// Whether no idle action has been picked since the schedule was made or `refresh()`ed: its waits are then drawn from the
    /// table's `firstWait`.
    public internal(set) var isFresh = true
<<<<<<< ours
    /// The clip drawn last, which a table that `variesPicks` leaves out of the next draw.
    public private(set) var lastPick: String?
||||||| base
=======
    /// The clip picked last, which the next draw leaves out (nil before the first).
    public private(set) var lastPick: String?
>>>>>>> theirs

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

<<<<<<< ours
    /// The idle clip to play at `time`, if one is due (the schedule then waits for `rearm`), drawn by weight; a table that
    /// `variesPicks` draws among the clips other than the one drawn last, while it has any.
||||||| base
    /// The idle clip to play at `time`, if one is due (the schedule then waits for `rearm`), drawn by weight.
=======
    /// The idle clip to play at `time`, if one is due (the schedule then waits for `rearm`), drawn by weight from the table's
    /// picks other than the one picked last (all of them when that one is the only clip).
>>>>>>> theirs
    public mutating func pick(at time: Double) -> String? {
        guard let due, time >= due else { return nil }
<<<<<<< ours
        var choices = triggers.idle.filter { $0.weight > 0 && $0.weight.isFinite }
        if triggers.variesPicks, let lastPick, choices.contains(where: { $0.clip != lastPick }) {
            choices.removeAll { $0.clip == lastPick }
        }
||||||| base
        let choices = triggers.idle.filter { $0.weight > 0 && $0.weight.isFinite }
=======
        var choices = triggers.idle.filter { $0.weight > 0 && $0.weight.isFinite }
        if let lastPick, choices.contains(where: { $0.clip != lastPick }) { choices.removeAll { $0.clip == lastPick } }
>>>>>>> theirs
        guard let last = choices.last else {
            self.due = nil
            return nil
        }
        self.due = nil
        isFresh = false
        let total = choices.reduce(0) { $0 + $1.weight }
        var r = random.next() * total
<<<<<<< ours
        var drawn: String = last.clip
||||||| base
=======
        var picked = last.clip
>>>>>>> theirs
        for choice in choices {
            r -= choice.weight
<<<<<<< ours
            if r < 0 {
                drawn = choice.clip
                break
            }
||||||| base
            if r < 0 { return choice.clip }
=======
            if r < 0 {
                picked = choice.clip
                break
            }
>>>>>>> theirs
        }
<<<<<<< ours
        lastPick = drawn
        return drawn
||||||| base
        return last.clip
=======
        lastPick = picked
        return picked
>>>>>>> theirs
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
