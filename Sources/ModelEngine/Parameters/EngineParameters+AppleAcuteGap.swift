import Foundation

// The Apple acute-gap candidates' constants (preregistration `docs/plans/2026-11-02-apple-acute-gap-preregistration.md`, section 4,
// approved by Roger on 3 November 2026; Stage A, lab only). Production reads none of them: `AppleAcuteParts.production` turns every
// part off, so ModelEngine 2.19.0's outputs are unchanged bit for bit.
extension EngineParameters {

    public enum AppleAcuteGap {
        /// The route baseline M_t (section 4.1): rows t−63…t−7, 57 rows.
        public static let routeWindowStartDays: Int = 63
        /// The route baseline's lagged end t−7, the existing baseline's (Miller 2020: the illness's first nights do not lift it).
        public static let routeWindowEndDays: Int = Baseline.lagEndDays
        /// At least 14 eligible rows with a sleeping RHR, otherwise no M_t.
        public static let routeMinimumRows: Int = 14
        /// The route red's run length n (C1, C2: n = 3).
        public static let routeNights: Int = 3
        /// The co-gate (C3): the confirming row and the two before, all route-elevated.
        public static let coGateNights: Int = 3
        /// C5: the baseline's fallback window t−35…t−7 when t−21…t−7 holds fewer than 10 valid nights.
        public static let baselineFallbackWindowStartDays: Int = 35
        /// C6: the R0 multiplier for every R0 label on Apple Watch nights (CLOCK_SHIFT's since phase 7 Task 15).
        public static let uniformR0Multiplier: Double = 1.25
    }
}
