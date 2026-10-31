import Foundation

extension SceneConstants.Forecast {

    // MARK: - LP6 C1 personal offset, shadow only (docs/plans/2026-10-22-lp6-calibration-trial-protocol.md)

    /// The trial's locked choices for candidate C1 (protocol sections 3, 5 and 6; Roger let the section 15 recommendations stand on
    /// 30 October 2026: 60 ± 15 minutes, λ ∈ {0.25, 0.5, 1, 2, 4}, weekly Monday 00:00, energy answers only, 5-minute correction
    /// groups). Changing one needs a dated amendment to the protocol; every shadow entry stores the values it was computed with.
    public enum PersonalOffset {
        /// Version of the C1 implementation, stored in every shadow entry. A change to how an entry is computed bumps it.
        /// 1.1.0 (31 October 2026): the weekly cutoff is Monday 00:00 in the device's time zone, not under the issue-time UTC
        /// offset, so a week with a daylight-saving change has one cutoff (`PersonalOffsetCalibration.weekCutoff`).
        public static let candidateVersion = "1.1.0"
        /// The five candidates, one per penalty weight λ (section 6), in this order in every record.
        public static let candidates: [(id: String, lambda: Double)] = [
            ("C1-λ0.25", 0.25), ("C1-λ0.5", 0.5), ("C1-λ1", 1), ("C1-λ2", 2), ("C1-λ4", 4),
        ]
        /// δ = k · 0.02 for k ∈ −4…6, i.e. δ ∈ {−0.08, …, +0.12} and θ₀ + δ on the calibrator's θ grid 0.25…0.45 (section 6).
        public static let deltaStep: Double = 0.02
        public static let deltaSteps: ClosedRange<Int> = -4...6
        /// The forecasts a response can be matched to were issued between 75 and 45 minutes before it, both ends included: target
        /// (issue + 60 minutes) within ±15 minutes of the answer (section 3, step 2).
        public static let matchEarliest: TimeInterval = 75 * 60
        public static let matchLatest: TimeInterval = 45 * 60
        /// Only records with this horizon are matched (section 3: h = 60 minutes; the LP3 records store theirs).
        public static let horizon: TimeInterval = 60 * 60
        /// An energy answer followed by another no more than 5 minutes later is a correction and is dropped; a chain keeps only its
        /// last answer (section 3, step 1; LP6-Q12).
        public static let correctionGap: TimeInterval = 5 * 60
        /// The weekly estimation cutoff is Monday 00:00 local (section 6, LP6-Q7), in the device's zone at issue. 1970-01-05, day 4
        /// of the Unix epoch, was a Monday.
        public static let epochMondayDay = 4
    }
}
