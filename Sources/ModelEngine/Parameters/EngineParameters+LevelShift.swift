import Foundation
import VitalsCore

/// RD-2's constants (shadow only; `LevelShiftShadow`, design note `docs/plans/2026-11-02-rd2-changepoint-shadow.md`). None of them
/// reaches an engine output, a fingerprint or anything the app shows. They were declared in the design note before the replay
/// evaluation ran and are not tuned on its results; each one's reason is in the note.
extension EngineParameters {
    public enum LevelShift {
        /// The expected segment length λ of the constant hazard H = 1/λ, in rows (nights). The research report suggests 90–180
        /// days as a design value (no published one exists); the upper end, about two unlabelled lasting shifts a year.
        public static let expectedSegmentNights: Double = 180
        /// At most this many run-length hypotheses per series (a year of rows); the oldest merges into the next oldest.
        public static let maximumHypotheses: Int = 365
        /// Clean nights collected after a restart before the detector runs; they set the prior and form the first segment. The
        /// band's 28-row window (`SWC.establishmentWindowCycles`), counted in clean nights.
        public static let warmUpNights: Int = SWC.establishmentWindowCycles
        /// κ₀: a new segment's mean is a priori within about ±3σ₀ of the warm-up median (prior SD √(1/κ₀)·σ ≈ 3.2σ).
        public static let priorKappa: Double = 0.1
        /// α₀: the smallest integer shape with a finite prior mean of σ² (β₀ = (α₀ − 1)σ₀²), worth four nights of variance information.
        public static let priorAlpha: Double = 2
        /// The floor of σ₀ and of the reference spread, per value kind: whole beats (WHOOP's resolution), the band's ln RMSSD floor
        /// (spec 5.5, WHOOP against ECG ±5.9%) and its ln SDNN floor (`SWC.sdnnMinimumHalfWidth`, section 29's table AN).
        public static let rhrScaleFloor: Double = 1.0
        public static let rmssdScaleFloor: Double = SWC.minimumHalfWidth
        public static let sdnnScaleFloor: Double = SWC.sdnnMinimumHalfWidth

        /// The alarm's window of change ages, in rows (the first night of a segment has age 1). The minimum is longer than the
        /// transient episodes the engine already handles (a luteal phase, `Menstrual.lutealWindowNights` = 13; an infection's red
        /// cluster; R3's five nights); the maximum is the long-term layer's 8-week window (spec 7.2).
        public static let minimumChangeAge: Int = 14
        public static let maximumChangeAge: Int = LongTerm.cumulativeWindowDays
        /// P(a change in the window) must reach this.
        public static let probabilityThreshold: Double = 0.5
        /// Clean nights the new segment must hold (half the minimum age).
        public static let minimumSegmentNights: Int = 7
        /// The reference level: the clean nights in the band's 28 rows before the change (`SWC.recomputeWindowCycles`), at least
        /// the band's 14 (`SWC.baselineMinimumValidNights`).
        public static let referenceWindowRows: Int = SWC.recomputeWindowCycles
        public static let referenceMinimumNights: Int = SWC.baselineMinimumValidNights
        /// |shift| ≥ this × the reference spread: the band's smallest worthwhile change (spec 5.5, SWC = 0.5 × SD).
        public static let minimumShiftInSDs: Double = SWC.sdMultiplier
        /// Consecutive clean nights the conditions must hold, with one sign; the alarm fires on the last.
        public static let holdNights: Int = 3
        /// A clean night after more than this many rows without one restarts the series (production starts cold again).
        public static let restartAfterRowsWithoutData: Int = ColdStart.coldStartResetMissingDays
        /// Nights carrying any of these labels are not used: the lagged baseline's excluded labels (= the band's) and LUTEAL.
        public static let skippedLabels: Set<ContextLabel> = Baseline.excludedLabels.union([.luteal])
    }
}
