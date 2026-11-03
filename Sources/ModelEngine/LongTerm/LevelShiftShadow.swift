import Foundation
import VitalsCore

/// RD-2, shadow only (docs/research/2026-11-01-backend-and-prediction-research.md, recommendation 37; design note
/// docs/plans/2026-11-02-rd2-changepoint-shadow.md): an online changepoint detector for level shifts nobody labelled, such as a new
/// Watch of the same model, a watchOS change in HRV aggregation, a move, a new medication or a lasting change in fitness. It watches
/// two nightly series, sleeping RHR and the HRV the slope reads (`FeatureRow.swcHRV`), each with Adams & MacKay's BOCPD
/// (`OnlineChangepoint`), and raises an alarm when a lasting shift of a worthwhile size has probably begun 14–56 nights ago.
///
/// It never feeds anything: no engine output, snapshot, version or fingerprint reads it, it resets, relabels or moves nothing, and
/// nothing of it is stored, drawn or pushed. `EngineRunner` does not call it; the replay lab (section 41), lr-inspect section 16
/// (a copied store's nights) and tests do.
///
/// **Clean nights.** A row gives a series a value when it is detector-eligible (scored, not calibrating), carries the value, and none
/// of its labels is in `EngineParameters.LevelShift.skippedLabels` (the lagged baseline's excluded labels and LUTEAL). The labels are
/// the night's effective labels as the engine had them when it ran (rows' own labels when the caller gives none). A row without a
/// clean value is a step without an observation: the hazard applies, no likelihood.
///
/// **Restarts** (the labelled resets): a row with `hardwareChanged` (both series), a switch between ln RMSSD and ln SDNN (HRV), and
/// a clean night after more than `restartAfterRowsWithoutData` rows without one. A restart clears the series and begins a warm-up.
///
/// **Warm-up and prior.** The first `warmUpNights` clean nights after a (re)start give the Normal-Gamma prior: μ₀ their median,
/// σ₀ = max(1.4826 × MAD, floor), κ₀, α₀ and β₀ = (α₀ − 1)σ₀². They then form the first segment (the prior updated with them, begun at
/// the restart, not at a change). Nothing is reported while warming up.
///
/// **The alarm**, on each clean night once running: (1) p = P(a segment begun at a change has an age in
/// `minimumChangeAge…maximumChangeAge`) ≥ `probabilityThreshold`; (2) ĉ is the start of the most probable such segment, and rows
/// ĉ…t hold at least `minimumSegmentNights` clean nights; (3) the `referenceWindowRows` rows before ĉ hold at least
/// `referenceMinimumNights` clean nights, whose median is the reference m and whose spread is σ = max(1.4826 × MAD, floor);
/// (4) Δ = median of the clean nights in ĉ…t − m, |Δ| ≥ `minimumShiftInSDs` × σ; (5) all of these, with one sign of Δ, on
/// `holdNights` consecutive clean nights. The alarm fires on the last of them, once; a clean night on which they fail or the sign
/// turns re-arms the series. One change gives one alarm: a later alarm needs its ĉ at least `minimumChangeAge` rows after the
/// previous alarm's (a candidate whose start wobbles by a few rows is the same change). Rows without a clean value neither advance
/// nor break the count.
///
/// **Determinism.** A pure function of the rows, their labels and the settings, processed in order; see `OnlineChangepoint` for the
/// libm caveat (B3).
public enum LevelShiftShadow {

    /// The method and its version, recorded with every result. Bump it with any change to what it computes.
    public static let method = "rd2-level-shift 1.0.0"

    /// The two series.
    public enum Series: String, Sendable, CaseIterable, Codable, Comparable {
        /// `FeatureRow.sleepRHR`, bpm.
        case sleepingRHR
        /// `FeatureRow.swcHRV`: ln RMSSD, or ln SDNN on an SDNN-only Apple Watch.
        case nightlyHRV

        public static func < (lhs: Series, rhs: Series) -> Bool {
            (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
        }
    }

    /// What a value measures (it sets the scale floor; a change of HRV construct restarts the series).
    public enum Construct: String, Sendable, Codable {
        case sleepingRHR
        case lnRMSSD
        case lnSDNN
    }

    /// The detector's settings. `declared` holds the design note's values (`EngineParameters.LevelShift`); tests vary the others.
    public struct Settings: Sendable, Equatable {
        public var expectedSegmentNights: Double
        public var maximumHypotheses: Int
        public var warmUpNights: Int
        public var priorKappa: Double
        public var priorAlpha: Double
        public var rhrScaleFloor: Double
        public var rmssdScaleFloor: Double
        public var sdnnScaleFloor: Double
        public var minimumChangeAge: Int
        public var maximumChangeAge: Int
        public var probabilityThreshold: Double
        public var minimumSegmentNights: Int
        public var referenceWindowRows: Int
        public var referenceMinimumNights: Int
        public var minimumShiftInSDs: Double
        public var holdNights: Int
        public var restartAfterRowsWithoutData: Int
        public var skippedLabels: Set<ContextLabel>

        public static let declared = Settings(
            expectedSegmentNights: EngineParameters.LevelShift.expectedSegmentNights,
            maximumHypotheses: EngineParameters.LevelShift.maximumHypotheses,
            warmUpNights: EngineParameters.LevelShift.warmUpNights,
            priorKappa: EngineParameters.LevelShift.priorKappa,
            priorAlpha: EngineParameters.LevelShift.priorAlpha,
            rhrScaleFloor: EngineParameters.LevelShift.rhrScaleFloor,
            rmssdScaleFloor: EngineParameters.LevelShift.rmssdScaleFloor,
            sdnnScaleFloor: EngineParameters.LevelShift.sdnnScaleFloor,
            minimumChangeAge: EngineParameters.LevelShift.minimumChangeAge,
            maximumChangeAge: EngineParameters.LevelShift.maximumChangeAge,
            probabilityThreshold: EngineParameters.LevelShift.probabilityThreshold,
            minimumSegmentNights: EngineParameters.LevelShift.minimumSegmentNights,
            referenceWindowRows: EngineParameters.LevelShift.referenceWindowRows,
            referenceMinimumNights: EngineParameters.LevelShift.referenceMinimumNights,
            minimumShiftInSDs: EngineParameters.LevelShift.minimumShiftInSDs,
            holdNights: EngineParameters.LevelShift.holdNights,
            restartAfterRowsWithoutData: EngineParameters.LevelShift.restartAfterRowsWithoutData,
            skippedLabels: EngineParameters.LevelShift.skippedLabels
        )

        /// The constant hazard H = 1/λ.
        public var hazard: Double { 1 / expectedSegmentNights }

        /// The alarm's window of change ages.
        public var changeAges: ClosedRange<Int> { minimumChangeAge...maximumChangeAge }

        /// The floor of σ₀ and of the reference spread.
        public func scaleFloor(for construct: Construct) -> Double {
            switch construct {
            case .sleepingRHR: rhrScaleFloor
            case .lnRMSSD: rmssdScaleFloor
            case .lnSDNN: sdnnScaleFloor
            }
        }

        /// Rows of clean nights a series keeps: the oldest change age plus the reference window before it.
        var keptRows: Int { maximumChangeAge + referenceWindowRows }
    }

    public enum Status: String, Sendable, Codable {
        case warmingUp
        case running
    }

    /// One alarm: a lasting shift has probably begun at row `changeStart`.
    public struct Alarm: Sendable, Equatable {
        public let series: Series
        public let construct: Construct
        /// The row on which it fired.
        public let day: Int
        /// ĉ, the first row of the new level.
        public let changeStart: Int
        /// Δ: the new level's median minus the reference.
        public let shift: Double
        /// m and σ of the reference nights before ĉ.
        public let reference: Double
        public let scale: Double
        /// p on the firing night.
        public let probability: Double

        public var isRise: Bool { shift > 0 }
    }

    /// What one series reports for one row.
    public struct Night: Sendable, Equatable {
        public let day: Int
        public let series: Series
        /// The row's clean value (nil: none, the row was a step without an observation).
        public let value: Double?
        public let construct: Construct?
        /// The series (re)started on this row: its first row, a hardware change, a construct switch or a long gap.
        public let restarted: Bool
        public let status: Status
        /// p (running only).
        public let changeProbability: Double?
        /// ĉ of the most probable segment in the alarm's age window (running only).
        public let changeStart: Int?
        /// Δ, m and σ, on clean nights whose candidate segment and reference were long enough.
        public let shift: Double?
        public let reference: Double?
        public let scale: Double?
        /// Consecutive clean nights on which the alarm's conditions held.
        public let holdCount: Int
        public let alarm: Alarm?
    }

    /// One clean night kept for the medians.
    struct CleanNight: Sendable, Equatable {
        let day: Int
        let value: Double
    }

    /// One series' detector.
    struct SeriesTracker: Sendable, Equatable {
        let series: Series
        var started = false
        var restartDay = 0
        var warmUp: [Double] = []
        var detector: OnlineChangepoint.State?
        var kept: [CleanNight] = []
        var lastCleanDay: Int?
        var construct: Construct?
        var holdCount = 0
        var holdRise = false
        var armed = true
        /// ĉ of the series' last alarm since its (re)start.
        var lastAlarmStart: Int?

        init(series: Series) {
            self.series = series
        }

        mutating func restart(at day: Int) {
            self = SeriesTracker(series: series)
            started = true
            restartDay = day
        }

        mutating func advance(
            day: Int, clean: (value: Double, construct: Construct)?, hardwareChanged: Bool, settings: Settings
        ) -> Night {
            var restarted = false
            if !started || (hardwareChanged && restartDay != day) {
                restart(at: day)
                restarted = true
            }
            if let clean, !restarted {
                let switched = construct.map { $0 != clean.construct } ?? false
                let longGap = lastCleanDay.map { day - $0 - 1 > settings.restartAfterRowsWithoutData } ?? false
                if switched || longGap {
                    restart(at: day)
                    restarted = true
                }
            }
            guard var detector else {
                if let clean {
                    remember(clean, at: day, settings: settings)
                    warmUp.append(clean.value)
                }
                if warmUp.count >= settings.warmUpNights, let construct {
                    self.detector = Self.initialDetector(
                        warmUp: warmUp, construct: construct, start: restartDay, day: day, settings: settings
                    )
                    warmUp = []
                }
                return Night(
                    day: day, series: series, value: clean?.value, construct: clean?.construct, restarted: restarted, status: .warmingUp,
                    changeProbability: nil, changeStart: nil, shift: nil, reference: nil, scale: nil, holdCount: 0, alarm: nil
                )
            }
            detector.advance(day: day, value: clean?.value)
            self.detector = detector
            if let clean {
                remember(clean, at: day, settings: settings)
            }
            let ages = settings.changeAges
            let probability = detector.probability(ofAges: ages)
            let candidate = detector.mostProbable(ofAges: ages)
            var shift: Double?
            var reference: Double?
            var scale: Double?
            var alarm: Alarm?
            if let clean {
                if let candidate, let level = levelShift(from: candidate.start, through: day, construct: clean.construct, settings: settings) {
                    shift = level.shift
                    reference = level.reference
                    scale = level.scale
                }
                let holds = probability >= settings.probabilityThreshold
                    && shift.map { s in scale.map { abs(s) >= settings.minimumShiftInSDs * $0 } ?? false } ?? false
                if holds, let shift, let reference, let scale, let candidate {
                    let rise = shift > 0
                    if holdCount > 0, rise == holdRise {
                        holdCount += 1
                    } else {
                        if holdCount > 0 { armed = true }
                        holdCount = 1
                        holdRise = rise
                    }
                    let separate = lastAlarmStart.map { candidate.start - $0 >= settings.minimumChangeAge } ?? true
                    if holdCount >= settings.holdNights, armed, separate {
                        lastAlarmStart = candidate.start
                        alarm = Alarm(
                            series: series, construct: clean.construct, day: day, changeStart: candidate.start, shift: shift,
                            reference: reference, scale: scale, probability: probability
                        )
                        armed = false
                    }
                } else {
                    holdCount = 0
                    armed = true
                }
            }
            return Night(
                day: day, series: series, value: clean?.value, construct: clean?.construct, restarted: restarted, status: .running,
                changeProbability: probability, changeStart: candidate?.start, shift: shift, reference: reference, scale: scale,
                holdCount: holdCount, alarm: alarm
            )
        }

        private mutating func remember(_ clean: (value: Double, construct: Construct), at day: Int, settings: Settings) {
            kept.append(CleanNight(day: day, value: clean.value))
            let oldest = day - settings.keptRows + 1
            if let first = kept.first, first.day < oldest {
                kept.removeAll { $0.day < oldest }
            }
            lastCleanDay = day
            construct = clean.construct
        }

        /// Steps 2–4 of the alarm for a segment begun at `start`: nil when the segment or the reference is too short.
        private func levelShift(
            from start: Int, through day: Int, construct: Construct, settings: Settings
        ) -> (shift: Double, reference: Double, scale: Double)? {
            let segment = kept.filter { $0.day >= start && $0.day <= day }.map(\.value)
            let before = kept.filter { $0.day >= start - settings.referenceWindowRows && $0.day < start }.map(\.value)
            guard segment.count >= settings.minimumSegmentNights, before.count >= settings.referenceMinimumNights,
                  let level = DeterministicStats.median(segment), let reference = DeterministicStats.median(before),
                  let mad = DeterministicStats.mad(before, center: reference) else { return nil }
            let scale = max(EngineParameters.Baseline.madToSigma * mad, settings.scaleFloor(for: construct))
            return (level - reference, reference, scale)
        }

        static func initialDetector(
            warmUp: [Double], construct: Construct, start: Int, day: Int, settings: Settings
        ) -> OnlineChangepoint.State? {
            guard let median = DeterministicStats.median(warmUp), let mad = DeterministicStats.mad(warmUp, center: median) else { return nil }
            let sigma = max(EngineParameters.Baseline.madToSigma * mad, settings.scaleFloor(for: construct))
            let prior = OnlineChangepoint.NormalGamma(
                mean: median, kappa: settings.priorKappa, alpha: settings.priorAlpha, beta: (settings.priorAlpha - 1) * sigma * sigma
            )
            var posterior = prior
            for value in warmUp {
                posterior = posterior.updated(with: value)
            }
            let initial = OnlineChangepoint.Hypothesis(
                start: start, beganAtChange: false, posterior: posterior, count: warmUp.count, probability: 1
            )
            return OnlineChangepoint.State(
                prior: prior, hazard: settings.hazard, maximumHypotheses: settings.maximumHypotheses, initial: initial, day: day
            )
        }
    }

    /// The clean value a row gives a series, or nil. `labels`: the night's effective labels.
    public static func cleanValue(
        of row: FeatureRow, labels: Set<ContextLabel>, series: Series, settings: Settings = .declared
    ) -> (value: Double, construct: Construct)? {
        guard row.isDetectorEligible, labels.isDisjoint(with: settings.skippedLabels) else { return nil }
        switch series {
        case .sleepingRHR:
            guard let value = row.sleepRHR, value.isFinite else { return nil }
            return (value, .sleepingRHR)
        case .nightlyHRV:
            if let value = row.lnRMSSD, value.isFinite { return (value, .lnRMSSD) }
            if let value = row.lnSDNN, value.isFinite { return (value, .lnSDNN) }
            return nil
        }
    }

    /// Both series' detectors, fed one row at a time.
    public struct Tracker: Sendable, Equatable {
        public let settings: Settings
        private var trackers: [SeriesTracker]

        public init(settings: Settings = .declared) {
            self.settings = settings
            self.trackers = Series.allCases.map { SeriesTracker(series: $0) }
        }

        /// Processes row `day` (rows in order, `day` = the row index). `labels`: the night's effective labels as the engine had
        /// them (nil: the row's own). Returns one night per series, in `Series.allCases` order.
        public mutating func advance(row: FeatureRow, labels: Set<ContextLabel>? = nil, day: Int) -> [Night] {
            let effective = labels ?? row.labels
            let settings = settings
            return trackers.indices.map { index in
                let series = trackers[index].series
                return trackers[index].advance(
                    day: day, clean: LevelShiftShadow.cleanValue(of: row, labels: effective, series: series, settings: settings),
                    hardwareChanged: row.hardwareChanged, settings: settings
                )
            }
        }
    }

    /// A whole run.
    public struct Result: Sendable, Equatable {
        /// Per series, one night per row.
        public let nights: [Series: [Night]]

        /// Every alarm, by row and then series.
        public var alarms: [Alarm] {
            Series.allCases.flatMap { nights[$0]?.compactMap(\.alarm) ?? [] }
                .sorted { ($0.day, $0.series) < ($1.day, $1.series) }
        }
    }

    /// Runs both detectors over `rows` (row t is day t). `labels[t]`: row t's effective labels (nil: the rows' own).
    public static func run(rows: [FeatureRow], labels: [Set<ContextLabel>]? = nil, settings: Settings = .declared) -> Result {
        var tracker = Tracker(settings: settings)
        var nights: [Series: [Night]] = [:]
        for series in Series.allCases {
            nights[series] = []
            nights[series]?.reserveCapacity(rows.count)
        }
        for (t, row) in rows.enumerated() {
            let rowLabels = labels.flatMap { $0.indices.contains(t) ? $0[t] : nil }
            for night in tracker.advance(row: row, labels: rowLabels, day: t) {
                nights[night.series]?.append(night)
            }
        }
        return Result(nights: nights)
    }
}
