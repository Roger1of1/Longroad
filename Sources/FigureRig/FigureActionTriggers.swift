import Foundation

/// When the figure plays actions in the product: a table from what happens in the app to what the figure does, played over a
/// posture's held loop (`FigureActionStage.Program.posture(_:triggers:)`). Which posture plays which table is
/// `FigurePostureTriggers`; the product's is `FigurePostureTriggers.recommended` (SceneRendering's `FigurePoseSources.triggers`).
///
/// - **Idle**: while the figure idles in its hold with nothing else playing, it waits a time drawn uniformly from `idleWait`
///   (seconds), then plays one of `idle`, drawn by weight; the wait starts again when that action ends. The first wait of a stage,
///   and the first after the figure was away (the app in the background, the picture out of sight), is drawn from `firstWait`
///   instead when the table has one, so a glance at Home sees the figure do something within a few seconds. The draws are seeded
///   (`FigureIdleSchedule`), and no clip is drawn twice in a row while the table has another (10 November 2026).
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

    /// The standing figure's table (站着看路; Home shares it with reading while reading stands too, `FigurePostureTriggers`).
    /// Roger, 9 November 2026, on TestFlight 1594.2: the figure is "not active enough on the phone; it feels like it sometimes gets
    /// stuck" ("不够在手机里活动度，感觉有时候卡住了也不确定"), which gave a lively table on 10 November: ten gestures every 3–8 s.
    /// Roger, 13 November 2026, after using the app: the figure must lose "inexplicable actions" ("莫名其妙的动作"); it must never
    /// look frozen, and nothing it does may look unmotivated. So the gestures that have no visible cause are gone (kicking a stone
    /// at nothing, a shrug, a head scratch, shading the eyes where there is no sun to shade them from, a nod at nobody, and the
    /// idle stretch) and four calm ones stay, each one a person standing in a landscape does without a reason: a look around and a
    /// slow shift of the weight (each twice as often), a deep breath (one and a half) and a look up at the sky. The first pick comes
    /// 2–4 s after the figure comes into sight, then after every 6–14 s of the hold, a seeded pick, never the same clip twice in a
    /// row (`FigureIdleSchedule`). Between picks the breath is deeper and a breeze moves the scarf and the hair
    /// (`FigureActionStage.standingBreath`, `standingBreeze`), which is what keeps the figure from looking stuck. The stretch stays
    /// as the cue of a focus session's end, where it has a cause. The long-seat cue plays a deep breath (`seat_deep_breath`, which
    /// passes the ground seat's checks, `GroundSitTests`; the head scratch it replaced turned the far elbow over on the seat, and
    /// `sit_stretch_legs` moves the feet); the product's seated tables name no cue, so it is not played in the product.
    /// Its picks are standing clips: none of them plays over a seat (`FigureActionStage.keepsSeat(_:over:)`).
    public static let recommended = FigureActionTriggers(
        idleWait: 6...14,
        firstWait: 2...4,
        idle: [Pick("look_around", weight: 2), Pick("shift_weight", weight: 2), Pick("deep_breath", weight: 1.5), Pick("look_up_sky")],
        cues: [.focusEnded: "stretch", .longSeated: "seat_deep_breath"],
        longSeatedSeconds: 25 * 60
    )

    /// The resting figure's table (歇着: before bed, after exercise, a Recover morning), seated on the ground since 10 November
    /// 2026 (`sit_ground_idle`, whose own loop lets the gaze drift, leans and slides a hand on its knee). The standing table's
    /// pace made calmer, as the main line's resting table had it: a pick within 2–5 s of the figure settling on the seat or
    /// coming back into sight, then after every 5–12 s of the seat alone, never the same clip twice in a row. Only gestures that
    /// are right for a seated figure and measured on that seat on every slope tier (`GroundSitTests.seatedPicks`: the hips and
    /// the feet stay, no elbow turns over, no joint's step changes by more than about 2 pt in a frame): none that stands the
    /// figure up or shifts its weight from foot to foot. The same deeper breath and breeze between picks
    /// (`FigureActionStage.seatedBreath`, `seatedBreeze`). The picks are the main line's resting picks as a seated figure can
    /// play them: a deep breath (twice as often), a look up at the sky and a look around, each a gesture of the chest, the neck
    /// and the head alone (`seat_deep_breath`, `seat_look_up`, `seat_look_around`: the standing clips of those names are of the
    /// whole body and would stand the figure up), and a nod. Left out: the shift of the weight (a standing sway), and the yawn
    /// and the brow wipe, whose hand the seat holds on its knee (over the seat the yawn changes the far hand's step by 30 PSD px
    /// between frames). No cue: a stretch starts from the stand.
    public static let resting = FigureActionTriggers(
        idleWait: 5...12,
        firstWait: 2...5,
        idle: [Pick("seat_deep_breath", weight: 2), Pick("seat_look_up"), Pick("seat_look_around")],
        cues: [:],
        longSeatedSeconds: 25 * 60
    )

    /// The reading figure's table (坐着读书), seated on the ground with the book up since 10 November 2026: its loop
    /// (`read_ground_idle`) already tilts the head and turns a page now and then, and its far hand holds the book. The resting
    /// table's pace (2–5 s, then after every 5–12 s of reading alone, never the same clip twice in a row) with picks that suit
    /// a reader: gestures of the head, the neck and the chest that leave the book where the hand holds it: a glance up from the
    /// page (twice as often, `read_glance_up`), a nod at a line, a deep breath (`seat_deep_breath`). No cue.
    public static let reading = FigureActionTriggers(
        idleWait: 5...12,
        firstWait: 2...5,
        idle: [Pick("read_glance_up", weight: 2), Pick("nod"), Pick("seat_deep_breath")],
        cues: [:],
        longSeatedSeconds: 25 * 60
    )

    /// The standing table of an older body (age `old`: the illustrator's older man, 10 November 2026), who stands stooped with
    /// a cane in his near hand (character.json `holds`): calmer, the first pick 2–4 s after he comes into sight (as the young
    /// figure's) and then after every 8–16 s of the hold, never the same clip twice in a row: a look around and a slow shift of
    /// the weight (each twice as often), a deep breath (one and a half) and a look up at the sky: the young figure's four (13
    /// November 2026: the nod, the head scratch, shading the eyes and the shrug went with the others that have no cause).
    /// Left out of `recommended` before and now: kicking a pebble (a kick on a stooped body leaning on a cane) and the stretch (the
    /// far arm alone goes up and the cane swings off the ground with the chest); a focus session's end plays a deep breath instead.
    public static let older = FigureActionTriggers(
        idleWait: 8...16,
        firstWait: 2...4,
        idle: [Pick("look_around", weight: 2), Pick("shift_weight", weight: 2), Pick("deep_breath", weight: 1.5), Pick("look_up_sky")],
        cues: [.focusEnded: "deep_breath", .longSeated: "seat_deep_breath"],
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

    /// The product's for an older body (age `old`): standing plays `FigureActionTriggers.older`. Resting and reading keep the
    /// product's tables: they sit on the ground, and only gestures of the chest, the neck and the head keep the seat (the stage
    /// refuses a standing pick over it, `FigureActionStage.keepsSeat(_:over:)`), which `older`'s standing picks are not. Their
    /// picks never reach with the near hand, which holds the cane (and when the seat lowers the shoulder, the hand with the cane
    /// turns forward until the cane's tip is on the ground: `RigSkeleton.holdArm`).
    public static let older = FigurePostureTriggers([
        "standing": .older, "resting": .resting, "reading": .reading,
    ])

    /// The tables a body of `age` plays: an older body (`old`) plays `older` where these are the product's (`recommended`);
    /// every other body, and any other tables, as they are.
    public func forAge(_ age: String?) -> FigurePostureTriggers {
        age == "old" && self == .recommended ? .older : self
    }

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
    /// The clip picked last, which the next draw leaves out (nil before the first).
    public private(set) var lastPick: String?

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

    /// The idle clip to play at `time`, if one is due (the schedule then waits for `rearm`), drawn by weight from the table's
    /// picks other than the one picked last (all of them when that one is the only clip).
    public mutating func pick(at time: Double) -> String? {
        guard let due, time >= due else { return nil }
        var choices = triggers.idle.filter { $0.weight > 0 && $0.weight.isFinite }
        if let lastPick, choices.contains(where: { $0.clip != lastPick }) { choices.removeAll { $0.clip == lastPick } }
        guard let last = choices.last else {
            self.due = nil
            return nil
        }
        self.due = nil
        isFresh = false
        let total = choices.reduce(0) { $0 + $1.weight }
        var r = random.next() * total
        var picked = last.clip
        for choice in choices {
            r -= choice.weight
            if r < 0 {
                picked = choice.clip
                break
            }
        }
        lastPick = picked
        return picked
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
