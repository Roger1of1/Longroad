import Foundation

/// The energy a pack reads: SceneEngine's `SpiritBand` (high, steady, low, drained), mirrored here because FigureRig imports only
/// Foundation (SceneRendering's `RigPoseSource` maps one to the other; an unknown reading draws steady, as the picture does). The
/// packs have two columns: **fine** (high, steady) and **tired** (low, drained); drained only makes the walking stops come sooner
/// and last longer than low, and the check-in's tell (`FigureActionTriggers.Cue.energyReported`) tells high from steady.
public enum FigureEnergy: String, Sendable, Hashable, CaseIterable {
    case high
    case steady
    case low
    case drained

    /// Whether the band is in the tired column (low, drained).
    public var isTired: Bool { self == .low || self == .drained }
}

/// One cell of the packs: the age the figure is drawn at, its energy, and whether its body is recovering from a workout
/// (SceneEngine's `SceneParameters.recovering`).
public struct FigurePackCell: Sendable, Hashable {
    /// The pack's age: `child` (a child day), `young` (the reference figure with no level: the child pack without its child-only
    /// picks), `middle` (the grown-up), `old` (the older man with the cane).
    public var age: FigureAge
    public var energy: FigureEnergy
    public var recovering: Bool

    public init(age: FigureAge, energy: FigureEnergy, recovering: Bool = false) {
        self.age = age
        self.energy = energy
        self.recovering = recovering
    }

    /// Every cell, youngest first, then by energy, at rest before recovering.
    public static let all: [FigurePackCell] = FigureAge.allCases.flatMap { age in
        FigureEnergy.allCases.flatMap { energy in [false, true].map { FigurePackCell(age: age, energy: energy, recovering: $0) } }
    }

    /// The pack a body plays on a day of `level` (the day's age, nil with no level): the pack follows the body drawn, so what is
    /// seen matches what it does. The grown-up plays `middle` and the older man `old`, whatever the level (a family drawn at a
    /// nearer age plays that body's pack); the reference, and any younger body, plays `child` on a child day and `young` otherwise
    /// (no level: no record, a sketch, illustrations; or a level its family has no painting for).
    public static func age(body: FigureBody, level: FigureAge?) -> FigureAge {
        switch body.age.flatMap(FigureAge.init(rawValue:)) {
        case .old: .old
        case .middle: .middle
        case .child, .young, nil: level == .child ? .child : .young
        }
    }
}

/// The product's packs of actions (the action pruning, `docs/research/2026-11-14-action-pruning.md` section 10, 14 November 2026):
/// for each cell (`FigurePackCell`) the trigger table each posture of clips plays over its hold (`triggers(for:)`) and the walk's
/// stops (`walkBreaks(for:)`; nil: the walk alone). Roger, 14 November 2026: only actions that show the body's state, a pack of
/// its own for each age, nothing that reads as sad or unwell ("得给不同年龄段分出真正有意义的走路的姿势包与相对应的交互体验"); and,
/// from 9 November 2026, a figure that never looks stuck ("不够在手机里活动度，感觉有时候卡住了也不确定"), so every standing cell has at
/// least three picks (with "never the same clip twice in a row", two would strictly alternate) and picks within 1–3 s of Home
/// showing the figure.
///
/// **Standing** (weights after the clip; waits: a first pick within 1–3 s, then every 3–8 s, the tired column 4–9 s, the older
/// man a second calmer):
///
/// | Age | Fine (high, steady) | Tired (low, drained) |
/// | --- | --- | --- |
/// | child | `shift_weight` 2, `deep_breath`, `stretch` 0.5, `bounce_toes` | `yawn`, `shift_weight`, `deep_breath` |
/// | young (no level) | the child's without `bounce_toes` | the child's |
/// | middle | `shift_weight` 2, `deep_breath`, `shoulder_roll` | `hand_on_back`, `yawn`, `deep_breath`, `shift_weight` |
/// | old | `shift_weight` 2, `deep_breath`, `cane_rest` | `deep_breath`, `cane_rest`, `shift_weight`, `yawn` |
/// | recovering (any column) | `hands_on_knees_once` (the first pick), `wipe_sweat`, `deep_breath` | the same |
/// | old, recovering | `deep_breath`, `cane_rest`, `wipe_sweat` | the same |
///
/// The older man's yawn and brow wipe reach with the far hand only and were measured with the cane (its tip stays on the ground,
/// `PacksTests.caneBodyClips`); `wipe_sweat` gives his recovering cell the third pick section 10's two (`deep_breath`, `cane_rest`)
/// left it short of. Section 10's hands on the knees plays as `hands_on_knees_once` (15 November 2026): the library's
/// `hands_on_knees` held an inner loop (0.9–3.1 s), so as a pick it would have kept the figure bent over for good (a posture
/// releases only its own hold), and its near hand's knee target came in over four frames from where the arm's keys had swung the
/// hand, about 100 PSD px away, a 31 PSD px change of step in one frame, over the calm-hands limit of about 2 pt (Roger, 10 November
/// 2026; `HomeLivelyTests.picksOverTheHold`). The one-shot plays its two heavy breaths once and stands up, its palms sliding down the
/// thighs to the knees and back up as the targets' weights fade in and out, the arms keyed where the targets hold them (the loop
/// stays bundled for the goldens). It is the recovering stand's first pick, so a glance at Home soon after a workout finds the
/// figure bent over catching its breath, then drawn by weight with the others. Not the older man's: his near hand holds the cane
/// (`RigSkeleton.holdArm`), so only his far hand could reach a knee, and the bend on top of his stoop folds him over the cane (on
/// the steepest tier the cane crosses the line of his spine for over a second); his pause on the cane (`cane_rest`) is his.
///
/// **Seated** (the ground seat, every age; its own loop drifts the gaze, leans and slides a hand; waits 2–5 s, then every 5–12 s,
/// tired 6–12 s): resting `seat_deep_breath` (tired: with `seat_doze`; section 10's `seat_yawn` waits, see `waiting`); reading
/// `read_glance_up` 2, `seat_deep_breath` (tired: with `seat_yawn`, never a doze over the person's own reading).
///
/// **Cues** on every table: `focusEnded` a stretch (old: a deep breath) on a standing hold; `energyReported`, the check-in's tell:
/// tired a yawn (reading, `seat_yawn`; resting nothing while `seat_yawn` waits), high a stretch (old: `cane_rest`; seated nothing,
/// a stretch starts from the stand), steady nothing.
///
/// **Walking** (`FigureWalkBreaks`): the child walks on (fine) or stops now and then for a deep breath (tired); the grown-up stops
/// with a hand on his lower back, rarely when fine, sooner and longer when tired; the older man pauses on his cane and now and then
/// sits down on the ground, sooner and longer when tired, drained sooner and longer than low.
public struct FigurePacks: Sendable, Hashable {
    /// The tables of each cell, and a table set for any cell not listed.
    let tables: [FigurePackCell: FigurePostureTriggers]
    let otherTables: FigurePostureTriggers?
    /// The walking stops of each cell, and of any cell not listed.
    let breaks: [FigurePackCell: FigureWalkBreaks]
    let otherBreaks: FigureWalkBreaks?

    init(
        tables: [FigurePackCell: FigurePostureTriggers], otherTables: FigurePostureTriggers? = nil,
        breaks: [FigurePackCell: FigureWalkBreaks] = [:], otherBreaks: FigureWalkBreaks? = nil
    ) {
        self.tables = tables
        self.otherTables = otherTables
        self.breaks = breaks
        self.otherBreaks = otherBreaks
    }

    /// The tables a cell plays, by posture.
    public func triggers(for cell: FigurePackCell) -> FigurePostureTriggers? {
        tables[cell] ?? otherTables
    }

    /// The stops a cell's walk makes; nil: it walks on.
    public func walkBreaks(for cell: FigurePackCell) -> FigureWalkBreaks? {
        breaks[cell] ?? otherBreaks
    }

    /// The same tables (and stops) for every cell: a DEBUG preview's, and the tests' of the stage and the pose source.
    public static func fixed(_ triggers: FigurePostureTriggers, breaks: FigureWalkBreaks? = nil) -> FigurePacks {
        FigurePacks(tables: [:], otherTables: triggers, breaks: [:], otherBreaks: breaks)
    }

    /// Every clip any cell names (its tables and its stops), once each, sorted.
    public var clips: [String] {
        var names = Set<String>()
        for table in Array(tables.values) + (otherTables.map { [$0] } ?? []) { names.formUnion(table.clips) }
        for stops in Array(breaks.values) + (otherBreaks.map { [$0] } ?? []) { names.formUnion(stops.clips) }
        return names.sorted()
    }

    /// The product's (section 10's matrix with its starting weights; the waits above).
    public static let product: FigurePacks = {
        var tables: [FigurePackCell: FigurePostureTriggers] = [:]
        var breaks: [FigurePackCell: FigureWalkBreaks] = [:]
        for cell in FigurePackCell.all {
            tables[cell] = ProductPacks.triggers(cell)
            breaks[cell] = ProductPacks.walkBreaks(cell)
        }
        return FigurePacks(tables: tables, breaks: breaks)
    }()

    /// The clips section 10 counts as showing the body's state: every clip a product table or stop names is one of them (the
    /// stands' and the seats' own loops besides).
    public static let bodyStateClips: Set<String> = [
        "shift_weight", "deep_breath", "stretch", "bounce_toes", "yawn", "shoulder_roll", "hand_on_back", "cane_rest", "wipe_sweat",
        "hands_on_knees", "hands_on_knees_once", "seat_deep_breath", "seat_yawn", "seat_doze", "read_glance_up", "sit_ground_down",
        "sit_ground_idle", "sit_ground_up",
    ]

    /// Clips section 10 names that no table plays yet, each with the reason (see the type doc): back in their cells once fixed.
    public static let waiting: [String: String] = [
        "seat_yawn": "over the resting seat on the steepest slope tier (18°) the near arm's fold tears open, up to 153 PSD px at the "
            + "hand's way to the mouth (2 px on the other tiers and over the reading seat): kept over the reading seat only",
    ]

    /// The clips the audit retired from every table (section 2: a pose for its own sake, a mood, a social gesture or the view),
    /// with the two it reworked out of the tables (`kick_stone`, whose stone is never drawn, became `bounce_toes`; `scratch_head`
    /// waits for her hand). They stay in the bundle: FigureRig's goldens and the DEBUG previews play them.
    public static let retired: Set<String> = [
        "nod", "shrug", "wave", "look_up_sky", "shade_eyes", "look_around", "cheer", "crouch_tie_shoe", "pick_up", "step_forward",
        "step_back", "sit_down", "sit_idle", "stand_up", "sit_look_around", "sit_stretch_legs", "seat_look_up", "seat_look_around",
        "kick_stone", "scratch_head",
    ]
}

/// The product's cells, written out (section 10).
enum ProductPacks {
    typealias Pick = FigureActionTriggers.Pick

    static func triggers(_ cell: FigurePackCell) -> FigurePostureTriggers {
        FigurePostureTriggers(["standing": standing(cell), "resting": resting(cell), "reading": reading(cell)])
    }

    /// The recovering stand's first pick (not the older man's): bent over, the hands on the knees, two heavy breaths, then up.
    static let recoveringFirst = "hands_on_knees_once"

    /// The standing cell's first pick: the hands on the knees when recovering (the older man none), else drawn like the others.
    static func standingFirstPick(_ cell: FigurePackCell) -> String? {
        cell.recovering && cell.age != .old ? recoveringFirst : nil
    }

    /// The standing cell's picks (at least three in every cell).
    static func standingPicks(_ cell: FigurePackCell) -> [Pick] {
        let tired: Bool = cell.energy.isTired
        if cell.recovering {
            if cell.age == .old { return [Pick("deep_breath"), Pick("cane_rest"), Pick("wipe_sweat")] }
            return [Pick(recoveringFirst), Pick("wipe_sweat"), Pick("deep_breath")]
        }
        switch cell.age {
        case .child, .young:
            if tired { return [Pick("yawn"), Pick("shift_weight"), Pick("deep_breath")] }
            let picks: [Pick] = [Pick("shift_weight", weight: 2), Pick("deep_breath"), Pick("stretch", weight: 0.5)]
            return cell.age == .child ? picks + [Pick("bounce_toes")] : picks
        case .middle:
            if tired { return [Pick("hand_on_back"), Pick("yawn"), Pick("deep_breath"), Pick("shift_weight")] }
            return [Pick("shift_weight", weight: 2), Pick("deep_breath"), Pick("shoulder_roll")]
        case .old:
            if tired { return [Pick("deep_breath"), Pick("cane_rest"), Pick("shift_weight"), Pick("yawn")] }
            return [Pick("shift_weight", weight: 2), Pick("deep_breath"), Pick("cane_rest")]
        }
    }

    static func standing(_ cell: FigurePackCell) -> FigureActionTriggers {
        // The older man a second calmer; the tired column (not while recovering) a second slower.
        let calm: Double = cell.age == .old ? 1 : 0
        let slower: Double = cell.energy.isTired && !cell.recovering ? 1 : 0
        let lower: Double = 3 + calm + slower
        let upper: Double = 8 + calm + slower
        let idleWait: ClosedRange<Double> = lower...upper
        return FigureActionTriggers(
            idleWait: idleWait, firstWait: 1...3, idle: standingPicks(cell), cues: cues(cell, seated: false),
            firstPick: standingFirstPick(cell)
        )
    }

    static func resting(_ cell: FigurePackCell) -> FigureActionTriggers {
        // (Section 10's `seat_yawn` waits over the resting seat: `FigurePacks.waiting`.)
        let picks: [Pick] = cell.energy.isTired ? [Pick("seat_deep_breath"), Pick("seat_doze")] : [Pick("seat_deep_breath")]
        return FigureActionTriggers(
            idleWait: seatedWait(cell), firstWait: 2...5, idle: picks, cues: cues(cell, seated: true, seatedYawn: false)
        )
    }

    static func reading(_ cell: FigurePackCell) -> FigureActionTriggers {
        var picks: [Pick] = [Pick("read_glance_up", weight: 2), Pick("seat_deep_breath")]
        if cell.energy.isTired { picks.append(Pick("seat_yawn")) }
        return FigureActionTriggers(
            idleWait: seatedWait(cell), firstWait: 2...5, idle: picks, cues: cues(cell, seated: true, seatedYawn: true)
        )
    }

    static func seatedWait(_ cell: FigurePackCell) -> ClosedRange<Double> {
        cell.energy.isTired ? 6...12 : 5...12
    }

    /// The cues: the session's end on a standing hold, and the check-in's tell by band (`seatedYawn`: the seat plays `seat_yawn`;
    /// the resting seat does not while it waits, `FigurePacks.waiting`).
    static func cues(_ cell: FigurePackCell, seated: Bool, seatedYawn: Bool = true) -> [FigureActionTriggers.Cue: String] {
        var cues: [FigureActionTriggers.Cue: String] = [:]
        if !seated { cues[.focusEnded] = cell.age == .old ? "deep_breath" : "stretch" }
        switch cell.energy {
        case .low, .drained:
            if !seated { cues[.energyReported] = "yawn" } else if seatedYawn { cues[.energyReported] = "seat_yawn" }
        case .high where !seated: cues[.energyReported] = cell.age == .old ? "cane_rest" : "stretch"
        case .high, .steady: break
        }
        return cues
    }

    /// The walk's stops (`FigureWalkBreaks`; seconds, judgement on the research's compressed rhythm, section 10): about twice as
    /// often and twice as long tired as fine, drained sooner and longer than low. The first comes 3–8 s after Home shows the walk.
    static func walkBreaks(_ cell: FigurePackCell) -> FigureWalkBreaks? {
        let first: ClosedRange<Double> = 3...8
        switch (cell.age, cell.energy) {
        case (.child, .high), (.child, .steady), (.young, .high), (.young, .steady):
            return nil
        case (.child, .low), (.young, .low):
            return FigureWalkBreaks(first: first, every: 20...30, stops: [.init(.stand("deep_breath"))], rest: 0.5...1)
        case (.child, .drained), (.young, .drained):
            return FigureWalkBreaks(first: first, every: 10...16, stops: [.init(.stand("deep_breath"))], rest: 2...3)
        case (.middle, .high), (.middle, .steady):
            return FigureWalkBreaks(first: first, every: 36...54, stops: [.init(.stand("hand_on_back"))], rest: 0.5...1)
        case (.middle, .low):
            return FigureWalkBreaks(first: first, every: 18...27, stops: [.init(.stand("hand_on_back"))], rest: 1.5...2.5)
        case (.middle, .drained):
            return FigureWalkBreaks(first: first, every: 10...15, stops: [.init(.stand("hand_on_back"))], rest: 3...4)
        case (.old, .high), (.old, .steady):
            return FigureWalkBreaks(
                first: first, every: 30...45, stops: [.init(.stand("cane_rest"), weight: 2), .init(.sit)], rest: 0.5...1, seat: 6...9,
                seatTable: seatTable(tired: false)
            )
        case (.old, .low):
            return FigureWalkBreaks(
                first: first, every: 15...22, stops: [.init(.stand("cane_rest")), .init(.sit)], rest: 1...2, seat: 10...14,
                seatTable: seatTable(tired: true)
            )
        case (.old, .drained):
            return FigureWalkBreaks(
                first: first, every: 10...15, stops: [.init(.stand("cane_rest")), .init(.sit, weight: 2)], rest: 1.5...2.5,
                seat: 12...16, seatTable: seatTable(tired: true)
            )
        }
    }

    /// What the older man's seat plays on a walking stop: a deep breath (a seated yawn when tired once `seat_yawn` is fit for the
    /// resting seat on every tier, `FigurePacks.waiting`); no doze on a stop of a walk.
    static func seatTable(tired: Bool) -> FigureActionTriggers {
        FigureActionTriggers(idleWait: 5...12, firstWait: 1.5...3, idle: [Pick("seat_deep_breath")])
    }
}

/// The stops a walk makes (Roger, 14 November 2026: "老头走着要坐下来，然后中年人走着走着可能要扶一下腰，或者是休息一下"; the action
/// pruning's section 10): each stop is a temporary posture the pose source draws instead of the walk (SceneRendering's
/// `RigPoseSource`), through the posture changes it already makes, so no walking program of its own is needed: a stand stop is the
/// standing posture with the stop's gesture as its first pick (`standTable(_:cues:)`), a sit stop is the resting posture on the
/// ground (`sit_ground_down`, the seat, `sit_ground_up`) with `seatTable` over the seat. When they come is `FigureBreakSchedule`.
public struct FigureWalkBreaks: Sendable, Hashable {
    /// One kind of stop.
    public enum Stop: Sendable, Hashable {
        /// Stops and stands, plays the gesture, rests `rest` seconds on the stand, walks on.
        case stand(String)
        /// Sits down on the ground, stays seated `seat` seconds, gets up, walks on.
        case sit
    }

    /// A stop and its weight in a draw.
    public struct Choice: Sendable, Hashable {
        public var stop: Stop
        public var weight: Double

        public init(_ stop: Stop, weight: Double = 1) {
            self.stop = stop
            self.weight = weight
        }
    }

    /// Seconds from Home showing the walk to the first stop, drawn uniformly (unless the walk is found in a stop: `FigureBreakSchedule`).
    public var first: ClosedRange<Double>
    /// Seconds of walking between two stops, drawn uniformly.
    public var every: ClosedRange<Double>
    /// The stops, drawn by weight.
    public var stops: [Choice]
    /// Seconds a stand stop rests on the stand after its gesture, drawn uniformly.
    public var rest: ClosedRange<Double>
    /// Seconds a sit stop stays seated after sitting down, drawn uniformly.
    public var seat: ClosedRange<Double>
    /// What the seat plays over a sit stop (nil: the seat alone).
    public var seatTable: FigureActionTriggers?

    public init(
        first: ClosedRange<Double>, every: ClosedRange<Double>, stops: [Choice], rest: ClosedRange<Double> = 0.5...1,
        seat: ClosedRange<Double> = 6...9, seatTable: FigureActionTriggers? = nil
    ) {
        self.first = first
        self.every = every
        self.stops = stops
        self.rest = rest
        self.seat = seat
        self.seatTable = seatTable
    }

    /// The gestures of the stand stops, in the stops' order.
    public var gestures: [String] {
        stops.compactMap { choice -> String? in
            if case .stand(let clip) = choice.stop { return clip }
            return nil
        }
    }

    /// Whether any stop sits down.
    public var sits: Bool {
        stops.contains { $0.stop == .sit }
    }

    /// Every clip the stops name: the gestures, and with a sit stop the ground seat's chain and its table's clips.
    public var clips: [String] {
        var names: [String] = gestures
        if sits {
            names += [FigureActionStage.groundSitDown, FigureActionStage.groundSitIdle, "sit_ground_up"]
            names += seatTable?.clips ?? []
        }
        return names
    }

    /// How soon a stand stop's gesture starts once the stand is drawn on its own (s, after the posture change's blend).
    public static let standFirstWait: ClosedRange<Double> = 0.1...0.3

    /// The standing table of a stand stop: `clip` as the first pick, soon after the stand is reached (`standFirstWait`), and no
    /// other pick, so the stop rests on the stand's breath until the walk goes on; `cues` as the cell's standing table has them (a
    /// check-in's tell plays over the stop too).
    public static func standTable(_ clip: String, cues: [FigureActionTriggers.Cue: String] = [:]) -> FigureActionTriggers {
        FigureActionTriggers(idleWait: 60...60, firstWait: standFirstWait, idle: [], cues: cues, firstPick: clip)
    }
}

/// When a walk stops (`FigureWalkBreaks`), seeded (mulberry32, as the idle picks): an alternation of walking (`every`) and stops
/// (a stop drawn by weight, its length from its clips on the body, `Lengths`, and its drawn rest or seat). Pure and
/// deterministic: the same table, seed, start, lengths and calls give the same stops.
///
/// - **At a random phase** (`joining`): Home seen walking does not always start at the beginning of a walk. With the share of the
///   time the table keeps the figure stopped (`stoppedShare`), the schedule starts in a stop, from `time` (a glance then finds
///   the older man sitting down, or seated); otherwise the first stop comes after `first` (3–8 s). A walk shown after another
///   posture (not joining) always starts walking.
/// - **A new table** (`change(to:at:)`: the energy or the age changed while the figure walks): a stop under way ends as drawn and the
///   next comes from the new table; between stops, the next comes `first` after the change.
public struct FigureBreakSchedule: Sendable, Equatable {
    /// One stop: its kind and when it starts and ends (the caller's clock, s): from leaving the walk to walking on (a sit's
    /// getting up comes after `end`, as a posture's exit does).
    public struct Stop: Sendable, Equatable {
        public let stop: FigureWalkBreaks.Stop
        public let start: Double
        public let end: Double

        /// Whether `time` is within the stop.
        public func contains(_ time: Double) -> Bool { time >= start && time < end }
    }

    /// How long a stop's parts take on the body drawn.
    public struct Lengths: Sendable, Equatable {
        /// Seconds from the walk's last frame to the stop's first clip: the posture change's blend (and, on the stand, the stand
        /// table's first wait).
        public var lead: Double
        /// Each clip's seconds on the body (its duration at the body's tempo); a clip not listed takes none.
        public var clips: [String: Double]

        public init(lead: Double, clips: [String: Double]) {
            self.lead = lead
            self.clips = clips
        }

        /// The lengths of `breaks`'s clips in `library`, played on `body` (an older body plays clips slower, `FigureBody.tempo`).
        public init(lead: Double, breaks: FigureWalkBreaks, library: FigureClipLibrary, body: FigureBody) {
            let tempo: Double = body.isReference ? 1 : body.tempo
            var clips: [String: Double] = [:]
            for name in breaks.gestures + [FigureActionStage.groundSitDown] {
                if let clip = library[name] { clips[name] = clip.duration * tempo }
            }
            self.init(lead: lead, clips: clips)
        }

        func seconds(_ clip: String) -> Double {
            clips[clip].map { $0.isFinite ? max(0, $0) : 0 } ?? 0
        }
    }

    public private(set) var breaks: FigureWalkBreaks
    public let lengths: Lengths
    var random: Mulberry32
    /// The stop under way, or the next one.
    public private(set) var next: Stop

    /// Starting at `time` (when Home shows the walk); `joining`: at a random phase (type doc).
    public init(breaks: FigureWalkBreaks, seed: UInt32, time: Double, joining: Bool, lengths: Lengths) {
        self.breaks = breaks
        self.lengths = lengths
        random = Mulberry32(seed: seed)
        next = Stop(stop: .sit, start: .infinity, end: .infinity)
        let share: Double = Self.stoppedShare(breaks, lengths: lengths)
        if joining, random.next() < share {
            next = draw(at: time)
        } else {
            next = draw(at: time + random.uniform((breaks.first.lowerBound, breaks.first.upperBound)))
        }
    }

    /// The stop in force at `time`, or nil while the figure walks; stops that ended before `time` are passed (each followed by
    /// its walk and the next stop). A time before the current stop's start changes nothing.
    public mutating func stop(at time: Double) -> Stop? {
        guard time.isFinite else { return nil }
        var passed = 0
        while time >= next.end, passed < 100_000 {
            next = draw(at: next.end + random.uniform((breaks.every.lowerBound, breaks.every.upperBound)))
            passed += 1
        }
        return next.contains(time) ? next : nil
    }

    /// Takes `breaks` from `time` (type doc).
    public mutating func change(to breaks: FigureWalkBreaks, at time: Double) {
        guard breaks != self.breaks else { return }
        self.breaks = breaks
        if next.contains(time) { return }
        next = draw(at: time + random.uniform((breaks.first.lowerBound, breaks.first.upperBound)))
    }

    /// A stop drawn by weight, starting at `start`, with its rest or seat drawn.
    mutating func draw(at start: Double) -> Stop {
        let choices = breaks.stops.filter { $0.weight > 0 && $0.weight.isFinite }
        guard let last = choices.last else { return Stop(stop: .sit, start: .infinity, end: .infinity) }
        let total: Double = choices.reduce(0) { $0 + $1.weight }
        var r: Double = random.next() * total
        var picked: FigureWalkBreaks.Stop = last.stop
        for choice in choices {
            r -= choice.weight
            if r < 0 {
                picked = choice.stop
                break
            }
        }
        let length: Double
        switch picked {
        case .stand(let clip):
            length = lengths.lead + lengths.seconds(clip) + random.uniform((breaks.rest.lowerBound, breaks.rest.upperBound))
        case .sit:
            length = lengths.lead + lengths.seconds(FigureActionStage.groundSitDown)
                + random.uniform((breaks.seat.lowerBound, breaks.seat.upperBound))
        }
        return Stop(stop: picked, start: start, end: start + max(length, FigureActionStage.tick))
    }

    /// The share of the time `breaks` keeps a walk stopped on average (the mean stop over the mean walk and stop, the rest and the
    /// seat at their middles): the chance a glance finds the figure in a stop.
    public static func stoppedShare(_ breaks: FigureWalkBreaks, lengths: Lengths) -> Double {
        let choices = breaks.stops.filter { $0.weight > 0 && $0.weight.isFinite }
        let total: Double = choices.reduce(0) { $0 + $1.weight }
        guard total > 0 else { return 0 }
        func middle(_ range: ClosedRange<Double>) -> Double { (range.lowerBound + range.upperBound) / 2 }
        var weighted = 0.0
        for choice in choices {
            let length: Double
            switch choice.stop {
            case .stand(let clip): length = lengths.lead + lengths.seconds(clip) + middle(breaks.rest)
            case .sit: length = lengths.lead + lengths.seconds(FigureActionStage.groundSitDown) + middle(breaks.seat)
            }
            weighted += choice.weight * length
        }
        let mean: Double = weighted / total
        let walk: Double = middle(breaks.every)
        return mean + walk > 0 ? mean / (mean + walk) : 0
    }
}
