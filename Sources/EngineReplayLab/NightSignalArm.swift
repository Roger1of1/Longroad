import Foundation

/// One night as the external comparator arms read it (AC-1, preregistration
/// `docs/plans/2026-11-02-ac1-external-comparators-preregistration.md`, section 2): the life-plan night index, which orders the
/// series and tells calendar-consecutive nights apart, and the overnight sleeping RHR the detector saw (nil: the night has no value).
public struct ComparatorNight: Sendable, Equatable {
    public let night: Int
    public let rhr: Double?

    public init(night: Int, rhr: Double?) {
        self.night = night
        self.rhr = rhr.flatMap { $0.isFinite ? $0 : nil }
    }

    /// A run's series: one entry per engine row, in row order (`DayTrace.night` increases with the row).
    public static func series(_ days: [DayTrace]) -> [ComparatorNight] {
        days.map { ComparatorNight(night: $0.night, rhr: $0.rhr) }
    }
}

/// A comparator arm's alert on one night.
public enum ComparatorAlert: Sendable, Equatable {
    /// Nothing to say: no value tonight, no baseline yet, or the arm is calibrating.
    case unavailable
    case green
    case yellow
    case red
}

/// AC-1's NightSignal-style arm (preregistration section 2.1), reimplemented from the Methods of Alavi et al. 2022, "Real-time
/// alerting system for COVID-19 and other stress events using wearable data", Nature Medicine 28:175–184
/// (doi 10.1038/s41591-021-01593-2), with no code from the authors.
///
/// Published: the baseline is the streaming median of the overnight RHR; a night is red when its RHR is at least 4 bpm above the
/// baseline on two consecutive nights; 3 bpm above marks yellow. Assumed here (the preregistration's A1–A6): tonight is not in its
/// own baseline (A1); earlier alert nights stay in it (A2); an even count takes the mean of the two middle values (A3); alerts start
/// once 14 earlier nights have a value (A4); a missing night breaks the run of elevated nights (A5); the input is the lab's nightly
/// sleeping RHR, not the paper's 00:00–07:00 average (A6). The paper's six-state machine is not reproduced, only its thresholds and
/// its red rule; yellow is kept for completeness and never scored.
public enum NightSignalArm {

    /// One cell of the preregistered grid (section 3): the red threshold δ above the baseline and the number of
    /// calendar-consecutive elevated nights a red needs.
    public struct Settings: Sendable, Hashable {
        /// δ, bpm (published 4).
        public let redDelta: Double
        /// n (published 2).
        public let nights: Int

        public init(redDelta: Double, nights: Int) {
            precondition(nights >= 1, "a red needs at least one elevated night")
            self.redDelta = redDelta
            self.nights = nights
        }

        /// Alavi et al. 2022: 4 bpm on two consecutive nights.
        public static let published = Settings(redDelta: 4, nights: 2)

        /// Yellow one bpm under the red threshold (published 3 bpm for δ = 4).
        public var yellowDelta: Double { redDelta - 1 }
    }

    /// A4: earlier nights with a value before the baseline counts.
    public static let minimumBaselineNights = 14

    /// The streaming median of the earlier nights' values, before each night (A1–A4); nil until `minimumBaselineNights` earlier
    /// nights have a value. It does not depend on the settings, so a grid computes it once per series.
    public static func baselines(_ series: [ComparatorNight]) -> [Double?] {
        var sorted: [Double] = []
        sorted.reserveCapacity(series.count)
        var result: [Double?] = []
        result.reserveCapacity(series.count)
        for entry in series {
            result.append(sorted.count >= minimumBaselineNights ? median(sorted) : nil)
            if let value = entry.rhr {
                sorted.insert(value, at: insertionIndex(of: value, in: sorted))
            }
        }
        return result
    }

    /// The alert of every night (one per series entry).
    public static func alerts(_ series: [ComparatorNight], settings: Settings) -> [ComparatorAlert] {
        alerts(series, baselines: baselines(series), settings: settings)
    }

    /// The same, with the baselines computed once by `baselines(_:)`.
    public static func alerts(_ series: [ComparatorNight], baselines: [Double?], settings: Settings) -> [ComparatorAlert] {
        precondition(baselines.count == series.count, "one baseline per night")
        var result: [ComparatorAlert] = []
        result.reserveCapacity(series.count)
        // Elevated nights in a row ending at `runNight` (calendar-consecutive; A5).
        var runLength = 0
        var runNight: Int?
        for (entry, baseline) in zip(series, baselines) {
            guard let value = entry.rhr, let baseline else {
                runLength = 0
                runNight = nil
                result.append(.unavailable)
                continue
            }
            let deviation = value - baseline
            if deviation >= settings.redDelta {
                runLength = runNight == entry.night - 1 ? runLength + 1 : 1
                runNight = entry.night
            } else {
                runLength = 0
                runNight = nil
            }
            if runLength >= settings.nights {
                result.append(.red)
            } else if deviation >= settings.yellowDelta {
                result.append(.yellow)
            } else {
                result.append(.green)
            }
        }
        return result
    }

    /// Median of a sorted, non-empty array (A3: the mean of the two middle values for an even count).
    static func median(_ sorted: [Double]) -> Double {
        let middle = sorted.count / 2
        return sorted.count % 2 == 1 ? sorted[middle] : (sorted[middle - 1] + sorted[middle]) / 2
    }

    /// First index whose value is greater than `value` (equal values keep their arrival order; the median does not depend on it).
    static func insertionIndex(of value: Double, in sorted: [Double]) -> Int {
        var low = 0
        var high = sorted.count
        while low < high {
            let mid = (low + high) / 2
            if sorted[mid] <= value {
                low = mid + 1
            } else {
                high = mid
            }
        }
        return low
    }
}
