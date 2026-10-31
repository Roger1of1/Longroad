import Foundation

/// SplitMix64 (Steele, Lea & Flood 2014; https://prng.di.unimi.it/splitmix64.c), the generator of every bootstrap. Integer
/// arithmetic only, so a seed gives the same stream on every platform.
struct TrialRandom {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// Uniform in 0..<bound (Lemire's multiply-and-reject: no modulo bias).
    mutating func index(below bound: Int) -> Int {
        precondition(bound > 0, "an empty range has no index")
        let range = UInt64(bound)
        var product = next().multipliedFullWidth(by: range)
        if product.low < range {
            let threshold = (0 &- range) % range
            while product.low < threshold {
                product = next().multipliedFullWidth(by: range)
            }
        }
        return Int(product.high)
    }
}

/// Means, the participant-level SD and the two bootstraps of section 7. Sums run in a fixed order, so results are bit-identical
/// for the same input on every platform (only +, −, ×, ÷ are used, which IEEE 754 rounds correctly everywhere).
public enum TrialStatistics {

    /// A 95 % bootstrap interval.
    public struct Interval: Sendable, Equatable {
        public let lower: Double
        public let upper: Double
    }

    static func mean(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        var sum = 0.0
        for value in values { sum += value }
        return sum / Double(values.count)
    }

    /// The sample SD (n − 1); nil with fewer than two values.
    static func sampleSD(_ values: [Double]) -> Double? {
        guard values.count >= 2, let mean = mean(values) else { return nil }
        var squares = 0.0
        for value in values { squares += (value - mean) * (value - mean) }
        return (squares / Double(values.count - 1)).squareRoot()
    }

    /// The paired participant bootstrap: `columns[c][i]` is participant i's value for statistic c (every column has one value per
    /// participant). Each resample draws the participants once, with replacement, and the same draw serves every column; the
    /// statistic is the mean of the drawn values. nil intervals with fewer than two participants.
    static func participantBootstrap(_ columns: [[Double]], resamples: Int = TrialConstants.resamples) -> [Interval?] {
        guard let count = columns.first?.count, count >= 2, columns.allSatisfy({ $0.count == count }) else {
            return columns.map { _ in nil }
        }
        var random = TrialRandom(seed: TrialConstants.bootstrapSeed)
        var replicates = [[Double]](repeating: [], count: columns.count)
        for index in replicates.indices { replicates[index].reserveCapacity(resamples) }
        var draw = [Int](repeating: 0, count: count)
        for _ in 0..<resamples {
            for slot in 0..<count { draw[slot] = random.index(below: count) }
            for (column, values) in columns.enumerated() {
                var sum = 0.0
                for participant in draw { sum += values[participant] }
                replicates[column].append(sum / Double(count))
            }
        }
        return replicates.map { interval(sorted: $0.sorted()) }
    }

    /// The moving-block bootstrap for one participant (section 7): `days` are the local days of the pairs and `values` their paired
    /// differences. The span from the first to the last day (D days, empty days included) is rebuilt from ⌈D / 7⌉ blocks of 7
    /// consecutive days (a single block of D days when D < 7) whose starts are drawn uniformly, cut to D days; the statistic is the
    /// mean over the pairs on the drawn days (a day drawn twice counts twice). Resamples without any pair are skipped. nil without
    /// pairs.
    static func blockBootstrap(days: [Int], values: [Double], resamples: Int = TrialConstants.resamples) -> Interval? {
        precondition(days.count == values.count, "one day per value")
        guard let first = days.min(), let last = days.max() else { return nil }
        let span = last - first + 1
        var byDay = [[Double]](repeating: [], count: span)
        for (day, value) in zip(days, values) { byDay[day - first].append(value) }
        let length = min(TrialConstants.blockDays, span)
        let starts = span - length + 1
        let blocks = (span + length - 1) / length
        var random = TrialRandom(seed: TrialConstants.bootstrapSeed)
        var replicates: [Double] = []
        replicates.reserveCapacity(resamples)
        for _ in 0..<resamples {
            var sum = 0.0
            var count = 0
            var taken = 0
            for _ in 0..<blocks {
                let start = random.index(below: starts)
                for offset in 0..<length where taken < span {
                    for value in byDay[start + offset] {
                        sum += value
                        count += 1
                    }
                    taken += 1
                }
            }
            if count > 0 { replicates.append(sum / Double(count)) }
        }
        return interval(sorted: replicates.sorted())
    }

    /// The percentile interval: the inverse empirical distribution at 2.5 % and 97.5 % (index ⌈p · B⌉ − 1).
    static func interval(sorted: [Double]) -> Interval? {
        guard !sorted.isEmpty else { return nil }
        return Interval(
            lower: quantile(sorted: sorted, perMille: TrialConstants.lowerQuantilePerMille),
            upper: quantile(sorted: sorted, perMille: TrialConstants.upperQuantilePerMille)
        )
    }

    /// The value at index ⌈p · B⌉ − 1 of `sorted`, p = `perMille` / 1000.
    static func quantile(sorted: [Double], perMille: Int) -> Double {
        let rank = (sorted.count * perMille + 999) / 1_000 - 1
        return sorted[min(max(rank, 0), sorted.count - 1)]
    }
}
