import Foundation

/// The Brier score of a probability forecast for a binary event, (p − 1{event})² (Brier 1950, Mon. Wea. Rev. 78, 1–3, in its usual
/// one-term form). Lower is better; strictly proper.
public enum BrierScore {

    public static func score(probability: Double, occurred: Bool) -> Double {
        let difference = probability - (occurred ? 1 : 0)
        return difference * difference
    }
}

/// The CORP reliability diagram of probability forecasts for a binary event and the CORP decomposition of their mean Brier score
/// (Dimitriadis, Gneiting & Jordan 2021, "Stable reliability diagrams for probabilistic classifiers", PNAS 118(8) e2016191118,
/// https://doi.org/10.1073/pnas.2016191118, arXiv 2008.03033).
///
/// The calibration curve is the isotonic regression of the outcomes on the forecasts, found with the pool-adjacent-violators
/// algorithm (Ayer et al. 1955, Ann. Math. Statist. 26, 641–647): the nondecreasing function of the forecast value that minimises the
/// squared error to the outcomes. Equal forecast values are pooled first, so the curve is a function of the forecast; adjacent blocks
/// are then pooled while the earlier one's event rate is at least the later one's. The bins are therefore chosen by the data, not
/// fixed in advance, and their event rates rise strictly. Counts are integers and the pooling compares event rates by exact integer
/// cross-multiplication, so the bins do not depend on rounding or on the order of the cases.
///
/// With S̄ the mean Brier score of the forecasts, S̄_C that of the recalibrated forecasts (each case's bin event rate) and S̄_R that
/// of the constant climatological forecast ȳ (the sample event rate):
///
///     MCB = S̄ − S̄_C ≥ 0,   DSC = S̄_R − S̄_C ≥ 0,   UNC = S̄_R = ȳ(1 − ȳ),   S̄ = MCB − DSC + UNC.
///
/// MCB ≥ 0 because the forecasts themselves are a nondecreasing function of the forecast and the isotonic fit minimises the squared
/// error among those; DSC ≥ 0 because a constant is one too. Not implemented: the paper's consistency and confidence bands.
public struct BinaryReliability: Sendable, Equatable, Codable {

    /// One block of the pool-adjacent-violators fit: the forecasts from `lowestForecast` to `highestForecast` (both seen in the data)
    /// are recalibrated to `eventRate`.
    public struct Bin: Sendable, Equatable, Codable {
        public let lowestForecast: Double
        public let highestForecast: Double
        public let count: Int
        public let events: Int

        public init(lowestForecast: Double, highestForecast: Double, count: Int, events: Int) {
            self.lowestForecast = lowestForecast
            self.highestForecast = highestForecast
            self.count = count
            self.events = events
        }

        /// The recalibrated probability (the conditional event probability of the bin).
        public var eventRate: Double { Double(events) / Double(count) }
    }

    public let count: Int
    public let events: Int
    /// Ascending by forecast; event rates strictly rising.
    public let bins: [Bin]
    /// S̄: the mean Brier score of the forecasts, summed in ascending (forecast, outcome) order.
    public let meanScore: Double
    /// S̄_C: the mean Brier score of the recalibrated forecasts, Σ_bins e(c − e)/c over n.
    public let calibratedScore: Double
    /// S̄_R: the mean Brier score of the climatological forecast ȳ, E(n − E)/n over n (the same expression for one bin of all cases).
    public let climatologyScore: Double

    public var miscalibration: Double { meanScore - calibratedScore }
    public var discrimination: Double { climatologyScore - calibratedScore }
    public var uncertainty: Double { climatologyScore }

    /// The reliability of `forecasts` against `outcomes` (same length, same order). nil without cases or when a forecast is not a
    /// finite probability in [0, 1].
    public static func corp(forecasts: [Double], outcomes: [Bool]) -> BinaryReliability? {
        precondition(forecasts.count == outcomes.count, "forecasts and outcomes must pair up")
        guard !forecasts.isEmpty, forecasts.allSatisfy({ $0.isFinite && $0 >= 0 && $0 <= 1 }) else { return nil }
        // `+ 0` turns −0 into +0, so equal forecasts are equal bit for bit whatever their order.
        let cases: [(forecast: Double, event: Int)] = zip(forecasts, outcomes).map { ($0 + 0, $1 ? 1 : 0) }
        let sorted = cases.sorted { lhs, rhs in (lhs.forecast, lhs.event) < (rhs.forecast, rhs.event) }

        var scoreSum = 0.0
        var groups: [Bin] = []
        for item in sorted {
            scoreSum += BrierScore.score(probability: item.forecast, occurred: item.event == 1)
            if let last = groups.last, last.highestForecast == item.forecast {
                groups[groups.count - 1] = Bin(
                    lowestForecast: last.lowestForecast, highestForecast: last.highestForecast, count: last.count + 1,
                    events: last.events + item.event
                )
            } else {
                groups.append(Bin(lowestForecast: item.forecast, highestForecast: item.forecast, count: 1, events: item.event))
            }
        }
        let bins = poolAdjacentViolators(groups)

        let total = sorted.count
        let events = sorted.reduce(0) { $0 + $1.event }
        var calibratedSum = 0.0
        for bin in bins {
            calibratedSum += binScore(events: bin.events, count: bin.count)
        }
        let n = Double(total)
        return BinaryReliability(
            count: total, events: events, bins: bins, meanScore: scoreSum / n, calibratedScore: calibratedSum / n,
            climatologyScore: binScore(events: events, count: total) / n
        )
    }

    /// The pool-adjacent-violators fit of `groups` (ascending by forecast, one per distinct forecast value): a stack of blocks, each
    /// new group pooled into the top block while the top block's event rate is at least the new one's.
    static func poolAdjacentViolators(_ groups: [Bin]) -> [Bin] {
        var blocks: [Bin] = []
        blocks.reserveCapacity(groups.count)
        for group in groups {
            var current = group
            while let top = blocks.last, top.events * current.count >= current.events * top.count {
                blocks.removeLast()
                current = Bin(
                    lowestForecast: top.lowestForecast, highestForecast: current.highestForecast, count: top.count + current.count,
                    events: top.events + current.events
                )
            }
            blocks.append(current)
        }
        return blocks
    }

    /// The summed Brier score of c cases with e events all forecast e/c: e(1 − e/c)² + (c − e)(e/c)² = e(c − e)/c.
    static func binScore(events: Int, count: Int) -> Double {
        Double(events) * Double(count - events) / Double(count)
    }

    init(count: Int, events: Int, bins: [Bin], meanScore: Double, calibratedScore: Double, climatologyScore: Double) {
        self.count = count
        self.events = events
        self.bins = bins
        self.meanScore = meanScore
        self.calibratedScore = calibratedScore
        self.climatologyScore = climatologyScore
    }
}
