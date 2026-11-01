import Foundation

/// How often outcomes fall inside central prediction intervals of one nominal probability (EV-3: the empirical 80 % and 95 %
/// coverage of the DLM's Student-t intervals, per feature and user). Integer counts, so the result does not depend on rounding;
/// the rate depends only on the counts, not on the order of recording.
public struct IntervalCoverage: Sendable, Equatable, Codable {

    /// The nominal probability p of the central interval, 0 < p < 1.
    public let nominal: Double
    /// Outcomes below the interval, inside it (endpoints included) and above it.
    public private(set) var below = 0
    public private(set) var inside = 0
    public private(set) var above = 0

    /// nil unless 0 < `nominal` < 1.
    public init?(nominal: Double) {
        guard nominal > 0, nominal < 1 else { return nil }
        self.nominal = nominal
    }

    public var count: Int { below + inside + above }

    /// The empirical coverage inside / count; nil before the first outcome.
    public var rate: Double? {
        count > 0 ? Double(inside) / Double(count) : nil
    }

    /// Records an outcome against an interval forecast `interval` (any interval, e.g. `StudentTPredictive.centralInterval`).
    public mutating func record(_ outcome: Double, in interval: ClosedRange<Double>) {
        if outcome < interval.lowerBound {
            below += 1
        } else if outcome > interval.upperBound {
            above += 1
        } else {
            inside += 1
        }
    }

    /// Records an outcome by its PIT value under a continuous predictive distribution: it lies in the central interval with
    /// probability p exactly when (1 − p)/2 ≤ PIT ≤ (1 + p)/2. No quantile is needed. A NaN PIT is not recorded.
    public mutating func record(pit: Double) {
        guard !pit.isNaN else { return }
        if pit < (1 - nominal) / 2 {
            below += 1
        } else if pit > (1 + nominal) / 2 {
            above += 1
        } else {
            inside += 1
        }
    }
}

/// A histogram of PIT values in B equal bins on [0, 1] (Gneiting, Balabdaoui & Raftery 2007): flat for calibrated forecasts,
/// U-shaped for underdispersed ones (intervals too narrow), hump-shaped for overdispersed ones, sloped for biased ones.
public struct PITHistogram: Sendable, Equatable, Codable {

    /// Counts per bin: a PIT value goes to bin ⌊PIT · B⌋ (in floating point), PIT = 1 to the last bin.
    public private(set) var counts: [Int]
    /// PIT values outside [0, 1] or NaN, not binned.
    public private(set) var rejected = 0

    /// nil unless `bins` ≥ 1.
    public init?(bins: Int) {
        guard bins >= 1 else { return nil }
        counts = [Int](repeating: 0, count: bins)
    }

    public var total: Int { counts.reduce(0, +) }

    public mutating func record(_ pit: Double) {
        guard pit >= 0, pit <= 1 else {
            rejected += 1
            return
        }
        let bin = min(Int((pit * Double(counts.count)).rounded(.down)), counts.count - 1)
        counts[bin] += 1
    }
}
