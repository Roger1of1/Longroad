import Foundation
import ModelEngine
import VitalsCore

/// The figure's daily age, as proposed in the design note `docs/plans/2026-11-10-figure-daily-age-design.md` (10 November 2026):
/// lab only. Nothing here is read by a shipped engine, the app or the widget; a production version would live in Insights
/// (design note, "Where it lives") and carry its own rules version.
///
/// Each morning, once last night has settled, a deterministic score is taken from what the engines already compute that day, every
/// part relative to the person's own normal:
/// - **night**: last night's heart against the person's lagged robust baseline (`DailyEngineOutput.baselineZ`, nights t−21…t−7):
///   ln RMSSD up is good, sleeping heart rate up is bad, breathing rate only counts when it is above usual;
/// - **sleep**: last night's duration and bedtime against the person's own usual (`FeatureDailyOutput.standardizedInnovation` of
///   `totalSleepTime` and `sleepOnsetShift`, whose DLMs know the person's workday and weekend pattern); only a later bedtime counts;
/// - **movement**: yesterday's steps against the person's own usual (the innovation of `steps` on the previous row).
///
/// The score ranks today among the person's own recent days (the last 56 calendar days that count, at least 21 of them): the best
/// quarter is a child's day, the hardest quarter an old person's day, the rest a middle-aged day. With fewer than 21 such days a
/// fixed cut on the score stands in. For people who record their cycle, a LUTEAL night's night part is read against their own
/// luteal nights (`cycleShift`). Overrides come first: an acute yellow night or a red night in the last seven, the person's own
/// "feeling unwell" mark (old), travel (middle). Override days do not enter the history.
public enum DailyAgeLevel: String, Sendable, CaseIterable, Comparable {
    case child
    case middle
    case old

    /// Ordinal from the hardest day to the best: old 0, middle 1, child 2.
    public var rank: Int {
        switch self {
        case .old: 0
        case .middle: 1
        case .child: 2
        }
    }

    public static func < (lhs: DailyAgeLevel, rhs: DailyAgeLevel) -> Bool { lhs.rank < rhs.rank }

    public var title: String {
        switch self {
        case .child: "Child"
        case .middle: "Middle"
        case .old: "Old"
        }
    }
}

/// One morning's inputs: everything the score reads, from one day of the engine's output (and the previous row's steps).
public struct DailyAgeInputs: Sendable, Equatable {
    /// Lagged robust baseline z of last night's ln RMSSD (nil on SDNN-only watches, in the cold start, or without a reading).
    public var hrvZ: Double?
    /// Lagged robust baseline z of last night's sleeping heart rate.
    public var rhrZ: Double?
    /// Lagged robust baseline z of last night's breathing rate.
    public var respiratoryZ: Double?
    /// Standardized innovation of last night's total sleep time against the person's own usual (clipped ±3 by the engine).
    public var sleepDurationZ: Double?
    /// Standardized innovation of last night's sleep onset (positive = later than usual).
    public var sleepOnsetZ: Double?
    /// Standardized innovation of yesterday's steps (the previous row's daytime).
    public var stepsZ: Double?
    public var labels: Set<ContextLabel>
    public var acuteIsYellow: Bool
    /// A confirmed red night in the last seven nights, today included (the report's "likely" period).
    public var recentRed: Bool

    public init(
        hrvZ: Double? = nil, rhrZ: Double? = nil, respiratoryZ: Double? = nil, sleepDurationZ: Double? = nil,
        sleepOnsetZ: Double? = nil, stepsZ: Double? = nil, labels: Set<ContextLabel> = [], acuteIsYellow: Bool = false,
        recentRed: Bool = false
    ) {
        self.hrvZ = hrvZ
        self.rhrZ = rhrZ
        self.respiratoryZ = respiratoryZ
        self.sleepDurationZ = sleepDurationZ
        self.sleepOnsetZ = sleepOnsetZ
        self.stepsZ = stepsZ
        self.labels = labels
        self.acuteIsYellow = acuteIsYellow
        self.recentRed = recentRed
    }
}

/// Why a day has the level it has, for the one plain line (design note, "Playfulness").
public enum DailyAgeReason: String, Sendable, CaseIterable, Comparable {
    /// The night's heart ran calmer than usual (child) or above usual (old).
    case nightHeart
    /// Slept longer (child) or shorter (old) than usual.
    case sleepLength
    /// Went to bed later than usual (old only).
    case lateBedtime
    /// Moved more (child) or less (old) than usual yesterday.
    case movement
    /// An ordinary day for this person (middle without a stand-out part).
    case usual
    /// Override: an acute yellow night or a red night in the last seven.
    case strain
    /// Override: the person marked feeling unwell.
    case unwell
    /// Override: travel.
    case travel

    public static func < (lhs: DailyAgeReason, rhs: DailyAgeReason) -> Bool {
        (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
    }
}

/// One rule: the score's weights and the level's split, history window and fallback. `proposed` is the design note's; the others
/// are the variants the preview compares it with.
public struct DailyAgeRule: Sendable, Hashable, Comparable {
    public let id: String
    public let title: String
    /// Weights of the night, sleep and movement parts (renormalized over the parts present).
    public let nightWeight: Double
    public let sleepWeight: Double
    public let movementWeight: Double
    /// Percentile cut points: below `lowerShare` old, at or above `upperShare` child.
    public let lowerShare: Double
    public let upperShare: Double
    /// Whether the level ranks today among the person's own days (false: the fixed cut every day).
    public let usesHistory: Bool
    /// Hysteresis on the percentile: leaving yesterday's child or old level needs this much past its cut point.
    public let hysteresis: Double
    /// Whether a LUTEAL night's night part is read against the person's own luteal nights (see `cycleShift`).
    public let cycleAdjusted: Bool
    /// Whether an acute yellow night or a red night in the last seven makes the day old (false: such a day is scored like any
    /// other and enters the history).
    public let strainOverride: Bool
    public let order: Int

    /// History window in calendar days, and the smallest history that is ranked against.
    public static let historyDays = 56
    public static let minimumHistory = 21
    /// The fallback's cut points on the score, before 21 days of history exist (and every day for a rule without history). The
    /// score leans negative (breathing and bedtime count only one way, sleep and steps are capped higher up), so the cuts sit at
    /// about the pooled quartiles of the preview's steady period.
    public static let fallbackChildCut = 0.25
    public static let fallbackOldCut = -0.50
    /// On a TRAINING night the night part's negative side counts half: a hard session is not neglect.
    public static let trainingNightFactor = 0.5
    /// The cycle adjustment needs this many luteal and other scored days with a night part in the history.
    public static let cycleMinimumDays = 7
    /// Clip of every z the score reads.
    public static let zClip = 3.0

    public static let proposed = DailyAgeRule(
        id: "A", title: "Proposed: night 0.45, sleep 0.35, movement 0.20; own 56 days, 25 / 50 / 25; cycle-adjusted",
        nightWeight: 0.45, sleepWeight: 0.35, movementWeight: 0.20, lowerShare: 0.25, upperShare: 0.75, usesHistory: true,
        hysteresis: 0, cycleAdjusted: true, strainOverride: true, order: 0
    )
    public static let hysteresisVariant = DailyAgeRule(
        id: "B", title: "A with hysteresis 0.10 on the percentile", nightWeight: 0.45, sleepWeight: 0.35, movementWeight: 0.20,
        lowerShare: 0.25, upperShare: 0.75, usesHistory: true, hysteresis: 0.10, cycleAdjusted: true, strainOverride: true,
        order: 1
    )
    public static let wideMiddle = DailyAgeRule(
        id: "C", title: "A with 20 / 60 / 20", nightWeight: 0.45, sleepWeight: 0.35, movementWeight: 0.20, lowerShare: 0.20,
        upperShare: 0.80, usesHistory: true, hysteresis: 0, cycleAdjusted: true, strainOverride: true, order: 2
    )
    public static let fixedThreshold = DailyAgeRule(
        id: "D", title: "A's score, the fixed cut every day (no own history, no cycle adjustment)", nightWeight: 0.45,
        sleepWeight: 0.35, movementWeight: 0.20, lowerShare: 0.25, upperShare: 0.75, usesHistory: false, hysteresis: 0,
        cycleAdjusted: false, strainOverride: true, order: 3
    )
    public static let nightOnly = DailyAgeRule(
        id: "E", title: "Night heart only; own 56 days, 25 / 50 / 25; cycle-adjusted", nightWeight: 1, sleepWeight: 0,
        movementWeight: 0, lowerShare: 0.25, upperShare: 0.75, usesHistory: true, hysteresis: 0, cycleAdjusted: true,
        strainOverride: true, order: 4
    )
    public static let withoutCycleAdjustment = DailyAgeRule(
        id: "F", title: "A without the cycle adjustment", nightWeight: 0.45, sleepWeight: 0.35, movementWeight: 0.20,
        lowerShare: 0.25, upperShare: 0.75, usesHistory: true, hysteresis: 0, cycleAdjusted: false, strainOverride: true, order: 5
    )
    public static let withoutStrainOverride = DailyAgeRule(
        id: "G", title: "A without the strain override (acute yellow and red scored like any day)", nightWeight: 0.45,
        sleepWeight: 0.35, movementWeight: 0.20, lowerShare: 0.25, upperShare: 0.75, usesHistory: true, hysteresis: 0,
        cycleAdjusted: true, strainOverride: false, order: 6
    )
    public static let all: [DailyAgeRule] = [
        .proposed, .hysteresisVariant, .wideMiddle, .fixedThreshold, .nightOnly, .withoutCycleAdjustment, .withoutStrainOverride,
    ]

    public static func < (lhs: DailyAgeRule, rhs: DailyAgeRule) -> Bool { lhs.order < rhs.order }
}

/// One morning's score: the composite and its parts (each already weighted, renormalized), or nil when the night left nothing to
/// score; and the override, if any.
public struct DailyAgeScore: Sendable, Equatable {
    public let value: Double?
    public let night: Double?
    public let sleepLength: Double?
    public let bedtime: Double?
    public let movement: Double?
    public let override: DailyAgeReason?

    /// Whether the day enters the person's history (scored, no override).
    public var countsInHistory: Bool { value != nil && override == nil }
}

/// How a day's level was decided.
public enum DailyAgeBasis: String, Sendable, CaseIterable {
    /// Ranked among the person's own days.
    case history
    /// The fixed threshold (fewer than 21 days of history, or a rule without history).
    case fallback
    /// An override (strain, unwell, travel).
    case override
}

/// One morning's result.
public struct DailyAgeDay: Sendable, Equatable {
    public let night: Int
    public let level: DailyAgeLevel
    public let basis: DailyAgeBasis
    public let reason: DailyAgeReason
    public let score: DailyAgeScore
    /// The percentile of today's score among the history (nil for the fallback and overrides).
    public let percentile: Double?
}

extension DailyAgeRule {

    private func clipped(_ value: Double, _ low: Double = -DailyAgeRule.zClip, _ high: Double = DailyAgeRule.zClip) -> Double {
        min(max(value, low), high)
    }

    /// The night part: HRV 0.4, sleeping heart rate 0.4, breathing rate (above usual only) 0.2, renormalized over what exists.
    func nightPart(_ inputs: DailyAgeInputs) -> Double? {
        var sum = 0.0
        var weight = 0.0
        if let z = inputs.hrvZ {
            sum += 0.4 * clipped(z)
            weight += 0.4
        }
        if let z = inputs.rhrZ {
            sum += 0.4 * -clipped(z)
            weight += 0.4
        }
        if let z = inputs.respiratoryZ {
            sum += 0.2 * -clipped(max(0, z))
            weight += 0.2
        }
        guard weight > 0 else { return nil }
        var part = sum / weight
        if part < 0, inputs.labels.contains(.training) {
            part *= DailyAgeRule.trainingNightFactor
        }
        return part
    }

    /// The sleep part's two pieces: duration 0.6 (longer than usual counts up to +1.5), a later bedtime −0.4 (earlier never
    /// counts). Nil when neither reading exists.
    func sleepParts(_ inputs: DailyAgeInputs) -> (length: Double, bedtime: Double)? {
        guard inputs.sleepDurationZ != nil || inputs.sleepOnsetZ != nil else { return nil }
        let lengthWeight = inputs.sleepDurationZ == nil ? 0.0 : 0.6
        let bedtimeWeight = inputs.sleepOnsetZ == nil ? 0.0 : 0.4
        let total = lengthWeight + bedtimeWeight
        let length = inputs.sleepDurationZ.map { lengthWeight * clipped($0, -2.5, 1.5) } ?? 0
        let bedtime = inputs.sleepOnsetZ.map { bedtimeWeight * -clipped(max(0, $0), 0, 2.5) } ?? 0
        return (length / total, bedtime / total)
    }

    func movementPart(_ inputs: DailyAgeInputs) -> Double? {
        inputs.stepsZ.map { clipped($0, -2.5, 1.5) }
    }

    /// The composite: weighted mean of the parts present; nil without a night or sleep part (movement alone does not score a day).
    public func score(_ inputs: DailyAgeInputs) -> DailyAgeScore {
        let override: DailyAgeReason?
        if strainOverride, inputs.acuteIsYellow || inputs.recentRed {
            override = .strain
        } else if inputs.labels.contains(.feelingUnwell) || inputs.labels.contains(.transientImmune) {
            override = .unwell
        } else if inputs.labels.contains(.travel) {
            override = .travel
        } else {
            override = nil
        }
        let night = nightWeight > 0 ? nightPart(inputs) : nil
        let sleep = sleepWeight > 0 ? sleepParts(inputs) : nil
        let movement = movementWeight > 0 ? movementPart(inputs) : nil
        guard night != nil || sleep != nil else {
            return DailyAgeScore(value: nil, night: nil, sleepLength: nil, bedtime: nil, movement: nil, override: override)
        }
        var weight: Double = 0
        if night != nil { weight += nightWeight }
        if sleep != nil { weight += sleepWeight }
        if movement != nil { weight += movementWeight }
        let nightTerm: Double? = night.map { nightWeight * $0 / weight }
        let lengthTerm: Double? = sleep.map { sleepWeight * $0.length / weight }
        let bedtimeTerm: Double? = sleep.map { sleepWeight * $0.bedtime / weight }
        let movementTerm: Double? = movement.map { movementWeight * $0 / weight }
        var value: Double = 0
        for term in [nightTerm, lengthTerm, bedtimeTerm, movementTerm] {
            value += term ?? 0
        }
        return DailyAgeScore(
            value: value, night: nightTerm, sleepLength: lengthTerm, bedtime: bedtimeTerm, movement: movementTerm, override: override
        )
    }

    /// The stand-out part for a child's or an old person's day: the largest contribution in the level's direction (ties in the
    /// order night, sleep length, bedtime, movement). A middle day is `usual`.
    static func reason(for level: DailyAgeLevel, score: DailyAgeScore) -> DailyAgeReason {
        if let override = score.override { return override }
        let parts: [(DailyAgeReason, Double?)] = [
            (.nightHeart, score.night), (.sleepLength, score.sleepLength), (.lateBedtime, score.bedtime), (.movement, score.movement),
        ]
        switch level {
        case .middle:
            return .usual
        case .child:
            var best: (DailyAgeReason, Double)?
            for case let (reason, value?) in parts where value > 0 && value > (best?.1 ?? 0) {
                best = (reason, value)
            }
            return best?.0 ?? .usual
        case .old:
            var worst: (DailyAgeReason, Double)?
            for case let (reason, value?) in parts where value < 0 && value < (worst?.1 ?? 0) {
                worst = (reason, value)
            }
            return worst?.0 ?? .usual
        }
    }

    /// The percentile of `value` among `history`: (count below + half the ties) / count.
    static func percentile(of value: Double, in history: [Double]) -> Double {
        var below = 0.0
        var ties = 0.0
        for score in history {
            if score < value { below += 1 } else if score == value { ties += 1 }
        }
        return (below + 0.5 * ties) / Double(history.count)
    }

    /// The level of a percentile, with hysteresis against yesterday's level when the rule has one.
    func level(percentile p: Double, previous: DailyAgeLevel?) -> DailyAgeLevel {
        let childCut = previous == .child ? upperShare - hysteresis : upperShare
        let oldCut = previous == .old ? lowerShare + hysteresis : lowerShare
        if p >= childCut { return .child }
        if p < oldCut { return .old }
        return .middle
    }

    func fallbackLevel(_ value: Double) -> DailyAgeLevel {
        if value >= DailyAgeRule.fallbackChildCut { return .child }
        if value <= DailyAgeRule.fallbackOldCut { return .old }
        return .middle
    }

    /// The cycle adjustment of a LUTEAL night (only people who record their cycle get the label): how much lower the person's
    /// night part runs on their own luteal nights than on their other nights in the history, added back (never subtracted), so a
    /// luteal night is read against the person's own luteal normal. Nil without enough of either kind of night.
    static func cycleShift(history: [HistoryEntry]) -> Double? {
        var luteal: [Double] = []
        var other: [Double] = []
        for entry in history {
            guard let night = entry.night else { continue }
            if entry.isLuteal { luteal.append(night) } else { other.append(night) }
        }
        guard luteal.count >= DailyAgeRule.cycleMinimumDays, other.count >= DailyAgeRule.cycleMinimumDays else { return nil }
        let lutealMean = luteal.reduce(0, +) / Double(luteal.count)
        let otherMean = other.reduce(0, +) / Double(other.count)
        return max(0, otherMean - lutealMean)
    }

    /// One day of the history: its calendar night, the score it was ranked with, its unadjusted night term, whether it was LUTEAL.
    struct HistoryEntry {
        let day: Int
        let value: Double
        let night: Double?
        let isLuteal: Bool
    }

    /// Runs the rule forward over one person's mornings (`night` = calendar day index, ascending). Mornings without a score and
    /// without an override get no level (no data). The history holds the scores of the last `historyDays` calendar days that count.
    public func run(_ mornings: [(night: Int, inputs: DailyAgeInputs)]) -> [DailyAgeDay] {
        var result: [DailyAgeDay] = []
        var history: [HistoryEntry] = []
        var previous: (night: Int, level: DailyAgeLevel)?
        for morning in mornings {
            history.removeAll { $0.day < morning.night - DailyAgeRule.historyDays }
            let raw = score(morning.inputs)
            let isLuteal = morning.inputs.labels.contains(.luteal)
            var score = raw
            if cycleAdjusted, isLuteal, raw.override == nil, let value = raw.value, let night = raw.night,
               let shift = Self.cycleShift(history: history), shift > 0 {
                score = DailyAgeScore(
                    value: value + shift, night: night + shift, sleepLength: raw.sleepLength, bedtime: raw.bedtime,
                    movement: raw.movement, override: nil
                )
            }
            let yesterday = previous.flatMap { $0.night == morning.night - 1 ? $0.level : nil }
            let day: DailyAgeDay
            if let override = score.override {
                let level: DailyAgeLevel = override == .travel ? .middle : .old
                day = DailyAgeDay(night: morning.night, level: level, basis: .override, reason: override, score: score, percentile: nil)
            } else if let value = score.value {
                if usesHistory, history.count >= DailyAgeRule.minimumHistory {
                    let p = Self.percentile(of: value, in: history.map(\.value))
                    let level = level(percentile: p, previous: yesterday)
                    day = DailyAgeDay(
                        night: morning.night, level: level, basis: .history, reason: Self.reason(for: level, score: score), score: score,
                        percentile: p
                    )
                } else {
                    let level = fallbackLevel(value)
                    day = DailyAgeDay(
                        night: morning.night, level: level, basis: .fallback, reason: Self.reason(for: level, score: score), score: score,
                        percentile: nil
                    )
                }
                history.append(HistoryEntry(day: morning.night, value: value, night: raw.night, isLuteal: isLuteal))
            } else {
                continue
            }
            result.append(day)
            previous = (morning.night, day.level)
        }
        return result
    }
}
