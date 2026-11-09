import Foundation
import VitalsCore

/// CY-1 in shadow (research report of 1 November 2026, section "The menstrual cycle ramps over three weeks, so a binary luteal
/// window misfits RHR"; recommendation 31, lane b; design note `docs/plans/2026-11-02-cy1-temperature-ovulation-shadow.md`): a
/// retrospective wrist-temperature shift detector beside the calendar luteal window, and the person's cycle RHR amplitude.
/// **Shadow only.** Production never calls it: the LUTEAL label still comes from the calendar (`MenstrualTuning.production`),
/// nothing here is in `DailyEngineOutput` or `EngineSnapshot`, and no fingerprint reads it, so no engine output, version or
/// fingerprint moves. lr-inspect section 15 runs it over the stored rows. Pure and deterministic: medians and comparisons only, no
/// libm call, so the same inputs give the same bits on macOS and Linux.
///
/// **The detector** (`detect`), over one completed cycle, on the nights the engine's baseline would use (detector-eligible, none of
/// `EngineParameters.Baseline.excludedLabels`) that carry a temperature (`FeatureRow.skinTemp`: Apple Watch's sleeping wrist
/// temperature, or WHOOP's skin temperature). Days count from the period's first night (day 0 = cycle day 1). A night c is a
/// candidate when it lies in the acceptance window and the cycle has at least `minimumReferenceNights` temperature nights before it
/// and `confirmingNights` from it on within `maximumConfirmationSpan` nights. With the level L = the median of the cycle's
/// temperature nights before c, c is a **step** when
/// 1. it starts the high run: the last temperature night before c is below L + `minimumShift`;
/// 2. the step is sustained over three nights: c and the next two temperature nights are each at least L + `minimumShift`;
/// 3. it holds: the median of the cycle's temperature nights from c to the night before the next period is at least
///    L + `minimumShift` (a luteal high phase lasts until menses; a short bump does not);
/// 4. it passes the **fever guard**: over the cluster around the step (the two nights before c and the three confirming nights),
///    no three consecutive nights have a median sleeping RHR more than the expected luteal amplitude above the median of the
///    reference nights (the nights before c), so that a fever, whose RHR rises with the temperature, is never relabelled as
///    luteal. The expected amplitude is `feverRHRRise` (the population's), or the person's own once established from earlier
///    cycles when it is larger, never above `illnessRuleRHRRise` (`guardBound(before:)`). A step whose nights carry too little
///    RHR to judge is rejected too.
/// Among the steps the detector takes the one with the largest median of the confirming nights over L, the earliest on a tie. Its
/// night is the first night of the high phase; the temperature-anchored luteal window runs from it to the night before the next
/// period. Ovulation is usually placed on the night before the first high night; the window labels the nights the shift is on.
///
/// **The amplitude** (`amplitude(_:)`): per cycle, the median sleeping RHR of the last `peakNightsBeforeNextStart` nights before
/// the next period minus the median over cycle days `troughCycleDays` (Jasinski et al. 2024: low near day 5, peak near day 26),
/// with each cycle's nights centred on that cycle's median, pooled over the most recent cycles. With three or more cycles it is
/// established; when the most recent three pool to under `nearZeroAmplitude`, the person falls back to no offset (the research's
/// anovulatory cycles, unrecorded contraception, perimenopause).
///
/// Every threshold names its source; where the research gives no number, the constant is a design choice and says so. All of them
/// are judgments to settle by a preregistered replay before any promotion (CY-2, Roger's decision and a ModelEngine bump).
public enum TemperatureOvulationShadow {

    /// The rules and thresholds of the type comment. Any change to them is a new version.
    public static let version = "cy1-temperature-ovulation-shadow 1.0.0"

    // MARK: - Detector thresholds

    /// The step, °C: research CY-1, "a sustained step of at least 0.2 °C", the size of shift that Apple's validated
    /// wrist-temperature algorithm acts on (Wang et al. 2025, Hum Reprod, https://doi.org/10.1093/humrep/deaf005). A judgment to
    /// preregister.
    public static let minimumShift = 0.2
    /// Research CY-1: the step is sustained "over three or more nights".
    public static let confirmingNights = 3
    /// The confirming nights lie within this many calendar nights (one missing night tolerated). **Design choice**: the research
    /// says nothing about gaps; a Watch is not worn every night.
    public static let maximumConfirmationSpan = 4
    /// Temperature nights needed before a candidate for the follicular level. **Design choice**: a median of fewer is one night's
    /// noise; four fit before the window opens even in a 21-day cycle.
    public static let minimumReferenceNights = 4
    /// The acceptance window, research CY-1: "accepted only between about days 8 and 25 of the expected cycle length". Read as cycle
    /// days 8–25 of a 28-day cycle (`windowReferenceCycleLength`) and scaled with the expected length (`window(expectedLength:)`).
    /// Scaling is a **design choice**: in a 40-day cycle ovulation falls near day 26, which a fixed day 25 would reject.
    public static let windowFirstCycleDay = 8
    /// See `windowFirstCycleDay`.
    public static let windowLastCycleDay = 25
    /// See `windowFirstCycleDay`.
    public static let windowReferenceCycleLength = 28
    /// The fever guard, bpm: research CY-1, "rejected when an RHR cluster exceeds the expected luteal amplitude". Before the
    /// person's own amplitude is established, the expected amplitude is Jasinski et al. 2024's mean in naturally cycling users,
    /// 2.73 bpm (npj Digit Med, https://doi.org/10.1038/s41746-024-01394-0; the report asks for it to be re-checked against the
    /// full text before it becomes a prior). It is the whole peak-to-trough swing, so it bounds the early luteal rise generously.
    /// A judgment to preregister.
    public static let feverRHRRise = 2.73
    /// The guard's ceiling, bpm: the published two-night illness rule's rise over baseline (NightSignal, Alavi et al. 2022, +4 bpm,
    /// as the research report quotes it). A person's own amplitude raises the guard up to here and no further, so an RHR cluster that
    /// rule would flag is never accepted as luteal. Using the person's amplitude, and capping it here, is a **design choice**: in
    /// the replay lab, where the luteal RHR lift is 2–4 bpm (around spec 5.1's +2.7–3.9) and reached within three nights, the
    /// population value alone rejected the true step in many ovulatory cycles (design note, "Lab check").
    public static let illnessRuleRHRRise = 4.0
    /// RHR nights the guard needs among three nights of the cluster. **Design choice** (two of three).
    public static let minimumGuardClusterNights = 2
    /// Nights before the step that join the guard's cluster. **Design choice**: a fever's RHR peaks with its temperature, so on a
    /// fever's tail the three confirming nights alone can sit under the bound while the nights before them do not (the lab check
    /// found such a case). The guard takes the largest three-night median over the two lead nights and the confirming nights.
    public static let guardLeadNights = 2
    /// RHR nights the guard needs among the reference nights. **Design choice**.
    public static let minimumGuardReferenceNights = 3
    /// Absorbs binary rounding at the thresholds (a step of exactly 0.2 °C passes, an RHR rise of exactly 2.73 bpm too).
    static let tolerance = 1e-9

    // MARK: - Amplitude constants

    /// Cycle days (day 1 = the period's first night) of the early-follicular bin. Jasinski et al. 2024: nocturnal RHR falls to its
    /// low point near day 5; Gonzalez et al. 2026 (npj Digit Med, https://doi.org/10.1038/s41746-026-02799-9): the RHR and HRV
    /// extremes stay near days 4–5 whatever the cycle length, so the bin is fixed in days since menses. Its width is a **design
    /// choice**.
    public static let troughCycleDays: ClosedRange<Int> = 3...7
    /// Nights before the next period in the late-luteal bin. Jasinski et al. 2024: the peak is near day 26 (of a typical cycle);
    /// counted back from the next period because the luteal phase is the stable part (Bull et al. 2019, as
    /// `EngineParameters.Menstrual.lutealWindowNights`). The five nights are a **design choice**.
    public static let peakNightsBeforeNextStart = 5
    /// RHR nights a cycle needs in each bin to have an amplitude. **Design choice**, as `offsetMinimumNightsPerPhase`.
    public static let minimumBinNights = 3
    /// The estimate pools at most this many recent cycles (as the phase offsets, `EngineParameters.Menstrual.offsetRecentCycles`).
    public static let amplitudeRecentCycles = 6
    /// Cycles with an amplitude needed before the estimate counts as established, and the number the fall-back looks at: research
    /// CY-1, "whose amplitude stays near zero for three or more cycles".
    public static let fallbackCycles = 3
    /// "Near zero", bpm. **Design choice**, between Jasinski et al. 2024's 0.28 bpm on the pill and 2.73 ± 1.95 bpm in naturally
    /// cycling users; left to the preregistration.
    public static let nearZeroAmplitude = 1.0
    /// Width of the days-since-menses curve's bins, nights; the last bin holds every night from day 29 on.
    public static let curveBinNights = 4
    /// Bins of the curve (1–4, 5–8, …, 25–28, 29 and later).
    public static let curveBins = 8

    // MARK: - One cycle

    /// One night of a cycle: `day` nights after the period's first night (0 = cycle day 1).
    public struct Night: Sendable, Equatable {
        public let day: Int
        /// °C; nil when the night has none.
        public let temperature: Double?
        /// bpm; nil when the night has none.
        public let sleepRHR: Double?

        public init(day: Int, temperature: Double?, sleepRHR: Double?) {
            self.day = day
            self.temperature = temperature
            self.sleepRHR = sleepRHR
        }
    }

    /// The accepted step.
    public struct Shift: Sendable, Equatable {
        /// The first night of the high phase (0 = cycle day 1).
        public let day: Int
        /// The third confirming night: the first night by which the step is known.
        public let confirmationDay: Int
        /// The median of the three confirming nights minus the follicular level, °C.
        public let step: Double
        /// The guard's largest three-night median sleeping RHR around the step minus the reference nights' median, bpm.
        public let rhrRise: Double

        public init(day: Int, confirmationDay: Int, step: Double, rhrRise: Double) {
            self.day = day
            self.confirmationDay = confirmationDay
            self.step = step
            self.rhrRise = rhrRise
        }
    }

    /// Why a cycle could not be judged.
    public enum NotJudged: String, Sendable, CaseIterable {
        /// No expected cycle length: fewer than three logged cycles and no profile length.
        case noExpectedLength
        /// Fewer than `minimumReferenceNights + confirmingNights` temperature nights in the cycle.
        case tooFewTemperatureNights
        /// No night in the window has both a reference and a confirmation (the temperature nights are too sparse there).
        case noCandidate
    }

    public enum Verdict: Sendable, Equatable {
        case shift(Shift)
        /// Judged: no candidate in the window passed all four tests.
        case noShift
        case notJudged(NotJudged)
    }

    /// The detector's result for one cycle.
    public struct Detection: Sendable, Equatable {
        /// The acceptance window, days (0 = cycle day 1); nil without an expected length.
        public let window: ClosedRange<Int>?
        public let verdict: Verdict
        /// Nights in the window with a reference and a confirmation.
        public let candidates: Int
        /// Candidates that passed tests 1–3 (the step), before the fever guard.
        public let steps: Int
        /// Steps the fever guard rejected because the RHR rose more than the guard's bound.
        public let feverRejected: Int
        /// Steps rejected because their nights carry too little RHR for the guard.
        public let unguarded: Int

        public init(window: ClosedRange<Int>?, verdict: Verdict, candidates: Int, steps: Int, feverRejected: Int, unguarded: Int) {
            self.window = window
            self.verdict = verdict
            self.candidates = candidates
            self.steps = steps
            self.feverRejected = feverRejected
            self.unguarded = unguarded
        }

        public var shift: Shift? {
            if case .shift(let shift) = verdict { return shift }
            return nil
        }
    }

    /// The acceptance window for an expected cycle length, in days (0 = cycle day 1): cycle days round(8 · E / 28) to
    /// round(25 · E / 28). E = 28 gives cycle days 8–25. nil for a non-positive length.
    public static func window(expectedLength: Int) -> ClosedRange<Int>? {
        guard expectedLength > 0 else { return nil }
        let scale = Double(expectedLength) / Double(windowReferenceCycleLength)
        let first = Int((Double(windowFirstCycleDay) * scale).rounded()) - 1
        let last = Int((Double(windowLastCycleDay) * scale).rounded()) - 1
        guard first >= 0, first <= last else { return nil }
        return first...last
    }

    /// The fever guard's bound for a cycle, bpm, from the cycles before it (oldest first): `feverRHRRise`, or the person's
    /// established amplitude (`amplitude(_:)`, three or more cycles) when it is larger, never above `illnessRuleRHRRise`.
    public static func guardBound(before cycles: [CycleRHR]) -> Double {
        let own = amplitude(cycles)
        guard own.state != .notEstablished, let estimate = own.estimate else { return feverRHRRise }
        return min(max(estimate, feverRHRRise), illnessRuleRHRRise)
    }

    /// The detector over one cycle of `length` nights (the next period starts on day `length`). Nights outside [0, length), and
    /// nights without a finite temperature, are ignored; of two nights on one day the first counts. Independent of input order
    /// otherwise. `guardBound` is the fever guard's bound (`guardBound(before:)`; the population's by default).
    public static func detect(nights: [Night], length: Int, expectedLength: Int?, guardBound: Double = feverRHRRise) -> Detection {
        guard let expectedLength, let window = window(expectedLength: expectedLength) else {
            return Detection(window: nil, verdict: .notJudged(.noExpectedLength), candidates: 0, steps: 0, feverRejected: 0, unguarded: 0)
        }
        let valid = temperatureNights(nights, length: length)
        guard valid.count >= minimumReferenceNights + confirmingNights else {
            return Detection(
                window: window, verdict: .notJudged(.tooFewTemperatureNights), candidates: 0, steps: 0, feverRejected: 0, unguarded: 0
            )
        }
        var candidates = 0
        var steps = 0
        var feverRejected = 0
        var unguarded = 0
        var best: Shift?
        for index in valid.indices where window.contains(valid[index].day) {
            guard index >= minimumReferenceNights, index + confirmingNights <= valid.count else { continue }
            let reference = valid[..<index]
            let confirming = valid[index..<(index + confirmingNights)]
            guard let lastConfirming = confirming.last, lastConfirming.day - valid[index].day < maximumConfirmationSpan else { continue }
            candidates += 1
            guard let level = DeterministicStats.median(reference.map(\.temperature)), let previous = reference.last else { continue }
            let threshold = level + minimumShift - tolerance
            // 1. starts the high run; 2. sustained over the confirming nights; 3. holds until the next period.
            guard previous.temperature < threshold,
                  confirming.allSatisfy({ $0.temperature >= threshold }),
                  let high = DeterministicStats.median(valid[index...].map(\.temperature)), high >= threshold
            else { continue }
            steps += 1
            // 4. The fever guard, over the cluster around the step: the confirming nights and the two nights before c.
            let referenceRHR = reference.compactMap(\.sleepRHR)
            guard referenceRHR.count >= minimumGuardReferenceNights,
                  let referenceMedian = DeterministicStats.median(referenceRHR),
                  let rise = clusterRise(Array(reference.suffix(guardLeadNights)) + Array(confirming), reference: referenceMedian)
            else {
                unguarded += 1
                continue
            }
            guard rise <= guardBound + tolerance else {
                feverRejected += 1
                continue
            }
            guard let confirmingMedian = DeterministicStats.median(confirming.map(\.temperature)) else { continue }
            let step = confirmingMedian - level
            if best.map({ step > $0.step }) ?? true {
                best = Shift(day: valid[index].day, confirmationDay: lastConfirming.day, step: step, rhrRise: rise)
            }
        }
        let verdict: Verdict
        if let best {
            verdict = .shift(best)
        } else {
            verdict = candidates == 0 ? .notJudged(.noCandidate) : .noShift
        }
        return Detection(
            window: window, verdict: verdict, candidates: candidates, steps: steps, feverRejected: feverRejected, unguarded: unguarded
        )
    }

    /// The largest rise over `reference` of the median RHR of three consecutive nights of `cluster` (the guard's lead nights, then
    /// the confirming nights). The last window, the confirming nights, must have `minimumGuardClusterNights` RHR nights; an earlier
    /// window with fewer is skipped. nil when the confirming nights have too few.
    static func clusterRise(_ cluster: [TemperatureNight], reference: Double) -> Double? {
        guard cluster.count >= confirmingNights else { return nil }
        var rise: Double?
        for start in 0...(cluster.count - confirmingNights) {
            let values = cluster[start..<(start + confirmingNights)].compactMap(\.sleepRHR)
            let isConfirming = start == cluster.count - confirmingNights
            guard values.count >= minimumGuardClusterNights, let median = DeterministicStats.median(values) else {
                if isConfirming { return nil }
                continue
            }
            rise = max(rise ?? -Double.infinity, median - reference)
        }
        return rise
    }

    /// A night with a finite temperature, in day order.
    struct TemperatureNight {
        let day: Int
        let temperature: Double
        let sleepRHR: Double?
    }

    /// The nights of [0, length) with a finite temperature, one per day (the first given), in day order.
    static func temperatureNights(_ nights: [Night], length: Int) -> [TemperatureNight] {
        var byDay: [Int: Night] = [:]
        for night in nights where night.day >= 0 && night.day < length && byDay[night.day] == nil {
            byDay[night.day] = night
        }
        return byDay.keys.sorted().compactMap { day in
            guard let night = byDay[day], let temperature = night.temperature, temperature.isFinite else { return nil }
            return TemperatureNight(day: day, temperature: temperature, sleepRHR: night.sleepRHR.flatMap { $0.isFinite ? $0 : nil })
        }
    }

    // MARK: - Amplitude

    /// One cycle's sleeping RHR, for the amplitude.
    public struct CycleRHR: Sendable, Equatable {
        /// The cycle's length in nights.
        public let length: Int
        /// The nights; those without a finite RHR, or outside [0, length), are ignored.
        public let nights: [Night]

        public init(length: Int, nights: [Night]) {
            self.length = length
            self.nights = nights
        }

        /// (day, RHR − the cycle's median RHR), one per day (the first given), in day order.
        var centred: [(day: Int, value: Double)] {
            var byDay: [Int: Double] = [:]
            for night in nights where night.day >= 0 && night.day < length && byDay[night.day] == nil {
                if let rhr = night.sleepRHR, rhr.isFinite { byDay[night.day] = rhr }
            }
            guard let centre = DeterministicStats.median(Array(byDay.values)) else { return [] }
            return byDay.keys.sorted().map { (day: $0, value: (byDay[$0] ?? centre) - centre) }
        }

        /// The centred values of the early-follicular and late-luteal bins.
        var bins: (trough: [Double], peak: [Double]) {
            let trough = (troughCycleDays.lowerBound - 1)...(troughCycleDays.upperBound - 1)
            let peak = (length - peakNightsBeforeNextStart)..<length
            let values = centred
            return (values.filter { trough.contains($0.day) }.map(\.value), values.filter { peak.contains($0.day) }.map(\.value))
        }

        /// This cycle's amplitude, bpm: late-luteal median minus early-follicular median; nil with fewer than `minimumBinNights`
        /// nights in a bin.
        public var amplitude: Double? {
            TemperatureOvulationShadow.pooledAmplitude([self])
        }
    }

    /// What CY-2 would do with the person's cycle offset.
    public enum OffsetState: String, Sendable, CaseIterable {
        /// Fewer than `fallbackCycles` cycles with an amplitude.
        case notEstablished
        /// Established, and the most recent cycles' amplitude is not near zero.
        case offset
        /// The fall-back: the most recent `fallbackCycles` cycles pool to under `nearZeroAmplitude`, so no offset rather than a
        /// wrong one.
        case noOffset
    }

    /// One bin of the days-since-menses curve: the pooled median of the centred RHR, bpm.
    public struct CurveBin: Sendable, Equatable {
        /// First cycle day of the bin (1, 5, …, 29).
        public let firstCycleDay: Int
        /// Last cycle day; nil for the open last bin.
        public let lastCycleDay: Int?
        public let median: Double
        public let nights: Int

        public init(firstCycleDay: Int, lastCycleDay: Int?, median: Double, nights: Int) {
            self.firstCycleDay = firstCycleDay
            self.lastCycleDay = lastCycleDay
            self.median = median
            self.nights = nights
        }
    }

    /// The person's cycle RHR amplitude.
    public struct Amplitude: Sendable, Equatable {
        /// Pooled over the most recent `amplitudeRecentCycles` cycles with an amplitude, bpm; nil when none has one.
        public let estimate: Double?
        /// Cycles in `estimate`.
        public let cyclesUsed: Int
        /// Pooled over the most recent `fallbackCycles` cycles with an amplitude, bpm; nil with fewer.
        public let recent: Double?
        public let state: OffsetState
        /// The days-since-menses curve over the cycles in `estimate`: bins with at least `minimumBinNights` nights.
        public let curve: [CurveBin]

        public init(estimate: Double?, cyclesUsed: Int, recent: Double?, state: OffsetState, curve: [CurveBin]) {
            self.estimate = estimate
            self.cyclesUsed = cyclesUsed
            self.recent = recent
            self.state = state
            self.curve = curve
        }
    }

    /// The amplitude over `cycles`, oldest first. Cycles without an amplitude are skipped.
    public static func amplitude(_ cycles: [CycleRHR]) -> Amplitude {
        let measured = cycles.filter { $0.amplitude != nil }
        let used = Array(measured.suffix(amplitudeRecentCycles))
        let recent = measured.count >= fallbackCycles ? pooledAmplitude(Array(measured.suffix(fallbackCycles))) : nil
        let state: OffsetState
        if let recent {
            state = recent < nearZeroAmplitude ? .noOffset : .offset
        } else {
            state = .notEstablished
        }
        return Amplitude(
            estimate: pooledAmplitude(used), cyclesUsed: used.count, recent: recent, state: state, curve: curve(used)
        )
    }

    /// Late-luteal median minus early-follicular median of the cycles' centred values, pooled; nil when a cycle lacks
    /// `minimumBinNights` nights in a bin, or there is no cycle.
    static func pooledAmplitude(_ cycles: [CycleRHR]) -> Double? {
        guard !cycles.isEmpty else { return nil }
        var trough: [Double] = []
        var peak: [Double] = []
        for cycle in cycles {
            let bins = cycle.bins
            guard bins.trough.count >= minimumBinNights, bins.peak.count >= minimumBinNights else { return nil }
            trough += bins.trough
            peak += bins.peak
        }
        guard let low = DeterministicStats.median(trough), let high = DeterministicStats.median(peak) else { return nil }
        return high - low
    }

    /// The pooled centred values by cycle-day bin.
    static func curve(_ cycles: [CycleRHR]) -> [CurveBin] {
        var bins = Array(repeating: [Double](), count: curveBins)
        for cycle in cycles {
            for value in cycle.centred {
                bins[min(value.day / curveBinNights, curveBins - 1)].append(value.value)
            }
        }
        return bins.indices.compactMap { index in
            guard bins[index].count >= minimumBinNights, let median = DeterministicStats.median(bins[index]) else { return nil }
            let first = index * curveBinNights + 1
            return CurveBin(
                firstCycleDay: first, lastCycleDay: index == curveBins - 1 ? nil : first + curveBinNights - 1, median: median,
                nights: bins[index].count
            )
        }
    }
}
