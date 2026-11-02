import Foundation

/// RD-1's constants (shadow only; `SWCBandUncertainty`). None of them reaches an engine output, a fingerprint or anything the app
/// shows: they shape a probability vector that is recorded for evaluation and never drawn.
extension EngineParameters {
    public enum SWCUncertainty {
        /// The AR(1) coefficient of nightly ln HRV is estimated with the engine's adjacent-pair estimator (`AdjacentPairPhi`, built
        /// for the confirmation layer's φ, Phase 7 Task 10), with that estimator's constants: shrink towards φ₀ = 0.4 (the midpoint
        /// of spec 7.1's "0.3–0.6 in healthy people") with the weight of 30 prior pairs, φ₀ alone below 10 pairs, bounds [0, 0.8].
        public static let phiShrinkTarget: Double = AcuteScale.phiShrinkTarget
        public static let phiPriorPairs: Double = AcuteScale.phiPriorPairs
        public static let phiMinimumPairs: Int = AcuteScale.phiMinimumPairs
        public static let phiBounds: ClosedRange<Double> = AcuteScale.phiBounds

        /// The σ posterior is integrated where its log density is within this many nats of its peak (e^−40 ≈ 4 × 10⁻¹⁸ of the
        /// peak); what lies outside cannot move a probability by more than about that.
        public static let quadratureTailNats: Double = 40
        /// Composite Simpson intervals per piece of the integration range (even). At ν = 2.5 (a long left tail) 2,000 intervals are
        /// within about 2e-10 of an 8,000-interval sum, and closer at larger ν; the pinned fixtures agree with the independent
        /// reference (`tools/rd1_band_uncertainty_reference.py`) to better than 1e-8.
        public static let quadratureIntervals: Int = 2_000
        /// Bisection steps for each end of the integration range (a fixed count, so the range is the same bit pattern every time).
        public static let quadratureBisectionSteps: Int = 200
    }
}
