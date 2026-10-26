import Foundation

extension InsightsConstants {
    /// LP3 issued-forecast evaluation (preregistration docs/plans/2026-10-22-lp3-issued-forecast-evaluation.md). Pilot choices locked
    /// before any comparison; they are not validated defaults. The horizon and response window live in each issued record.
    public enum ForecastEvaluation {
        /// An energy response followed by another within less than this many seconds is treated as corrected and dropped
        /// (preregistration section 3).
        public static let correctionGap: TimeInterval = 15 * 60
        /// The clock-time baseline compares responses in the same local 3-hour bin of the day as the target (section 5).
        public static let clockBinHours = 3
        /// Energy bands, the same as the scorecard's (R-P7-32): 1–2 low, 3 mid, 4–5 high.
        public static let lowEnergy: ClosedRange<Int> = 1...2
        public static let midEnergy = 3
        public static let highEnergy: ClosedRange<Int> = 4...5
        /// Frequency ties are broken in this order (section 5). Mid is also every baseline's fallback when it has no history.
        public static let tieOrder: [EnergyBand] = [.mid, .low, .high]
    }
}
