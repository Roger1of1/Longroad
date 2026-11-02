import Foundation

/// Proper scores and calibration diagnostics for offline forecast evaluation (EV-3 in
/// docs/research/2026-11-01-backend-and-prediction-research.md). Nothing here is called by an engine, the app or the widget, and
/// nothing here changes an engine's output: the replay lab, lr-inspect and the LP6 trial analysis can score forecasts with it once a
/// preregistration declares the target and the metric (EV-4; LP3 section 6 and LP6 sections 7 and 8.2 require that before any
/// probabilistic metric is reported).
///
/// What it computes, each with its source in the file that implements it:
/// - **Ordinal forecasts** (`OrdinalForecast`, `RankedProbability`, `SkillScore`): the ranked probability score, which is the sum
///   of the Brier scores of the cumulative events "category ≤ k"; the skill score against a reference forecast (a personal
///   climatology, persistence); and Weigel, Liniger & Appenzeller's (2007) debiased skill score for an M-member ensemble.
/// - **Binary events** (`BrierScore`, `BinaryReliability`): the Brier score and the CORP reliability diagram of Dimitriadis,
///   Gneiting & Jordan (2021), an isotonic (pool-adjacent-violators) calibration curve with the decomposition of the mean score into
///   miscalibration, discrimination and uncertainty.
/// - **Continuous forecasts** (`StudentTPredictive`, `NormalPredictive`, `IntervalCoverage`, `PITHistogram`): the closed-form CRPS
///   and the log score of a location-scale Student-t (the DLM's one-step predictive) and of a normal, the PIT value, and counters for
///   central-interval coverage and the PIT histogram.
/// - **Issued tiers** (`IssuedTierEvaluation`, 1.1.0): RD-1's tier probabilities against EV-4's target T1, tomorrow's issued tier,
///   with persistence and a trailing personal climatology as references, built from the pieces above.
///
/// Determinism: every sum runs in a fixed order (case order, or a total order on the values where the result must not depend on the
/// input order), and no `Dictionary` or `Set` is used. The ordinal and binary scores use only +, −, × and ÷, which IEEE 754 rounds
/// correctly, so they are bit-identical on every platform. The continuous scores also call `lgamma`, `exp`, `log`, `log1p`, `erfc`
/// and the engine's Student-t CDF, so, like the engines' fingerprints, they are reproducible on one platform but may differ in the
/// last bits between Linux and macOS (TS-4 in the research report).
public enum ForecastScoring {

    /// The harness version, for a report to name the code that computed its scores. Bump it with any change to what a score computes.
    public static let version = "forecast-scoring 1.1.0"
}
