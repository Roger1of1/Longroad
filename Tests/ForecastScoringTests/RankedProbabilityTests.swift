import Foundation
import Testing
@testable import ForecastScoring

/// The RPS, its identity with the cumulative Brier scores, the skill scores and Weigel et al.'s correction. Hand values use dyadic
/// probabilities where possible, so the expected numbers are exact in binary; the Weigel expectations are also printed in exact
/// rationals by tools/forecast_scoring_reference.py (section 5).
@Suite("ForecastScoring: ranked probability score, skill scores and Weigel's small-ensemble correction")
struct RankedProbabilityTests {

    static func forecast(_ probabilities: [Double]) throws -> OrdinalForecast {
        try #require(OrdinalForecast(probabilities: probabilities))
    }

    @Test("Forecasts are validated; certain, frequencies and cumulative are as defined")
    func forecastValidation() throws {
        #expect(OrdinalForecast(probabilities: [1]) == nil, "one category")
        #expect(OrdinalForecast(probabilities: [0.5, -0.1, 0.6]) == nil)
        #expect(OrdinalForecast(probabilities: [0.5, .nan, 0.5]) == nil)
        #expect(OrdinalForecast(probabilities: [1.2, -0.2]) == nil)
        #expect(OrdinalForecast(probabilities: [0.5, 0.5 + 1e-6]) == nil, "sum off by 1e-6")
        #expect(OrdinalForecast(probabilities: [0.1, 0.2, 0.7 + 1e-12]) != nil, "rounding is tolerated")
        #expect(OrdinalForecast.certain(3, categories: 3) == nil && OrdinalForecast.certain(0, categories: 1) == nil)
        #expect(try #require(OrdinalForecast.certain(1, categories: 3)).probabilities == [0, 1, 0])
        #expect(OrdinalForecast.frequencies(of: [], categories: 3) == nil)
        #expect(OrdinalForecast.frequencies(of: [0, 3], categories: 3) == nil)
        // A personal climatology from four earlier outcomes, independent of their order.
        let climatology = try #require(OrdinalForecast.frequencies(of: [0, 1, 1, 2], categories: 3))
        #expect(climatology.probabilities == [0.25, 0.5, 0.25])
        #expect(OrdinalForecast.frequencies(of: [2, 1, 0, 1], categories: 3) == climatology)
        #expect(climatology.cumulative == [0.25, 0.75])
        #expect(try Self.forecast([0.1, 0.2, 0.4, 0.2, 0.1]).cumulative.count == 4)
    }

    @Test("RPS by hand: K = 3 with dyadic probabilities (exact) and a five-point energy forecast")
    func handValues() throws {
        // F = (0.25, 0.75). Observed low: O = (1, 1), 0.75² + 0.25² = 0.625; mid: O = (0, 1), 0.25² + 0.25² = 0.125;
        // high: O = (0, 0), 0.25² + 0.75² = 0.625.
        let even = try Self.forecast([0.25, 0.5, 0.25])
        #expect(RankedProbability.score(even, observed: 0) == 0.625)
        #expect(RankedProbability.score(even, observed: 1) == 0.125)
        #expect(RankedProbability.score(even, observed: 2) == 0.625)
        // F = (0.1, 0.3, 0.7, 0.9), observed category 3 (energy 4): O = (0, 0, 0, 1), 0.01 + 0.09 + 0.49 + 0.01 = 0.6.
        let five = try Self.forecast([0.1, 0.2, 0.4, 0.2, 0.1])
        #expect(abs(RankedProbability.score(five, observed: 3) - 0.6) < 1e-15)
        // Two categories: the RPS is the Brier score of category 0.
        let binary = try Self.forecast([0.25, 0.75])
        #expect(RankedProbability.score(binary, observed: 0) == BrierScore.score(probability: 0.25, occurred: true))
        #expect(RankedProbability.score(binary, observed: 1) == 0.0625)
    }

    @Test("A perfect forecast scores 0, and a point forecast's RPS is its absolute ordinal error (LP3's metric)")
    func pointForecasts() throws {
        for categories in [2, 3, 5] {
            for issued in 0..<categories {
                let point = try #require(OrdinalForecast.certain(issued, categories: categories))
                for observed in 0..<categories {
                    #expect(RankedProbability.score(point, observed: observed) == Double(abs(issued - observed)))
                }
            }
        }
    }

    @Test("RPS = Σ Brier scores of the cumulative events: bit for bit per case; CORP's per-event means add up to the mean RPS")
    func cumulativeBrierIdentity() throws {
        var random = ScoringRandom(seed: 0x4556_3301)
        for categories in [2, 3, 5] {
            var forecasts: [OrdinalForecast] = []
            var observed: [Int] = []
            for _ in 0..<200 {
                let forecast = random.forecast(categories: categories)
                let outcome = random.below(categories)
                let briers = RankedProbability.cumulativeBrierScores(forecast, observed: outcome)
                #expect(briers.count == categories - 1)
                #expect(RankedProbability.score(forecast, observed: outcome) == briers.reduce(0, +))
                // The same from the definition of each event's Brier score.
                var sum = 0.0
                for (k, probability) in forecast.cumulative.enumerated() {
                    sum += BrierScore.score(probability: probability, occurred: outcome <= k)
                }
                #expect(RankedProbability.score(forecast, observed: outcome) == sum)
                forecasts.append(forecast)
                observed.append(outcome)
            }
            let mean = try #require(RankedProbability.meanScore(forecasts, observed: observed))
            let events = try #require(RankedProbability.cumulativeReliability(forecasts, observed: observed))
            #expect(events.count == categories - 1)
            let summed = events.reduce(0.0) { $0 + $1.meanScore }
            #expect(abs(summed - mean) < 1e-13, "\(summed) vs \(mean)")
            // Each event's decomposition holds, so the RPS splits into summed MCB, DSC and UNC.
            let decomposed = events.reduce(0.0) { $0 + $1.miscalibration - $1.discrimination + $1.uncertainty }
            #expect(abs(decomposed - mean) < 1e-13)
        }
        #expect(RankedProbability.meanScore([], observed: []) == nil)
        #expect(RankedProbability.cumulativeReliability([], observed: []) == nil)
    }

    @Test("Strictly proper: the expected RPS under q is least at p = q, and exceeds it by Σ (Fₖ − Qₖ)²")
    func strictlyProper() throws {
        // E_q[RPS(p)] = Σₖ [(Fₖ − Qₖ)² + Qₖ(1 − Qₖ)] because E[Oₖ] = Qₖ and Var(Oₖ) = Qₖ(1 − Qₖ).
        let truth = [0.2, 0.5, 0.3]
        let q = try Self.forecast(truth)
        func expected(_ forecast: OrdinalForecast) -> Double {
            var sum = 0.0
            for (outcome, weight) in truth.enumerated() {
                sum += weight * RankedProbability.score(forecast, observed: outcome)
            }
            return sum
        }
        let best = expected(q)
        for first in 0...20 {
            for second in 0...(20 - first) {
                let probabilities = [Double(first) / 20, Double(second) / 20, Double(20 - first - second) / 20]
                let candidate = try Self.forecast(probabilities)
                let excess = zip(candidate.cumulative, q.cumulative).reduce(0.0) { $0 + ($1.0 - $1.1) * ($1.0 - $1.1) }
                #expect(abs(expected(candidate) - best - excess) < 1e-12)
                if first != 4 || second != 10 {
                    #expect(expected(candidate) > best + 1e-6, "\(probabilities)")
                }
            }
        }
    }

    @Test("Skill by hand: against a fixed climatology 0.75, against persistence 0.8125; perfect is 1, the reference itself 0")
    func skillByHand() throws {
        // Two cases. Forecast (0.25, 0.5, 0.25), observed mid: 0.125; forecast (0, 0.25, 0.75), observed high: F = (0, 0.25),
        // 0 + 0.0625. Mean 0.09375.
        let first = try Self.forecast([0.25, 0.5, 0.25])
        let second = try Self.forecast([0, 0.25, 0.75])
        let observed = [1, 2]
        let scores = [RankedProbability.score(first, observed: 1), RankedProbability.score(second, observed: 2)]
        #expect(scores == [0.125, 0.0625])
        // Climatology (0.25, 0.5, 0.25) on both: 0.125 and 0.625, mean 0.375, so RPSS = 1 − 0.09375 / 0.375 = 0.75.
        let climatology = try #require(OrdinalForecast.frequencies(of: [0, 1, 1, 2], categories: 3))
        let climatologyScores = observed.map { RankedProbability.score(climatology, observed: $0) }
        let againstClimatology = try #require(SkillScore.classical(scores: scores, referenceScores: climatologyScores))
        #expect(againstClimatology.meanScore == 0.09375 && againstClimatology.referenceMeanScore == 0.375)
        #expect(againstClimatology.correction == 0 && againstClimatology.count == 2)
        #expect(againstClimatology.value == 0.75)
        // Persistence after the outcomes mid, mid, high: "mid" for both cases scores 0 (mid observed) and 1 (high observed), mean
        // 0.5, so RPSS = 1 − 0.09375 / 0.5 = 0.8125.
        let outcomes = [1, 1, 2]
        let persistence = try (1..<outcomes.count).map { day in
            try #require(OrdinalForecast.certain(outcomes[day - 1], categories: 3))
        }
        let persistenceScores = zip(persistence, outcomes.dropFirst()).map { RankedProbability.score($0, observed: $1) }
        #expect(persistenceScores == [0, 1])
        #expect(SkillScore.classical(scores: scores, referenceScores: persistenceScores)?.value == 0.8125)
        // Perfect forecasts, the reference against itself, a reference that never erred, no cases.
        #expect(SkillScore.classical(scores: [0, 0], referenceScores: climatologyScores)?.value == 1)
        #expect(SkillScore.classical(scores: climatologyScores, referenceScores: climatologyScores)?.value == 0)
        #expect(try #require(SkillScore.classical(scores: [0.1], referenceScores: [0])).value == nil)
        #expect(SkillScore.classical(scores: [], referenceScores: []) == nil)
    }

    @Test("Weigel's D: Σ Pₖ(1 − Pₖ)/M by hand, (K² − 1)/(6KM) for equiprobable categories")
    func intrinsicUnreliability() throws {
        // P = (0.25, 0.75): Σ P(1 − P) = 0.1875 + 0.1875 = 0.375.
        let climatology = try Self.forecast([0.25, 0.5, 0.25])
        #expect(RankedProbability.intrinsicUnreliability(climatology: climatology, members: 1) == 0.375)
        #expect(RankedProbability.intrinsicUnreliability(climatology: climatology, members: 3) == 0.125)
        for categories in [2, 3, 5, 7] {
            let equiprobable = try Self.forecast([Double](repeating: 1 / Double(categories), count: categories))
            for members in [1, 2, 4, 10] {
                let k = Double(categories)
                let closed = (k * k - 1) / (6 * k * Double(members))
                let value = RankedProbability.intrinsicUnreliability(climatology: equiprobable, members: members)
                #expect(abs(value - closed) < 1e-15, "K = \(categories), M = \(members)")
            }
        }
        // tools/forecast_scoring_reference.py section 5: D = 37/100 for (0.2, 0.5, 0.3) and 3/5 for (0.1, 0.2, 0.4, 0.2, 0.1), M = 1.
        let three = try Self.forecast([0.2, 0.5, 0.3])
        #expect(abs(RankedProbability.intrinsicUnreliability(climatology: three, members: 1) - 0.37) < 1e-15)
        let five = try Self.forecast([0.1, 0.2, 0.4, 0.2, 0.1])
        #expect(abs(RankedProbability.intrinsicUnreliability(climatology: five, members: 1) - 0.6) < 1e-15)
        #expect(abs(RankedProbability.intrinsicUnreliability(climatology: five, members: 3) - 0.2) < 1e-15)
    }

    /// The exact expectation of the RPS of a random M-member ensemble drawn from `climatology`, against an outcome drawn from it too:
    /// every multinomial composition of M members and every outcome, weighted by their probabilities.
    static func expectedEnsembleScore(_ climatology: OrdinalForecast, members: Int) throws -> Double {
        let categories = climatology.categories
        func compositions(_ total: Int, _ parts: Int) -> [[Int]] {
            guard parts > 1 else { return [[total]] }
            return (0...total).flatMap { first in compositions(total - first, parts - 1).map { [first] + $0 } }
        }
        func factorial(_ n: Int) -> Double { n < 2 ? 1 : (2...n).reduce(1.0) { $0 * Double($1) } }
        var expected = 0.0
        for counts in compositions(members, categories) {
            var weight = factorial(members)
            for (count, probability) in zip(counts, climatology.probabilities) {
                weight *= pow(probability, Double(count)) / factorial(count)
            }
            let ensemble = try Self.forecast(counts.map { Double($0) / Double(members) })
            for (outcome, probability) in climatology.probabilities.enumerated() {
                expected += weight * probability * RankedProbability.score(ensemble, observed: outcome)
            }
        }
        return expected
    }

    @Test("Weigel's derivation by enumeration: a random M-member ensemble scores ⟨RPS_Cl⟩ + D; classical RPSS −1/M, RPSS_D 0")
    func ensembleExpectation() throws {
        for probabilities in [[0.2, 0.5, 0.3], [0.1, 0.2, 0.4, 0.2, 0.1], [0.25, 0.75]] {
            let climatology = try Self.forecast(probabilities)
            var climatologyScore = 0.0
            for (outcome, probability) in probabilities.enumerated() {
                climatologyScore += probability * RankedProbability.score(climatology, observed: outcome)
            }
            for members in 1...5 {
                let ensemble = try Self.expectedEnsembleScore(climatology, members: members)
                let unreliability = RankedProbability.intrinsicUnreliability(climatology: climatology, members: members)
                #expect(abs(ensemble - (climatologyScore + unreliability)) < 1e-13, "\(probabilities), M = \(members)")
                // The no-skill ensemble's skill, from the exact expectations (the limit of many cases).
                let classical = SkillScore(count: 1, meanScore: ensemble, referenceMeanScore: climatologyScore, correction: 0)
                let debiased = SkillScore(
                    count: 1, meanScore: ensemble, referenceMeanScore: climatologyScore, correction: unreliability
                )
                #expect(abs(try #require(classical.value) + 1 / Double(members)) < 1e-12)
                #expect(abs(try #require(debiased.value)) < 1e-12)
            }
        }
        // tools/forecast_scoring_reference.py section 5 in exact rationals: E[RPS_ens] = 111/200 for (0.2, 0.5, 0.3) with M = 2 and
        // 4/5 for (0.1, 0.2, 0.4, 0.2, 0.1) with M = 3.
        #expect(abs(try Self.expectedEnsembleScore(try Self.forecast([0.2, 0.5, 0.3]), members: 2) - 0.555) < 1e-14)
        #expect(abs(try Self.expectedEnsembleScore(try Self.forecast([0.1, 0.2, 0.4, 0.2, 0.1]), members: 3) - 0.8) < 1e-14)
    }

    @Test("Persistence as a one-member ensemble: for independent days it scores 2 Σ Pₖ(1 − Pₖ) = ⟨RPS_Cl⟩ + D(1)")
    func persistenceIsOneMember() throws {
        // E|a − b| for a, b independent from (0.2, 0.5, 0.3) = 2 (0.2·0.5·1 + 0.2·0.3·2 + 0.5·0.3·1) = 0.74 = 2 (0.16 + 0.21).
        let probabilities = [0.2, 0.5, 0.3]
        let climatology = try Self.forecast(probabilities)
        var persistence = 0.0
        for (yesterday, p) in probabilities.enumerated() {
            let point = try #require(OrdinalForecast.certain(yesterday, categories: 3))
            for (today, q) in probabilities.enumerated() {
                persistence += p * q * RankedProbability.score(point, observed: today)
            }
        }
        #expect(abs(persistence - 0.74) < 1e-15)
        let unreliability = RankedProbability.intrinsicUnreliability(climatology: climatology, members: 1)
        #expect(abs(persistence - 2 * unreliability) < 1e-15)
    }

    @Test("Debiased skill by hand: M = 3 gives 0.8125, M = 1 gives 0.875; the climatology is scored on the observed cases")
    func debiasedByHand() throws {
        // Mean forecast RPS 0.09375 (as in skillByHand); ⟨RPS_Cl⟩ = 0.375 and D = 0.375 / M for (0.25, 0.5, 0.25).
        let climatology = try Self.forecast([0.25, 0.5, 0.25])
        let three = try #require(SkillScore.debiased(scores: [0.125, 0.0625], observed: [1, 2], climatology: climatology, members: 3))
        #expect(three.referenceMeanScore == 0.375 && three.correction == 0.125)
        #expect(three.value == 0.8125, "1 − 0.09375 / 0.5")
        let one = try #require(SkillScore.debiased(scores: [0.125, 0.0625], observed: [1, 2], climatology: climatology, members: 1))
        #expect(one.value == 0.875, "1 − 0.09375 / 0.75")
        #expect(SkillScore.debiased(scores: [], observed: [], climatology: climatology, members: 1) == nil)
    }
}
