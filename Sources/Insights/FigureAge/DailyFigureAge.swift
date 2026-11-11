import Foundation
import ModelEngine
import VitalsCore

/// The figure's daily age: each morning, once last night has settled, one of three ages (`FigureAgeLevel`: child, middle, old)
/// that says how today compares with the person's **own** recent days, never with their real age, their body age or anyone else.
/// Design note `docs/plans/2026-11-10-figure-daily-age-design.md`, rule A, adopted by Roger on 10 November 2026; spec §10.2.
///
/// **Score** (`score(_:parameters:)`, note §4), from what the engines already compute each day, every part against the person's
/// own normal: 0.45 × last night's heart (the lagged robust baseline's z: ln RMSSD up is good, sleeping heart rate up is bad,
/// breathing counts only above usual; a TRAINING night's bad side counts half), 0.35 × last night's sleep (the DLM innovations of
/// sleep length, capped at +1.5, and of a later bedtime), 0.20 × yesterday's steps (the steps innovation of the previous row),
/// renormalized over the parts present. No score without a night or sleep part.
///
/// **Level** (`outcomes(_:parameters:)`, note §5): today's score ranked among the person's scored days without an override in the
/// previous 56 calendar days (at least 21): the best quarter child, the hardest quarter old, the middle half middle. Before 21 such
/// days, a fixed cut on the score. For people who record their cycle, a LUTEAL night's night part is read against their own luteal
/// nights. Overrides first, and their days never enter the history: an acute yellow night or a confirmed red night in the last
/// seven, then "feeling unwell", make the day old; travel makes it middle.
///
/// **Pure and deterministic.** No clock, calendar, random source or I/O: the same mornings give bit for bit the same outcomes. A
/// day is an integer index (the engine's `DailyEngineOutput.dayIndex` in the app and lr-inspect, the calendar night in the replay
/// lab), so "the previous 56 calendar days" are the 56 indices before today. The replay lab's variants (section 43) call this same
/// function with other `Parameters`; production passes `.production` only (`ShadowIsolationGuardTests`).
///
/// **Phase 1: shadow only.** The settlement records each cycle's first outcome (`FigureAgeShadow`, written by Ingestion's
/// `FigureAgeShadowLog`) and lr-inspect section 17 replays a copied store through it; nothing draws it, says it or notifies it.
public enum DailyFigureAge {

    /// The rules' version: the weights, clips, cuts, history, overrides and their order (`InsightsConstants.FigureAge`). Any change
    /// to them, or to how a morning's inputs are read, is a new version. Recorded in every `FigureAgeShadow`. Separate from
    /// `Insights.version`: no other data product reads it, and `DailyReport` does not carry it, so it rebuilds no stored report.
    /// 1.0.0 (10 November 2026): rule A of the design note, the replay lab's `daily-age preview 1` moved here unchanged.
    public static let version = "1.0.0"

    typealias Constants = InsightsConstants.FigureAge

    /// How far back today's outcome reaches, in days, when `Parameters.hysteresis` is 0 (production): today's history holds the
    /// days t−56…t−1, each of whose cycle adjustment reads the 56 days before it (back to t−112), and each of those days' strain
    /// override reads its last seven nights (back to t−118). So the mornings of t−118…t give today's outcome exactly
    /// (`DailyFigureAgeTests` checks it against the full history). With hysteresis every earlier day can matter.
    public static let lookbackDays = 2 * Constants.historyDays + Constants.redWindowNights - 1

    // MARK: - The level

    /// Runs the rule forward over one person's mornings (ascending `day`; a repeated day keeps its first morning). A morning with
    /// neither a score nor an override has no level and no outcome (the picture is the no-data sketch then, drawn at the middle
    /// age). The history holds the days of the last `historyDays` that count (scored, no override), each with the score it was
    /// ranked with.
    public static func outcomes(_ mornings: [Morning], parameters: Parameters = .production) -> [Outcome] {
        var result: [Outcome] = []
        var history: [HistoryEntry] = []
        var previous: (day: Int, level: FigureAgeLevel)?
        var lastDay: Int?
        var reference: [ReferenceNight] = []
        for original in mornings {
            if let lastDay, original.day <= lastDay { continue }
            lastDay = original.day
            var morning = original
            if parameters.heartReferenceWeight != 0 {
                reference.removeAll { $0.day < morning.day - Constants.recentReferenceNights }
                morning.inputs = referenced(original.inputs, against: reference, weight: parameters.heartReferenceWeight)
                if ReferenceNight.counts(original.inputs) {
                    reference.append(ReferenceNight(day: original.day, inputs: original.inputs))
                }
            }
            history.removeAll { $0.day < morning.day - Constants.historyDays }
            let raw = score(morning.inputs, parameters: parameters)
            let isLuteal = morning.inputs.labels.contains(.luteal)
            var score = raw
            var appliedShift: Double?
            if parameters.cycleAdjusted, isLuteal, raw.override == nil, let value = raw.value, let night = raw.night,
               let shift = cycleShift(history: history), shift > 0 {
                score = Score(
                    value: value + shift, night: night + shift, sleepLength: raw.sleepLength, bedtime: raw.bedtime,
                    movement: raw.movement, override: nil
                )
                appliedShift = shift
            }
            let yesterday = previous.flatMap { $0.day == morning.day - 1 ? $0.level : nil }
            let outcome: Outcome
            if parameters.strainDayScored, score.override == .strain {
                // Part C of the picture-combinations preregistration (lab only): the strain morning is ranked like any day,
                // never a child, and stays out of the history.
                outcome = strainScoredOutcome(
                    morning: morning, history: history, yesterday: yesterday, parameters: parameters
                )
                result.append(outcome)
                previous = (morning.day, outcome.level)
                continue
            }
            if let override = score.override {
                let level: FigureAgeLevel = override == .travel ? .middle : .old
                outcome = Outcome(
                    day: morning.day, level: level, basis: .override, reason: override, score: score, percentile: nil,
                    historyCount: history.count, cycleShift: nil
                )
            } else if let value = score.value {
                if parameters.usesHistory, history.count >= Constants.minimumHistory {
                    let p = percentile(of: value, in: history.map(\.value))
                    let level = level(percentile: p, previous: yesterday, parameters: parameters)
                    outcome = Outcome(
                        day: morning.day, level: level, basis: .history, reason: reason(for: level, score: score), score: score,
                        percentile: p, historyCount: history.count, cycleShift: appliedShift
                    )
                } else {
                    let level = fallbackLevel(value)
                    outcome = Outcome(
                        day: morning.day, level: level, basis: .fallback, reason: reason(for: level, score: score), score: score,
                        percentile: nil, historyCount: history.count, cycleShift: appliedShift
                    )
                }
                history.append(HistoryEntry(day: morning.day, value: value, night: raw.night, isLuteal: isLuteal))
            } else {
                continue
            }
            result.append(outcome)
            previous = (morning.day, outcome.level)
        }
        return result
    }

    /// Part C (`Parameters.strainDayScored`): a strain morning's level from its own score, never a child. An unwell or travel label
    /// decides the day as it would without the strain (old, middle); no score leaves the override's old day. The cycle adjustment
    /// is not applied (a strain morning's score is read as it is). Nothing enters the history.
    static func strainScoredOutcome(
        morning: Morning, history: [HistoryEntry], yesterday: FigureAgeLevel?, parameters: Parameters
    ) -> Outcome {
        var withoutStrain = parameters
        withoutStrain.strainOverride = false
        let scored = score(morning.inputs, parameters: withoutStrain)
        if let override = scored.override {
            let level: FigureAgeLevel = override == .travel ? .middle : .old
            return Outcome(
                day: morning.day, level: level, basis: .override, reason: override, score: scored, percentile: nil,
                historyCount: history.count, cycleShift: nil
            )
        }
        guard let value = scored.value else {
            let forced = score(morning.inputs, parameters: parameters)
            return Outcome(
                day: morning.day, level: .old, basis: .override, reason: .strain, score: forced, percentile: nil,
                historyCount: history.count, cycleShift: nil
            )
        }
        var level: FigureAgeLevel
        var percentile: Double?
        let basis: Basis
        if parameters.usesHistory, history.count >= Constants.minimumHistory {
            let p = Self.percentile(of: value, in: history.map(\.value))
            level = Self.level(percentile: p, previous: yesterday, parameters: parameters)
            percentile = p
            basis = .history
        } else {
            level = fallbackLevel(value)
            basis = .fallback
        }
        if level == .child { level = .middle }
        return Outcome(
            day: morning.day, level: level, basis: basis, reason: .strain, score: scored, percentile: percentile,
            historyCount: history.count, cycleShift: nil
        )
    }

    /// One night of part B's recent reference: its day and its three heart z's as the engine gave them.
    struct ReferenceNight: Sendable, Equatable {
        let day: Int
        let hrvZ: Double?
        let rhrZ: Double?
        let respiratoryZ: Double?

        init(day: Int, inputs: Inputs) {
            self.day = day
            hrvZ = finite(inputs.hrvZ)
            rhrZ = finite(inputs.rhrZ)
            respiratoryZ = finite(inputs.respiratoryZ)
        }

        /// A reference night: not acute yellow and no label the engine's lagged baseline excludes (spec §7.1).
        static func counts(_ inputs: Inputs) -> Bool {
            !inputs.acuteIsYellow && inputs.labels.isDisjoint(with: EngineParameters.Baseline.excludedLabels)
        }
    }

    /// Part B (`Parameters.heartReferenceWeight`): each heart z minus `weight` × its mean over the reference nights (the previous
    /// `recentReferenceNights` calendar days; at least `recentReferenceMinimum` finite values, else that z is no reading).
    static func referenced(_ inputs: Inputs, against reference: [ReferenceNight], weight: Double) -> Inputs {
        func shifted(_ z: Double?, _ values: [Double]) -> Double? {
            guard let z = finite(z), values.count >= Constants.recentReferenceMinimum else { return nil }
            let mean = values.reduce(0, +) / Double(values.count)
            return z - weight * mean
        }
        var result = inputs
        result.hrvZ = shifted(inputs.hrvZ, reference.compactMap(\.hrvZ))
        result.rhrZ = shifted(inputs.rhrZ, reference.compactMap(\.rhrZ))
        result.respiratoryZ = shifted(inputs.respiratoryZ, reference.compactMap(\.respiratoryZ))
        return result
    }

    /// The outcome of the last morning of `mornings` (today), or nil when today has no level (no score and no override) or there is
    /// no morning. With `.production` the mornings of the last `lookbackDays + 1` days are enough.
    public static func today(_ mornings: [Morning], parameters: Parameters = .production) -> Outcome? {
        guard let today = mornings.last?.day, let last = outcomes(mornings, parameters: parameters).last, last.day == today else {
            return nil
        }
        return last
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

    /// The level of a percentile, with hysteresis against yesterday's level when the parameters have one (production: none).
    static func level(percentile p: Double, previous: FigureAgeLevel?, parameters: Parameters) -> FigureAgeLevel {
        let childCut = previous == .child ? parameters.childFromShare - parameters.hysteresis : parameters.childFromShare
        let oldCut = previous == .old ? parameters.oldBelowShare + parameters.hysteresis : parameters.oldBelowShare
        if p >= childCut { return .child }
        if p < oldCut { return .old }
        return .middle
    }

    /// The fixed cut before `minimumHistory` days of history (and every day for parameters without history).
    static func fallbackLevel(_ value: Double) -> FigureAgeLevel {
        if value >= Constants.fallbackChildFrom { return .child }
        if value <= Constants.fallbackOldAtMost { return .old }
        return .middle
    }

    /// The stand-out part for a child's or an old day: the largest contribution in the level's direction (ties in the order night,
    /// sleep length, bedtime, movement); the override's own reason on an override day; `usual` on a middle day.
    static func reason(for level: FigureAgeLevel, score: Score) -> Reason {
        if let override = score.override { return override }
        let parts: [(Reason, Double?)] = [
            (.nightHeart, score.night), (.sleepLength, score.sleepLength), (.lateBedtime, score.bedtime), (.movement, score.movement),
        ]
        switch level {
        case .middle:
            return .usual
        case .child:
            var best: (Reason, Double)?
            for case let (reason, value?) in parts where value > 0 && value > (best?.1 ?? 0) {
                best = (reason, value)
            }
            return best?.0 ?? .usual
        case .old:
            var worst: (Reason, Double)?
            for case let (reason, value?) in parts where value < 0 && value < (worst?.1 ?? 0) {
                worst = (reason, value)
            }
            return worst?.0 ?? .usual
        }
    }

    /// One day of the history: its day, the score it was ranked with (after any cycle adjustment), its unadjusted night part and
    /// whether its night was LUTEAL.
    struct HistoryEntry: Sendable, Equatable {
        let day: Int
        let value: Double
        let night: Double?
        let isLuteal: Bool
    }

    /// The cycle adjustment of a LUTEAL night (only people who record their cycle get the label): how much lower the person's
    /// unadjusted night part runs on their own luteal nights than on their other nights in the history, added back (never
    /// subtracted), so a luteal night is read against the person's own luteal normal. Nil without `cycleMinimumDays` of each.
    static func cycleShift(history: [HistoryEntry]) -> Double? {
        var luteal: [Double] = []
        var other: [Double] = []
        for entry in history {
            guard let night = entry.night else { continue }
            if entry.isLuteal { luteal.append(night) } else { other.append(night) }
        }
        guard luteal.count >= Constants.cycleMinimumDays, other.count >= Constants.cycleMinimumDays else { return nil }
        let lutealMean = luteal.reduce(0, +) / Double(luteal.count)
        let otherMean = other.reduce(0, +) / Double(other.count)
        return max(0, otherMean - lutealMean)
    }
}
