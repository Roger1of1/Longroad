import Foundation
import Testing
@testable import ForecastScoring

/// CORP: the pool-adjacent-violators bins, the decomposition S̄ = MCB − DSC + UNC, and the PAV fit against a brute-force isotonic
/// regression. The hand example is also worked in exact rationals by tools/forecast_scoring_reference.py (section 4), which finds
/// the isotonic fit by enumerating partitions rather than by PAV.
@Suite("ForecastScoring: CORP reliability, the pool-adjacent-violators fit and the Brier decomposition")
struct BinaryReliabilityTests {

    @Test("By hand: forecasts 0.1, 0.3, 0.3, 0.6, 0.8 with outcomes 0, 1, 0, 0, 1")
    func handExample() throws {
        // The tie at 0.3 pools to 1/2; 1/2 > 0 at 0.6 pools again to {0.3, 0.3, 0.6} at 1/3; 0 ≤ 1/3 ≤ 1 holds. S̄ = (0.01 + 0.49 +
        // 0.09 + 0.36 + 0.04) / 5 = 0.198; S̄_C = (1 · 2 / 3) / 5 = 2/15; ȳ = 2/5, UNC = 6/25; MCB = 97/1500, DSC = 8/75.
        let reliability = try #require(BinaryReliability.corp(
            forecasts: [0.1, 0.3, 0.3, 0.6, 0.8], outcomes: [false, true, false, false, true]
        ))
        #expect(reliability.bins == [
            BinaryReliability.Bin(lowestForecast: 0.1, highestForecast: 0.1, count: 1, events: 0),
            BinaryReliability.Bin(lowestForecast: 0.3, highestForecast: 0.6, count: 3, events: 1),
            BinaryReliability.Bin(lowestForecast: 0.8, highestForecast: 0.8, count: 1, events: 1),
        ])
        #expect(reliability.count == 5 && reliability.events == 2)
        #expect(abs(reliability.meanScore - 0.198) < 1e-15)
        #expect(abs(reliability.calibratedScore - 2.0 / 15) < 1e-15)
        #expect(abs(reliability.uncertainty - 0.24) < 1e-15)
        #expect(abs(reliability.miscalibration - 97.0 / 1500) < 1e-15)
        #expect(abs(reliability.discrimination - 8.0 / 75) < 1e-15)
        let recomposed = reliability.miscalibration - reliability.discrimination + reliability.uncertainty
        #expect(abs(recomposed - reliability.meanScore) < 1e-15)
    }

    @Test("Calibrated forecasts are left as they are: MCB = 0 exactly (dyadic case)")
    func calibratedForecasts() throws {
        // 0.25 four times with one event, 0.75 four times with three: each bin's rate is its forecast. S̄ = S̄_C = (3/4 + 3/4) / 8 =
        // 0.1875, UNC = 1/4, DSC = 1/16.
        let forecasts = [Double](repeating: 0.25, count: 4) + [Double](repeating: 0.75, count: 4)
        let outcomes = [true, false, false, false, true, true, true, false]
        let reliability = try #require(BinaryReliability.corp(forecasts: forecasts, outcomes: outcomes))
        #expect(reliability.bins.map(\.eventRate) == [0.25, 0.75])
        #expect(reliability.meanScore == 0.1875 && reliability.calibratedScore == 0.1875)
        #expect(reliability.miscalibration == 0 && reliability.uncertainty == 0.25 && reliability.discrimination == 0.0625)
    }

    @Test("A constant forecast: one bin, DSC = 0 exactly, MCB = (x − ȳ)², UNC = ȳ(1 − ȳ)")
    func constantForecast() throws {
        // 0.5 ten times, three events: ȳ = 0.3, UNC = 0.21, S̄ = 0.25, MCB = 0.04.
        let outcomes = (0..<10).map { $0 < 3 }
        let reliability = try #require(BinaryReliability.corp(forecasts: [Double](repeating: 0.5, count: 10), outcomes: outcomes))
        #expect(reliability.bins.count == 1)
        #expect(reliability.discrimination == 0)
        #expect(reliability.meanScore == 0.25)
        #expect(abs(reliability.uncertainty - 0.21) < 1e-15)
        #expect(abs(reliability.miscalibration - 0.04) < 1e-15)
    }

    /// Distinct forecast values ascending with their (count, events), as CORP pools them before PAV.
    static func groups(_ forecasts: [Double], _ outcomes: [Bool]) -> [(value: Double, count: Int, events: Int)] {
        var groups: [(value: Double, count: Int, events: Int)] = []
        for (value, event) in zip(forecasts, outcomes).sorted(by: { $0.0 < $1.0 }) {
            if let last = groups.last, last.value == value {
                groups[groups.count - 1] = (value, last.count + 1, last.events + (event ? 1 : 0))
            } else {
                groups.append((value, 1, event ? 1 : 0))
            }
        }
        return groups
    }

    /// The isotonic least-squares fit by brute force: among all partitions of the groups into contiguous blocks whose event rates do
    /// not decrease, the one with the least squared error (the isotonic fit is such a partition, and it is the unique minimiser).
    /// Returns the fitted rate per group and the summed squared error.
    static func bruteForce(_ groups: [(value: Double, count: Int, events: Int)]) -> (rates: [Double], error: Double) {
        var best: (rates: [Double], error: Double)?
        for mask in 0..<(1 << (groups.count - 1)) {
            var blocks: [(count: Int, events: Int, size: Int)] = [(groups[0].count, groups[0].events, 1)]
            for index in 1..<groups.count {
                if mask & (1 << (index - 1)) != 0 {
                    blocks.append((groups[index].count, groups[index].events, 1))
                } else {
                    let last = blocks.removeLast()
                    blocks.append((last.count + groups[index].count, last.events + groups[index].events, last.size + 1))
                }
            }
            let rising = zip(blocks, blocks.dropFirst()).allSatisfy { $0.events * $1.count <= $1.events * $0.count }
            guard rising else { continue }
            var error = 0.0
            var rates: [Double] = []
            for block in blocks {
                error += Double(block.events) * Double(block.count - block.events) / Double(block.count)
                rates += [Double](repeating: Double(block.events) / Double(block.count), count: block.size)
            }
            if best == nil || error < best!.error - 1e-12 {
                best = (rates, error)
            }
        }
        return best!
    }

    @Test("PAV on 300 random data sets: bins rise strictly, equal the brute-force isotonic fit, MCB and DSC ≥ 0, order-free")
    func poolAdjacentViolators() throws {
        var random = ScoringRandom(seed: 0x434F_5250)
        for _ in 0..<300 {
            let count = 1 + random.below(10)
            // Forecasts on a coarse grid, so ties are common.
            let forecasts = (0..<count).map { _ in Double(random.below(6)) / 5 }
            let outcomes = (0..<count).map { _ in random.below(2) == 1 }
            let reliability = try #require(BinaryReliability.corp(forecasts: forecasts, outcomes: outcomes))
            let bins = reliability.bins
            #expect(bins.reduce(0) { $0 + $1.count } == count && bins.reduce(0) { $0 + $1.events } == reliability.events)
            for (lower, upper) in zip(bins, bins.dropFirst()) {
                #expect(lower.events * upper.count < upper.events * lower.count, "event rates rise strictly")
                #expect(lower.highestForecast < upper.lowestForecast)
            }
            // Against brute force: the same fitted rate for every distinct forecast value, the same squared error.
            let groups = Self.groups(forecasts, outcomes)
            let expected = Self.bruteForce(groups)
            var fitted: [Double] = []
            for group in groups {
                let bin = try #require(bins.first { $0.lowestForecast <= group.value && group.value <= $0.highestForecast })
                fitted.append(bin.eventRate)
            }
            #expect(zip(fitted, expected.rates).allSatisfy { abs($0 - $1) < 1e-12 }, "\(forecasts) \(outcomes)")
            #expect(abs(reliability.calibratedScore - expected.error / Double(count)) < 1e-12)
            #expect(reliability.miscalibration >= -1e-15 && reliability.discrimination >= -1e-15)
            // The order of the cases does not matter, bit for bit.
            let order = (0..<count).sorted { (($0 * 7 + 3) % count, $0) < (($1 * 7 + 3) % count, $1) }.reversed()
            let shuffled = try #require(BinaryReliability.corp(forecasts: order.map { forecasts[$0] }, outcomes: order.map { outcomes[$0] }))
            #expect(shuffled == reliability)
        }
    }

    @Test("PAV is idempotent: recalibrating the recalibrated forecasts changes no bin, and their MCB is 0")
    func idempotent() throws {
        var random = ScoringRandom(seed: 0x4944_454D)
        for _ in 0..<200 {
            let count = 2 + random.below(30)
            let forecasts = (0..<count).map { _ in Double(random.below(101)) / 100 }
            let outcomes = (0..<count).map { _ in random.below(3) == 0 }
            let reliability = try #require(BinaryReliability.corp(forecasts: forecasts, outcomes: outcomes))
            let recalibrated = try forecasts.map { value in
                try #require(reliability.bins.first { $0.lowestForecast <= value && value <= $0.highestForecast }).eventRate
            }
            let again = try #require(BinaryReliability.corp(forecasts: recalibrated, outcomes: outcomes))
            #expect(again.bins.map(\.count) == reliability.bins.map(\.count))
            #expect(again.bins.map(\.events) == reliability.bins.map(\.events))
            #expect(again.bins.map(\.eventRate) == reliability.bins.map(\.eventRate))
            #expect(again.calibratedScore == reliability.calibratedScore && again.discrimination == reliability.discrimination)
            #expect(abs(again.miscalibration) < 1e-15)
        }
    }

    @Test("Invalid input gives nil; −0 and +0 are one forecast value whatever the order")
    func invalidInput() throws {
        #expect(BinaryReliability.corp(forecasts: [], outcomes: []) == nil)
        #expect(BinaryReliability.corp(forecasts: [0.5, 1.2], outcomes: [true, false]) == nil)
        #expect(BinaryReliability.corp(forecasts: [.nan], outcomes: [true]) == nil)
        #expect(BinaryReliability.corp(forecasts: [-0.1], outcomes: [true]) == nil)
        let zeros = try #require(BinaryReliability.corp(forecasts: [-0.0, 0.0, 0.5], outcomes: [false, true, true]))
        let reversed = try #require(BinaryReliability.corp(forecasts: [0.0, -0.0, 0.5], outcomes: [true, false, true]))
        #expect(zeros == reversed)
        #expect(zeros.bins.first?.count == 2 && zeros.bins.first?.lowestForecast.sign == .plus)
        #expect(BrierScore.score(probability: 0.7, occurred: true) == (0.7 - 1) * (0.7 - 1))
    }
}
