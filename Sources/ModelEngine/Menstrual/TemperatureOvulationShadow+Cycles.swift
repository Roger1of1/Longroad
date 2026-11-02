import Foundation
import VitalsCore

extension TemperatureOvulationShadow {

    /// How the temperature-anchored window labels a cycle's scored nights against a calendar rule.
    public struct LabelComparison: Sendable, Equatable {
        /// Scored nights the calendar rule labels LUTEAL.
        public let calendarLuteal: Int
        /// Scored nights in the temperature-anchored window.
        public let temperatureLuteal: Int
        /// Scored nights the calendar labels LUTEAL and the temperature window does not.
        public let removed: Int
        /// Scored nights in the temperature window the calendar does not label LUTEAL.
        public let added: Int

        public init(calendarLuteal: Int, temperatureLuteal: Int, removed: Int, added: Int) {
            self.calendarLuteal = calendarLuteal
            self.temperatureLuteal = temperatureLuteal
            self.removed = removed
            self.added = added
        }

        /// Scored nights whose LUTEAL label would flip.
        public var flipped: Int { removed + added }
    }

    /// One completed cycle of the stored history.
    public struct CycleResult: Sendable, Equatable {
        /// The period start and the next one (local midnights, `CycleModel.periodStarts`).
        public let start: Date
        public let nextStart: Date
        /// Nights from `start` to `nextStart`.
        public let length: Int
        /// The expected length the window scales with: the median of the up to six logged cycles before `start` when there are at
        /// least three (the anchored rule's as-of length), otherwise the profile's cycle length (production's); nil with neither.
        public let expectedLength: Int?
        /// The row indices of the cycle's nights.
        public let rows: Range<Int>
        /// Scored nights (detector-eligible rows) in the cycle.
        public let scoredNights: Int
        /// Nights the detector reads: eligible for the baseline, with a temperature.
        public let temperatureNights: Int
        /// The fever guard's bound for this cycle, bpm (`guardBound(before:)`, from the cycles before it).
        public let guardBound: Double
        public let detection: Detection
        /// The first night (0 = cycle day 1) carrying production's LUTEAL label (`FeatureRow.labels`, `MenstrualTuning.production`'s
        /// rule); nil when none does.
        public let productionLutealStart: Int?
        /// The first night `CycleModel`'s anchored rule (R-P7-17, not adopted) places in its luteal window; nil when none.
        public let anchoredLutealStart: Int?
        /// Against production's labels; nil without a shift (the calendar label would stay).
        public let production: LabelComparison?
        /// Against the anchored rule; nil without a shift.
        public let anchored: LabelComparison?
        /// The cycle's sleeping RHR, for the amplitude.
        public let rhr: CycleRHR

        public init(
            start: Date, nextStart: Date, length: Int, expectedLength: Int?, rows: Range<Int>, scoredNights: Int,
            temperatureNights: Int, guardBound: Double, detection: Detection, productionLutealStart: Int?, anchoredLutealStart: Int?,
            production: LabelComparison?, anchored: LabelComparison?, rhr: CycleRHR
        ) {
            self.start = start
            self.nextStart = nextStart
            self.length = length
            self.expectedLength = expectedLength
            self.rows = rows
            self.scoredNights = scoredNights
            self.temperatureNights = temperatureNights
            self.guardBound = guardBound
            self.detection = detection
            self.productionLutealStart = productionLutealStart
            self.anchoredLutealStart = anchoredLutealStart
            self.production = production
            self.anchored = anchored
            self.rhr = rhr
        }

        /// The shift night minus production's first LUTEAL night (positive: the temperature places the luteal phase later).
        public var productionDisagreement: Int? {
            guard let shift = detection.shift, let start = productionLutealStart else { return nil }
            return shift.day - start
        }

        /// The shift night minus the anchored rule's first luteal night.
        public var anchoredDisagreement: Int? {
            guard let shift = detection.shift, let start = anchoredLutealStart else { return nil }
            return shift.day - start
        }

        /// The temperature-anchored LUTEAL label of a night of this cycle (0 = cycle day 1); nil without a shift.
        public func temperatureLuteal(day: Int) -> Bool? {
            detection.shift.map { day >= $0.day && day < length }
        }
    }

    /// The stored history's completed cycles and the amplitude over them.
    public struct Analysis: Sendable, Equatable {
        /// Oldest first.
        public let cycles: [CycleResult]
        public let amplitude: Amplitude

        public init(cycles: [CycleResult], amplitude: Amplitude) {
            self.cycles = cycles
            self.amplitude = amplitude
        }
    }

    /// The analysis of `rows` (production's labelled rows, in index order) against `cycle`: every completed cycle
    /// (`CycleModel.completedCycles`: both starts logged, 20–45 nights, not starting in a reproductive gate) whose next start is
    /// no later than the last row's night.
    public static func analyze(rows: [FeatureRow], cycle: CycleModel) -> Analysis {
        guard let lastRow = rows.last else { return Analysis(cycles: [], amplitude: amplitude([])) }
        let nights = rows.map(CycleModel.nightDate(of:))
        let completed = cycle.completedCycles(nextStartOnOrBefore: CycleModel.nightDate(of: lastRow))
        var results: [CycleResult] = []
        var lower = 0
        for item in completed {
            while lower < nights.count, CycleModel.days(from: item.start, to: nights[lower]) < 0 { lower += 1 }
            var upper = lower
            while upper < nights.count, CycleModel.days(from: item.nextStart, to: nights[upper]) < 0 { upper += 1 }
            let bound = guardBound(before: results.map(\.rhr))
            results.append(result(item, rows: rows, nights: nights, range: lower..<upper, cycle: cycle, guardBound: bound))
            lower = upper
        }
        return Analysis(cycles: results, amplitude: amplitude(results.map(\.rhr)))
    }

    /// Production's rows with LUTEAL moved, in every cycle with a shift, to the temperature-anchored window (the counterfactual
    /// lr-inspect replays): rows from the shift night to the night before the next period carry it, the cycle's other rows lose it.
    /// Rows outside those cycles, and rows `isPlaceholder` names (production labels only real rows), are unchanged.
    public static func relabelled(
        _ rows: [FeatureRow], analysis: Analysis, isPlaceholder: (FeatureRow) -> Bool = { _ in false }
    ) -> [FeatureRow] {
        var result = rows
        for item in analysis.cycles where item.detection.shift != nil {
            for index in item.rows where !isPlaceholder(rows[index]) {
                let day = CycleModel.days(from: item.start, to: CycleModel.nightDate(of: rows[index]))
                guard let luteal = item.temperatureLuteal(day: day), luteal != rows[index].labels.contains(.luteal) else { continue }
                let labels = luteal ? rows[index].labels.union([.luteal]) : rows[index].labels.subtracting([.luteal])
                result[index] = rows[index].replacingLabels(labels)
            }
        }
        return result
    }

    // MARK: - Private

    private static func result(
        _ item: CycleModel.CompletedCycle, rows: [FeatureRow], nights: [Date], range: Range<Int>, cycle: CycleModel,
        guardBound bound: Double
    ) -> CycleResult {
        let length = CycleModel.days(from: item.start, to: item.nextStart)
        var detectorNights: [Night] = []
        var scored = 0
        var productionStart: Int?
        for index in range {
            let row = rows[index]
            let day = CycleModel.days(from: item.start, to: nights[index])
            if productionStart == nil, row.labels.contains(.luteal) { productionStart = day }
            if row.isDetectorEligible { scored += 1 }
            // The nights the baseline would use (`PhaseOffsets` reads the same ones).
            guard row.isDetectorEligible, row.labels.isDisjoint(with: EngineParameters.Baseline.excludedLabels) else { continue }
            detectorNights.append(Night(day: day, temperature: row.skinTemp, sleepRHR: row.sleepRHR))
        }
        let expected = expectedLength(before: item.start, cycle: cycle)
        let detection = detect(nights: detectorNights, length: length, expectedLength: expected, guardBound: bound)
        let anchoredStart = (0..<length).first { day in
            cycle.phase(at: item.start.addingTimeInterval(Double(day) * 86_400)).isLuteal
        }
        var production: LabelComparison?
        var anchored: LabelComparison?
        if let shift = detection.shift {
            var productionCounts = Counts()
            var anchoredCounts = Counts()
            for index in range where rows[index].isDetectorEligible {
                let day = CycleModel.days(from: item.start, to: nights[index])
                let temperature = day >= shift.day && day < length
                productionCounts.add(calendar: rows[index].labels.contains(.luteal), temperature: temperature)
                anchoredCounts.add(calendar: cycle.phase(atNight: rows[index]).isLuteal, temperature: temperature)
            }
            production = productionCounts.comparison
            anchored = anchoredCounts.comparison
        }
        return CycleResult(
            start: item.start, nextStart: item.nextStart, length: length, expectedLength: expected, rows: range, scoredNights: scored,
            temperatureNights: temperatureNights(detectorNights, length: length).count, guardBound: bound, detection: detection,
            productionLutealStart: productionStart, anchoredLutealStart: anchoredStart, production: production, anchored: anchored,
            rhr: CycleRHR(length: length, nights: detectorNights)
        )
    }

    private struct Counts {
        var calendar = 0
        var temperature = 0
        var removed = 0
        var added = 0

        mutating func add(calendar isCalendar: Bool, temperature isTemperature: Bool) {
            if isCalendar { calendar += 1 }
            if isTemperature { temperature += 1 }
            if isCalendar && !isTemperature { removed += 1 }
            if isTemperature && !isCalendar { added += 1 }
        }

        var comparison: LabelComparison {
            LabelComparison(calendarLuteal: calendar, temperatureLuteal: temperature, removed: removed, added: added)
        }
    }

    /// The expected length of the cycle that starts at `start`: the rounded median of the up to six most recent logged cycles
    /// (20–45 nights) that end by `start`, when there are at least three, as `CycleModel`'s anchored rule computes it; otherwise
    /// the profile's cycle length, which production's calendar rule uses.
    static func expectedLength(before start: Date, cycle: CycleModel) -> Int? {
        typealias M = EngineParameters.Menstrual
        let starts = cycle.periodStarts.filter { CycleModel.days(from: $0, to: start) >= 0 }
        let lengths = zip(starts, starts.dropFirst()).compactMap { previous, next -> Double? in
            let length = CycleModel.days(from: previous, to: next)
            return M.loggedCycleLengthRange.contains(length) ? Double(length) : nil
        }
        let recent = Array(lengths.suffix(M.recentCyclesForStatistics))
        if recent.count >= M.minimumLoggedCycles, let median = DeterministicStats.median(recent) {
            return Int(median.rounded())
        }
        guard let fallback = cycle.fallbackCycleLengthDays, fallback.isFinite, fallback > 0 else { return nil }
        return Int(fallback.rounded())
    }
}

extension FeatureRow {
    /// A copy with `labels` in place of the row's own, every other field the same (CY-1's counterfactual rows).
    func replacingLabels(_ labels: Set<ContextLabel>) -> FeatureRow {
        FeatureRow(
            cycleID: cycleID, cycleStart: cycleStart, timezoneOffset: timezoneOffset, labels: labels,
            lnRMSSD: lnRMSSD, sleepRHR: sleepRHR, spo2: spo2, skinTemp: skinTemp,
            isCalibrating: isCalibrating, isScored: isScored,
            totalSleepTime: totalSleepTime, remTime: remTime, slowWaveTime: slowWaveTime,
            respiratoryRate: respiratoryRate, sleepOnset: sleepOnset, sleepEnd: sleepEnd,
            strain: strain, steps: steps, walkingSpeed: walkingSpeed, vo2Max: vo2Max, standHours: standHours,
            isWorkday: isWorkday, hardwareChanged: hardwareChanged, lnSDNN: lnSDNN,
            precedingDaytimeZeroStepHR: precedingDaytimeZeroStepHR, walkingHeartRate: walkingHeartRate,
            heartRateRecovery: heartRateRecovery
        )
    }
}
