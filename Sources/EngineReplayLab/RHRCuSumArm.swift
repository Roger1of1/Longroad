import Foundation

/// AC-1's Snyder-style CuSum arm (preregistration `docs/plans/2026-11-02-ac1-external-comparators-preregistration.md`, section
/// 2.2), reimplemented from the Methods of Mishra et al. 2020, "Pre-symptomatic detection of COVID-19 from smartwatch data", Nature
/// Biomedical Engineering 4:1208–1220 (doi 10.1038/s41551-020-00640-6), as run online in Alavi et al. 2022 (Nature Medicine
/// 28:175–184), with no code from the authors.
///
/// Published: residuals are standardised against a 28-day sliding baseline; the CuSum adds each zero-truncated positive difference,
/// C_t = max(0, C_{t−1} + z_t − k), with k half of the 90% quantile of the baseline residuals (short-term data) or of the 99%
/// quantile (long-term data); an alarm candidate is the first time C is significantly above the null distribution of the baseline's
/// statistics at the 0.01 level; a candidate is dropped when the statistic stops increasing within 24 hours; the system restarts
/// after more than 14 successive days without data. Adapted or assumed here (the preregistration's A6–A12): one value a night instead
/// of hourly resting heart rate (A6); at least 14 valid nights in the window, sample SD, no residual when the SD is 0 (A7); the R type 7
/// quantile (A8); k floored at 0 (A9); a night without a residual leaves C unchanged and is not significant (A10); the baseline is the
/// first 28 nights with a residual after a start or restart (A11); red = significant on two calendar-consecutive nights with C still
/// rising, or red the night before (A12). The paper's removal of an alarm whose statistic returns to zero within 48 hours cannot undo a
/// night already shown in real time, so it is not applied.
public enum RHRCuSumArm {

    /// One cell of the preregistered grid (section 3): the residual quantile behind k and the multiplier m on the null's critical value.
    public struct Settings: Sendable, Hashable {
        /// q: k = ½ · Q_q(baseline residuals). Published 0.90 (short-term) and 0.99 (long-term).
        public let referenceQuantile: Double
        /// m: significant iff the empirical p-value of C against m × the null values is below α (published m = 1).
        public let thresholdMultiplier: Double

        public init(referenceQuantile: Double, thresholdMultiplier: Double) {
            self.referenceQuantile = referenceQuantile
            self.thresholdMultiplier = thresholdMultiplier
        }

        /// Mishra et al. 2020, short-term data.
        public static let shortTerm = Settings(referenceQuantile: 0.90, thresholdMultiplier: 1)
        /// Mishra et al. 2020, long-term data.
        public static let longTerm = Settings(referenceQuantile: 0.99, thresholdMultiplier: 1)
    }

    /// The sliding baseline, calendar nights before tonight (published 28 days).
    public static let windowNights = 28
    /// A7: valid nights the window needs for a residual.
    public static let minimumWindowNights = 14
    /// A11: nights with a residual in a baseline (calibration).
    public static let calibrationNights = 28
    /// k = this fraction of the residual quantile (published one half).
    public static let referenceFraction = 0.5
    /// Significance level of the alarm candidate (published 0.01).
    public static let alpha = 0.01
    /// More than this many consecutive nights without a value restart the arm (published 14 days).
    public static let restartGapNights = 14

    /// The statistic after one night.
    public struct Night: Sendable, Equatable {
        /// z_t; nil when the night has no value or its window too few.
        public let residual: Double?
        /// C after this night; nil while calibrating (or before the first calibration completes).
        public let statistic: Double?
        /// The calibration's null distribution of C (empty while calibrating).
        public let null: [Double]
        /// The arm restarted on this night (more than `restartGapNights` nights without a value before it).
        public let restarted: Bool
    }

    /// Standardised residuals against the sliding window (A7). They do not depend on the settings.
    public static func residuals(_ series: [ComparatorNight]) -> [Double?] {
        var window: [(night: Int, value: Double)] = []
        var start = 0
        var result: [Double?] = []
        result.reserveCapacity(series.count)
        for entry in series {
            while start < window.count, window[start].night < entry.night - windowNights {
                start += 1
            }
            let values = window[start...].map(\.value)
            var residual: Double?
            if let value = entry.rhr, values.count >= minimumWindowNights {
                var sum = 0.0
                for v in values { sum += v }
                let mean = sum / Double(values.count)
                var squares = 0.0
                for v in values { squares += (v - mean) * (v - mean) }
                let sd = (squares / Double(values.count - 1)).squareRoot()
                if sd > 0 { residual = (value - mean) / sd }
            }
            result.append(residual)
            if let value = entry.rhr {
                window.append((entry.night, value))
            }
        }
        return result
    }

    /// The statistic path for one reference quantile (A9–A11); it is shared by every multiplier.
    public static func statistics(_ series: [ComparatorNight], residuals: [Double?], referenceQuantile: Double) -> [Night] {
        precondition(residuals.count == series.count, "one residual per night")
        var result: [Night] = []
        result.reserveCapacity(series.count)
        var baseline: [Double] = []
        var null: [Double] = []
        var reference = 0.0
        var statistic = 0.0
        var lastValueNight: Int?
        for (entry, residual) in zip(series, residuals) {
            var restarted = false
            if entry.rhr != nil {
                if let last = lastValueNight, entry.night - last - 1 > restartGapNights {
                    baseline = []
                    null = []
                    statistic = 0
                    restarted = true
                }
                lastValueNight = entry.night
            }
            if null.isEmpty {
                // Calibrating: collect the baseline residuals; on the last one set k and run C over them for the null.
                if let residual {
                    baseline.append(residual)
                    if baseline.count == calibrationNights {
                        let quantile = ReplayReport.quantile(baseline.sorted(), referenceQuantile) ?? 0
                        reference = max(0, referenceFraction * quantile)
                        statistic = 0
                        for z in baseline {
                            statistic = max(0, statistic + z - reference)
                            null.append(statistic)
                        }
                    }
                }
                result.append(Night(residual: residual, statistic: nil, null: [], restarted: restarted))
                continue
            }
            if let residual {
                statistic = max(0, statistic + residual - reference)
            }
            result.append(Night(residual: residual, statistic: statistic, null: null, restarted: restarted))
        }
        return result
    }

    /// The alert of every night (one per series entry).
    public static func alerts(_ series: [ComparatorNight], settings: Settings) -> [ComparatorAlert] {
        let nights = statistics(series, residuals: residuals(series), referenceQuantile: settings.referenceQuantile)
        return alerts(series, nights: nights, thresholdMultiplier: settings.thresholdMultiplier)
    }

    /// The same, from a statistic path computed once by `statistics(_:residuals:referenceQuantile:)`.
    public static func alerts(_ series: [ComparatorNight], nights: [Night], thresholdMultiplier: Double) -> [ComparatorAlert] {
        precondition(nights.count == series.count, "one statistic per night")
        var result: [ComparatorAlert] = []
        result.reserveCapacity(series.count)
        var previous: (night: Int, significant: Bool, statistic: Double, red: Bool)?
        for (entry, night) in zip(series, nights) {
            guard let statistic = night.statistic, night.residual != nil else {
                previous = nil
                result.append(.unavailable)
                continue
            }
            let significant = isSignificant(statistic, null: night.null, multiplier: thresholdMultiplier)
            var red = false
            if significant, let previous, previous.night == entry.night - 1, previous.significant {
                red = statistic > previous.statistic || previous.red
            }
            result.append(red ? .red : significant ? .yellow : .green)
            previous = (entry.night, significant, statistic, red)
        }
        return result
    }

    /// C > 0 and its empirical p-value against m × the null values, #{m · null ≥ C} / |null|, is below α. With the 28-value null and
    /// α = 0.01 that is C above m × every null value.
    static func isSignificant(_ statistic: Double, null: [Double], multiplier: Double) -> Bool {
        guard statistic > 0, !null.isEmpty else { return false }
        let atLeast = null.reduce(0) { $0 + (multiplier * $1 >= statistic ? 1 : 0) }
        return Double(atLeast) / Double(null.count) < alpha
    }
}
