import Foundation

/// When the figure plays actions in the product: a table from what happens in the app to what the figure does, played over a
/// posture's held loop (`FigureActionStage.Program.posture(_:triggers:)`). Which posture plays which table is
/// `FigurePostureTriggers`; the product's tables are FigureRig's `FigurePacks` (by the figure's age, its energy and whether its body
/// is recovering from a workout; SceneRendering's `FigurePoseSources.packs`).
///
/// - **Idle**: while the figure idles in its hold with nothing else playing, it waits a time drawn uniformly from `idleWait`
///   (seconds), then plays one of `idle`, drawn by weight; the wait starts again when that action ends. The first wait of a stage,
///   and the first after the figure was away (the app in the background, the picture out of sight), is drawn from `firstWait`
///   instead when the table has one, so a glance at Home sees the figure do something within a few seconds. The draws are seeded
///   (`FigureIdleSchedule`), and no clip is drawn twice in a row while the table has another (10 November 2026). A table with a
///   `firstPick` plays that clip first (a walking stop's gesture, `FigureWalkBreaks`), then draws as usual.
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
        /// The person has just reported their energy in a check-in (the reading the picture draws is a new report: SceneEngine's
        /// `SpiritReading.observedAt`, the action pruning's section 10): the figure shows the band once, a yawn when tired.
        case energyReported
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
    /// The clip the stage's first idle action plays, whatever the draw (a walking stop's gesture); nil: drawn like the others.
    public var firstPick: String?

    public init(
        idleWait: ClosedRange<Double>, firstWait: ClosedRange<Double>? = nil, idle: [Pick], cues: [Cue: String] = [:],
        firstPick: String? = nil
    ) {
        self.idleWait = idleWait
        self.firstWait = firstWait
        self.idle = idle
        self.cues = cues
        self.firstPick = firstPick
    }

    /// Every clip the table names, in a fixed order (the first pick, the idle picks, then the cues by name).
    public var clips: [String] {
        (firstPick.map { [$0] } ?? []) + idle.map(\.clip) + Cue.allCases.compactMap { cues[$0] }
    }

    /// The clips the table names that `library` lacks; empty when the table can play.
    public func missingClips(in library: FigureClipLibrary) -> [String] {
        clips.filter { library[$0] == nil }
    }
}

/// Which trigger table each of the scene's postures plays over its clips (postures by their `Posture` raw values; a posture
/// without one only holds its loop). SceneRendering's `RigPoseSource` gives a posture's stage its table
/// (`FigureActionStage.Program.posture(_:triggers:)`) from the cell of `FigurePacks` the request falls in; two postures with the
/// same clips and the same table share one stage, so a change between them is no change at all; two of the same seat (resting and
/// reading on the ground) change over on one stage, which takes the new posture's table, and a new table on the same clips (a new
/// cell: the energy, the age or the recovery changed) is taken by the stage drawn, in place
/// (`FigureActionStage.change(to:triggers:)`).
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

    /// Every clip the tables name, once each, sorted.
    public var clips: [String] {
        Array(Set(tables.values.flatMap(\.clips))).sorted()
    }
}

/// The idle draws of a `FigureActionTriggers` table, seeded (mulberry32, as the player's blinks): when the next idle action is
/// due and which clip it is. Pure and deterministic: the same seed and calls give the same picks. A clip is not drawn twice in a
/// row while the table has another to draw (Roger, 9 November 2026: the figure should look alive, not stuck in one action). The
/// first pick is the table's `firstPick` when it has one.
public struct FigureIdleSchedule: Sendable, Equatable {
    public private(set) var triggers: FigureActionTriggers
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

    /// Draws from `table` from now on (a new cell on the same stage, `FigureActionStage.change(to:triggers:)`): the wait under way,
    /// the seeded stream and the clip picked last are kept, so the change neither hurries nor delays the next pick and does not
    /// repeat the last one.
    public mutating func retable(_ table: FigureActionTriggers) {
        triggers = table
    }

    /// The idle clip to play at `time`, if one is due (the schedule then waits for `rearm`): the table's `firstPick` when none has
    /// been picked yet, else drawn by weight from the table's picks other than the one picked last (all of them when that one is
    /// the only clip).
    public mutating func pick(at time: Double) -> String? {
        guard let due, time >= due else { return nil }
        if lastPick == nil, let first = triggers.firstPick {
            self.due = nil
            isFresh = false
            lastPick = first
            return first
        }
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

/// Finds a trigger table's cues in what the scene draws, frame by frame, each from the moment it happened and only within its
/// window of it, once per moment: `focusEnded` for each focus session's end (SceneRendering's `SceneRenderContext.focusEnd`, the
/// same moment the walk's stretch after a session starts from), within `focusEndWindow` seconds; `energyReported` for each new
/// energy report the picture draws (the reported reading's `observedAt`), within `energyReportWindow` seconds, so a check-in shows
/// once and an old one (Home opened later) never does. Pure; feed it every frame's request.
public struct FigureCueDetector: Sendable, Equatable {
    /// How long after a session's end (s) it is still cued: an end first seen later (Home opened minutes after the session
    /// ended) is not, as the stretch it asks for would long be over.
    public let focusEndWindow: Double
    /// How long after a check-in's report (s) it is still cued: long enough for the check-in's refresh to bring the new reading to
    /// Home, short enough that a report seen on a later visit is not.
    public let energyReportWindow: Double
    var lastFocusEnd: Double?
    var lastEnergyReport: Double?

    /// The windows the product cues with (s; `RigPoseSource.cueLifetime` and `energyReportWindow` read these, one value each, since
    /// 20 November 2026: the outside review's F-25).
    public static let defaultFocusEndWindow: Double = 10
    public static let defaultEnergyReportWindow: Double = 30

    public init(focusEndWindow: Double = defaultFocusEndWindow, energyReportWindow: Double = defaultEnergyReportWindow) {
        self.focusEndWindow = focusEndWindow
        self.energyReportWindow = energyReportWindow
    }

    /// The cues at `time`, given when the focus session shown last ended (nil: none, or one still running) and when the energy
    /// report the picture draws was made (nil: the reading is not a report).
    public mutating func observe(time: Double, focusEnd: Double?, energyReport: Double? = nil) -> [FigureActionTriggers.Cue] {
        var cues: [FigureActionTriggers.Cue] = []
        if let end = focusEnd, end.isFinite, end != lastFocusEnd, time >= end {
            lastFocusEnd = end
            if time - end <= focusEndWindow { cues.append(.focusEnded) }
        }
        if let report = energyReport, report.isFinite, report != lastEnergyReport, time >= report {
            lastEnergyReport = report
            if time - report <= energyReportWindow { cues.append(.energyReported) }
        }
        return cues
    }
}
