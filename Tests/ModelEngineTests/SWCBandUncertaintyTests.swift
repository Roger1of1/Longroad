import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// RD-1's band uncertainty (`SWCBandUncertainty`): golden values from an independent reference
/// (`tools/rd1_band_uncertainty_reference.py`: numpy matrices, the χ² density integrated over q itself with Gauss–Legendre), closed
/// forms, metamorphic relations (the probabilities sum to 1, move monotonically with the 7-night mean, mirror under d → −d, and
/// collapse to the engine's own positions as the uncertainty goes to 0), determinism, and the windows rebuilt against real engine
/// runs. Shadow only: nothing here touches an engine output (the fingerprint tests are unchanged).
@Suite("RD-1 band uncertainty: golden values, closed forms, metamorphic relations, the engine's own windows")
struct SWCBandUncertaintyTests {

    typealias U = SWCBandUncertainty
    typealias Night = SWCBandUncertainty.Night

    // MARK: - Fixtures (the reference script's literals)

    struct Fixture {
        let t: Int
        let bandDay: Int
        let floor: Double
        let baseline: [Night]
        let week: [Night]

        var statistics: U.Statistics? {
            U.statistics(week: week, baseline: baseline, dayIndex: t, bandDay: bandDay, halfWidthFloor: floor)
        }
    }

    static func nights(_ pairs: [(Int, Double)]) -> [Night] { pairs.map { Night(day: $0.0, value: $0.1) } }

    /// A: RMSSD nights, band recomputed today (L = t = 100), 24 baseline nights with four gaps, 7 week nights sharing six.
    static let fixtureA = Fixture(
        t: 100, bandDay: 100, floor: 0.06,
        baseline: nights([
            (72, 4.02), (73, 4.11), (74, 3.95), (76, 4.08), (77, 4.20), (78, 4.05), (79, 3.90), (80, 3.98), (82, 4.15), (83, 4.10),
            (84, 4.01), (85, 3.87), (86, 3.93), (87, 4.06), (89, 4.18), (90, 4.12), (91, 4.00), (92, 3.96), (94, 3.84), (95, 3.89),
            (96, 3.80), (97, 3.86), (98, 3.91), (99, 3.83),
        ]),
        week: nights([(94, 3.84), (95, 3.89), (96, 3.80), (97, 3.86), (98, 3.91), (99, 3.83), (100, 3.79)])
    )

    /// B: SDNN-only nights, the floor 0.20 binds; the week mean about one half-width below the centre.
    static let fixtureB = Fixture(
        t: 60, bandDay: 60, floor: 0.20,
        baseline: nights(Array(zip(32..<60, [
            3.70, 3.62, 3.81, 3.75, 3.66, 3.59, 3.88, 3.72, 3.64, 3.79, 3.83, 3.69, 3.61, 3.74,
            3.80, 3.67, 3.71, 3.86, 3.63, 3.77, 3.68, 3.73, 3.52, 3.55, 3.49, 3.58, 3.50, 3.47,
        ]))),
        week: nights([(54, 3.52), (55, 3.55), (56, 3.49), (57, 3.58), (58, 3.50), (59, 3.47), (60, 3.41)])
    )

    /// C: a band kept from L = 95 (16 nights in [67, 95), fewer than 10 adjacent pairs, so φ = φ₀), the week sharing day 94.
    static let fixtureC = Fixture(
        t: 100, bandDay: 95, floor: 0.06,
        baseline: nights([
            (67, 4.30), (69, 4.21), (70, 4.42), (72, 4.35), (74, 4.18), (75, 4.27), (77, 4.39), (79, 4.24), (81, 4.31), (83, 4.45),
            (85, 4.22), (87, 4.33), (89, 4.28), (91, 4.36), (93, 4.19), (94, 4.40),
        ]),
        week: nights([(94, 4.40), (96, 4.52), (97, 4.47), (99, 4.58), (100, 4.49)])
    )

    /// The reference's numbers: (n₇, n_b, shared, pairs, x̄₇, x̄_b, s, φ, v, n_eff week, n_eff baseline, ν, σ̂).
    struct ExpectedStatistics {
        let counts: (Int, Int, Int, Int)
        let values: [Double]
    }

    static let expectedA = ExpectedStatistics(counts: (7, 24, 6, 19), values: [
        3.845714285714286, 3.991666666666666, 0.11671841502435296, 0.48501279997221763, 0.2548182293176652,
        2.960602842601208, 9.871459860311122, 15.772096655231664, 0.12052879775411621,
    ])
    static let expectedB = ExpectedStatistics(counts: (7, 28, 6, 27), values: [
        3.5028571428571427, 3.678214285714285, 0.11330240007358122, 0.36776864218301564, 0.217430826516098,
        3.682737569384066, 13.348083751124367, 20.999631580349035, 0.11567823516739138,
    ])
    static let expectedC = ExpectedStatistics(counts: (5, 16, 1, 3), values: [
        4.492, 4.30625, 0.08460693430998041, 0.4, 0.3544867378368209, 3.2451214142706415, 10.865744098906424, 13.680209606814195,
        0.08597187730869611,
    ])

    /// P(U ≤ τ) at τ = −1.1, −1, −0.9, 0, 0.9, 1, 1.1.
    static let thresholds: [Double] = [-1.1, -1, -0.9, 0, 0.9, 1, 1.1]
    static let cumulativeA: [Double] = [
        0.8731204379294414, 0.8920621400322227, 0.9088068768070506, 0.9854096264502022, 0.9987102207231872, 0.9990521046142705,
        0.9993088380341012,
    ]
    static let cumulativeB: [Double] = [
        0.20859145088673933, 0.3262327665179377, 0.46611141694878727, 0.9980885346069732, 0.9999992029277442, 0.9999996432108185,
        0.9999998373701499,
    ]
    static let cumulativeC: [Double] = [
        7.264831602583255e-05, 9.711663132141121e-05, 0.00012925034672965041, 0.0014163126024297073, 0.012015431240723469,
        0.015030220077480217, 0.018745160706749663,
    ]

    // MARK: - Golden values

    @Test("Statistics match the reference: means, SD, φ, v, n_eff, Satterthwaite ν and σ̂", arguments: [0, 1, 2])
    func statisticsMatchReference(_ which: Int) throws {
        let fixture = [Self.fixtureA, Self.fixtureB, Self.fixtureC][which]
        let expected = [Self.expectedA, Self.expectedB, Self.expectedC][which]
        let s = try #require(fixture.statistics)
        #expect(s.weekNights == expected.counts.0 && s.baselineNights == expected.counts.1)
        #expect(s.sharedNights == expected.counts.2 && s.adjacentPairs == expected.counts.3)
        let values = [
            s.weekMean, s.baselineMean, s.baselineSD, s.phi, s.differenceVariance, s.weekEffectiveNights, s.baselineEffectiveNights,
            s.sdDegreesOfFreedom, s.sdScale,
        ]
        let names = ["x̄₇", "x̄_b", "s", "φ", "v", "n_eff,7", "n_eff,b", "ν", "σ̂"]
        for index in names.indices {
            // numpy sums matrices in another order: agreement to about 1e-15 relative.
            let value = values[index]
            let reference = expected.values[index]
            let tolerance = 1e-12 * max(1, abs(reference))
            #expect(isApproximatelyEqual(value, reference, tolerance: tolerance), "\(names[index]): \(value) vs \(reference)")
        }
        #expect(s.dayIndex == fixture.t && s.bandDay == fixture.bandDay && s.halfWidthFloor == fixture.floor && s.sdMultiplier == 0.5)
    }

    @Test("P(U ≤ τ) matches the reference's independent integral to 1e-8", arguments: [0, 1, 2])
    func cumulativeMatchesReference(_ which: Int) throws {
        let fixture = [Self.fixtureA, Self.fixtureB, Self.fixtureC][which]
        let expected = [Self.cumulativeA, Self.cumulativeB, Self.cumulativeC][which]
        let s = try #require(fixture.statistics)
        let values = try #require(U.cumulative(s, at: Self.thresholds))
        for index in Self.thresholds.indices {
            let value = values[index]
            let reference = expected[index]
            #expect(isApproximatelyEqual(value, reference, tolerance: 1e-8), "τ = \(Self.thresholds[index]): \(value) vs \(reference)")
        }
    }

    @Test("Positions match the reference: daily, and the hysteresis from within, below and above (m 0.1, n 1)")
    func positionsMatchReference() throws {
        let s = try #require(Self.fixtureB.statistics)
        let daily = try #require(U.dailyPositions(s))
        Self.expect(daily, (0.3262327665179377, 0.6737668766928808, 3.5678918153259076e-07))
        let fromWithin = try #require(U.sustainedPositions(s, previous: SustainedBandState(current: .within)))
        Self.expect(fromWithin, (0.20859145088673933, 0.7914083864834105, 1.626298501422596e-07))
        let fromBelow = try #require(U.sustainedPositions(s, previous: SustainedBandState(current: .below)))
        Self.expect(fromBelow, (0.46611141694878727, 0.5338884204213625, 1.626298501422596e-07))
        let fromAbove = try #require(U.sustainedPositions(s, previous: SustainedBandState(current: .above)))
        Self.expect(fromAbove, (0.20859145088673933, 0.7914077520410049, 7.970722557537613e-07))
        let a = try #require(Self.fixtureA.statistics)
        Self.expect(try #require(U.dailyPositions(a)), (0.8920621400322227, 0.10698996458204779, 0.0009478953857294803))
        let c = try #require(Self.fixtureC.statistics)
        Self.expect(
            try #require(U.sustainedPositions(c, previous: SustainedBandState(current: .above))),
            (7.264831602583255e-05, 0.011942782924697637, 0.9879845687592765)
        )
    }

    static func expect(_ p: U.PositionProbabilities, _ reference: (Double, Double, Double), sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(isApproximatelyEqual(p.below, reference.0, tolerance: 1e-8), "below \(p.below)", sourceLocation: sourceLocation)
        #expect(isApproximatelyEqual(p.within, reference.1, tolerance: 1e-8), "within \(p.within)", sourceLocation: sourceLocation)
        #expect(isApproximatelyEqual(p.above, reference.2, tolerance: 1e-8), "above \(p.above)", sourceLocation: sourceLocation)
    }

    // MARK: - Closed forms

    static func statistics(
        d: Double, baselineSD: Double = 0.1, floor: Double = 0.06, v: Double = 0.2, nu: Double = 10, sdScale: Double? = nil,
        phi: Double = 0.4
    ) -> U.Statistics {
        U.Statistics(
            dayIndex: 50, bandDay: 50, weekNights: 7, baselineNights: 28, sharedNights: 6, weekMean: 4 + d, baselineMean: 4,
            baselineSD: baselineSD, halfWidthFloor: floor, sdMultiplier: 0.5, phi: phi, adjacentPairs: 27, differenceVariance: v,
            weekEffectiveNights: 3, baselineEffectiveNights: 12, sdDegreesOfFreedom: nu, sdScale: sdScale ?? baselineSD
        )
    }

    @Test("Floor always binding: P(U ≤ τ) is the Student-t CDF T_ν((τ f − d) / (σ̂ √v)) (a normal scale mixture over χ²_ν)",
          arguments: [(10.0, 1.0, 0.3), (3.0, -1.0, -1.2), (25.0, 0.5, 2.0)])
    func floorBindingIsStudentT(_ nu: Double, _ tau: Double, _ x: Double) throws {
        // σ̂ = 1e-5 against f = 0.06: 0.5 σ reaches f only when Q < ν σ̂² / (2f)², of probability below 1e-12 even at ν = 3.
        let sigmaHat = 1e-5
        let spread = sigmaHat * 0.2.squareRoot()
        let s = Self.statistics(d: tau * 0.06 - x * spread, floor: 0.06, v: 0.2, nu: nu, sdScale: sigmaHat)
        let value = try #require(U.cumulative(s, at: [tau]))[0]
        let closed = DeterministicStats.studentTCDF((tau * 0.06 - s.difference) / spread, df: nu)
        #expect(isApproximatelyEqual(value, closed, tolerance: 1e-9), "\(value) vs \(closed)")
    }

    @Test("τ = 0 for any floor: P(U ≤ 0) = P(μ₇ ≤ μ_b) = T_ν(−d / (σ̂ √v)) (the sign of U does not depend on the half-width)")
    func zeroThresholdIsStudentT() throws {
        for fixture in [Self.fixtureA, Self.fixtureB, Self.fixtureC] {
            let s = try #require(fixture.statistics)
            let value = try #require(U.cumulative(s, at: [0]))[0]
            let closed = DeterministicStats.studentTCDF(-s.difference / (s.sdScale * s.differenceVariance.squareRoot()), df: s.sdDegreesOfFreedom)
            #expect(isApproximatelyEqual(value, closed, tolerance: 1e-9), "\(value) vs \(closed)")
        }
    }

    @Test("Nights far apart are nearly independent: v → 1/n₇ + 1/n_b − 2k/(n₇ n_b), ν → n_b − 1, σ̂ → s (the textbook model)")
    func independentNightsGiveTextbookValues() throws {
        // No two nights are adjacent, so φ is the shrink target 0.4, and nights 10 days apart correlate by 0.4¹⁰ ≈ 1.05e-4: the
        // independent-night values (Gelman et al. 2013, section 3.2) to about 1e-3 relative.
        let baseline: [Night] = (0..<20).map { index in
            let wobble = Double((index * 7) % 11)
            return Night(day: 10 * index, value: 4 + 0.01 * wobble)
        }
        let week: [Night] = [baseline[19], Night(day: 200, value: 3.98)]
        let s = try #require(U.statistics(week: week, baseline: baseline, dayIndex: 200, bandDay: 200, halfWidthFloor: 0.06))
        #expect(s.phi == EngineParameters.SWCUncertainty.phiShrinkTarget && s.adjacentPairs == 0, "no adjacent pairs: the shrink target")
        let iidV: Double = 0.5 + 0.05 - 0.05  // 1/2 + 1/20 − 2 × 1/(2 × 20)
        #expect(isApproximatelyEqual(s.differenceVariance, iidV, tolerance: 2e-3 * iidV), "v \(s.differenceVariance) vs \(iidV)")
        #expect(isApproximatelyEqual(s.sdDegreesOfFreedom, 19, tolerance: 0.05), "ν \(s.sdDegreesOfFreedom)")
        #expect(isApproximatelyEqual(s.sdScale, s.baselineSD, tolerance: 1e-3 * s.baselineSD), "σ̂ \(s.sdScale)")
        #expect(s.sharedNights == 1)
    }

    @Test("Every baseline night equal (σ̂ = 0): a point mass at d/f, positions by the engine's rule with its tie (U = −1 is within)")
    func pointMassWhenSDIsZero() throws {
        let baseline = (0..<20).map { Night(day: $0, value: 4.0) }
        let onEdge = [Night(day: 19, value: 4.0), Night(day: 20, value: 3.88)]  // mean 3.94 = 4 − 0.06: exactly on the lower edge
        let s = try #require(U.statistics(week: onEdge, baseline: baseline, dayIndex: 20, bandDay: 20, halfWidthFloor: 0.06))
        #expect(s.baselineSD == 0 && s.sdScale == 0)
        let daily = try #require(U.dailyPositions(s))
        #expect(daily == U.PositionProbabilities.certain(U.pointDaily(s)))
        let far = [Night(day: 19, value: 3.8), Night(day: 20, value: 3.8)]
        let below = try #require(U.statistics(week: far, baseline: baseline, dayIndex: 20, bandDay: 20, halfWidthFloor: 0.06))
        #expect(try #require(U.dailyPositions(below)) == U.PositionProbabilities(below: 1, within: 0, above: 0))
        #expect(try #require(U.cumulative(below, at: [-3.4, -3.2])) == [0, 1], "U = −0.2/0.06 = −3.33")
    }

    // MARK: - Metamorphic relations

    /// A spread of statistics: three floors, two ν, three v, σ̂ from tiny to wide, d across the band.
    static var grid: [U.Statistics] {
        var result: [U.Statistics] = []
        for floor in [0.06, 0.20] {
            for nu in [3.0, 20.0] {
                for v in [0.05, 0.25] {
                    for sd in [0.02, 0.12, 0.4] {
                        for d in stride(from: -0.5, through: 0.5, by: 0.125) {
                            result.append(Self.statistics(d: d, baselineSD: sd, floor: floor, v: v, nu: nu))
                        }
                    }
                }
            }
        }
        return result
    }

    static let previousStates: [SustainedBandState] = [
        SustainedBandState(current: .within), SustainedBandState(current: .below), SustainedBandState(current: .above),
        SustainedBandState(current: .within, pendingPosition: .below, pendingDays: 1),
    ]

    @Test("Every vector is a distribution: each probability in [0, 1], the three sum to 1 within 1e-12")
    func vectorsAreDistributions() throws {
        for s in Self.grid {
            var vectors = [try #require(U.dailyPositions(s))]
            for previous in Self.previousStates {
                vectors.append(try #require(U.sustainedPositions(s, previous: previous)))
                vectors.append(try #require(U.sustainedPositions(s, previous: previous, settings: .noHysteresis)))
            }
            for p in vectors {
                #expect([p.below, p.within, p.above].allSatisfy { $0 >= 0 && $0 <= 1 }, "\(p)")
                #expect(abs(p.below + p.within + p.above - 1) <= 1e-12, "\(p)")
            }
        }
    }

    @Test("Monotone in the 7-night mean: as d grows, P(below) never rises and P(above) never falls (daily and sustained)")
    func monotoneInTheMean() throws {
        for floor in [0.06, 0.20] {
            for nu in [3.0, 20.0] {
                for previous in [nil] + Self.previousStates.map(Optional.some) {
                    var last: U.PositionProbabilities?
                    for step in 0...80 {
                        let s = Self.statistics(d: -0.4 + 0.01 * Double(step), baselineSD: 0.12, floor: floor, v: 0.2, nu: nu)
                        let vector: U.PositionProbabilities?
                        if let previous {
                            vector = U.sustainedPositions(s, previous: previous)
                        } else {
                            vector = U.dailyPositions(s)
                        }
                        let p = try #require(vector)
                        if let last {
                            // Rounding in the integral can wobble a probability by an ulp-sized amount.
                            #expect(p.below <= last.below + 1e-12, "below rose at d step \(step): \(last.below) → \(p.below)")
                            #expect(p.above >= last.above - 1e-12, "above fell at d step \(step): \(last.above) → \(p.above)")
                        }
                        last = p
                    }
                }
            }
        }
    }

    @Test("Mirror: d → −d swaps P(below) and P(above) of the daily position")
    func mirrorSwapsBelowAndAbove() throws {
        for d in [0.03, 0.08, 0.15, 0.3] {
            let up = try #require(U.dailyPositions(Self.statistics(d: d)))
            let down = try #require(U.dailyPositions(Self.statistics(d: -d)))
            #expect(isApproximatelyEqual(up.above, down.below, tolerance: 1e-12) && isApproximatelyEqual(up.below, down.above, tolerance: 1e-12))
            #expect(isApproximatelyEqual(up.within, down.within, tolerance: 1e-12))
        }
    }

    @Test("Collapse: as the uncertainty goes to 0 (v → 0, ν → ∞, σ̂ = s) every vector puts all its mass on the engine's own position")
    func collapsesToTheEnginePosition() throws {
        for d in [-0.25, -0.15, -0.105, -0.095, -0.05, 0, 0.05, 0.095, 0.105, 0.15, 0.25] {
            for floor in [0.06, 0.20] {
                // s = 0.2: w = max(0.1, f) is 0.1 or 0.2; the d values stay off the edges ±w and ±w(1 ± 0.1).
                let s = Self.statistics(d: d, baselineSD: 0.2, floor: floor, v: 1e-12, nu: 1e12)
                let daily = try #require(U.dailyPositions(s))
                #expect(daily.probability(of: U.pointDaily(s)) > 1 - 1e-9, "d \(d), f \(floor): \(daily) vs \(U.pointDaily(s))")
                for previous in Self.previousStates {
                    let sustained = try #require(U.sustainedPositions(s, previous: previous))
                    let point = U.pointSustained(s, previous: previous)
                    #expect(sustained.probability(of: point) > 1 - 1e-9, "d \(d), f \(floor), \(previous): \(sustained) vs \(point)")
                }
            }
        }
    }

    @Test("More uncertainty spreads the mass: the engine position's probability falls as v grows")
    func moreUncertaintyLessCertain() throws {
        var last = 1.0
        for v in [0.01, 0.05, 0.1, 0.2, 0.4, 0.8] {
            let s = Self.statistics(d: -0.2, baselineSD: 0.12, floor: 0.06, v: v, nu: 20)
            let p = try #require(U.dailyPositions(s)).probability(of: U.pointDaily(s))
            #expect(p < last, "v \(v): \(p) after \(last)")
            last = p
        }
    }

    @Test("The hysteresis outcome is constant inside every interval the thresholds cut (so one point per interval decides it)")
    func hysteresisConstantInsideIntervals() {
        for settings in [SustainedBandSettings.production, .noHysteresis, SustainedBandSettings(marginHalfWidths: 0.3, requiredEvaluableDays: 2)] {
            let m = settings.marginHalfWidths
            let cuts = Array(Set([-(1 + m), -1, -(1 - m), 1 - m, 1, 1 + m])).sorted()
            let edges = [-4.0] + cuts + [4.0]
            for previous in Self.previousStates + [SustainedBandState(current: .below, pendingPosition: .within, pendingDays: 1, pendingFartherDays: 1)] {
                for k in 0..<(edges.count - 1) {
                    let outcomes = Set((1..<50).map { i -> BandPosition in
                        var state = previous
                        let u = edges[k] + (edges[k + 1] - edges[k]) * Double(i) / 50
                        return state.advance(rolling7Mean: u, center: 0, halfWidth: 1, settings: settings)
                    })
                    #expect(outcomes.count == 1, "\(settings) from \(previous), interval \(edges[k])…\(edges[k + 1]): \(outcomes)")
                }
            }
        }
    }

    // MARK: - Determinism

    @Test("Deterministic: the same windows give the same statistics and the same bits, twice; a shadow survives a JSON round trip")
    func deterministic() throws {
        let first = try #require(Self.fixtureA.statistics)
        let second = try #require(Self.fixtureA.statistics)
        #expect(first == second)
        let p1 = try #require(U.cumulative(first, at: Self.thresholds))
        let p2 = try #require(U.cumulative(second, at: Self.thresholds))
        #expect(p1.map(\.bitPattern) == p2.map(\.bitPattern))
        let previous = SustainedBandState(current: .below)
        let shadow = U.Shadow(
            cycleID: CycleID("c100"), statistics: first, previous: previous, settings: .production,
            daily: try #require(U.dailyPositions(first)), sustained: try #require(U.sustainedPositions(first, previous: previous)),
            band: .below, sustainedBand: .below
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let decoded = try JSONDecoder().decode(U.Shadow.self, from: encoder.encode(shadow))
        #expect(decoded == shadow && decoded.method == U.method)
    }

    // MARK: - The engine's own windows

    /// Calm synthetic nights with a dip (days 95–106, −0.18), a rise (days 125–134, +0.15), missing nights and TRAVEL nights.
    static func engineRows() -> [FeatureRow] {
        let base = makeSyntheticRows(days: 150, seed: 20_261_102)
        return base.enumerated().map { day, row in
            if [40, 41, 77, 99, 118, 131].contains(day) { return row.withLnRMSSD(nil) }
            var value = row.lnRMSSD
            if (95...106).contains(day) { value = value.map { $0 - 0.18 } }
            if (125...134).contains(day) { value = value.map { $0 + 0.15 } }
            let shifted = row.withLnRMSSD(value)
            return [60, 61, 112].contains(day) ? shifted.adding(labels: [.travel]) : shifted
        }
    }

    @Test("Against real engine runs: every day with a band position gets a shadow whose rebuilt decision is the engine's")
    func shadowsReproduceTheEngine() throws {
        let rows = Self.engineRows()
        let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        var snapshot = EngineSnapshot.initial(profile: profile, seed: 7, calibrationSimulations: 500)
        var positioned = 0
        var seen: Set<BandPosition> = []
        for t in rows.indices {
            let before = snapshot.swc
            let output = EngineRunner.advance(&snapshot, rows: rows, at: t)
            var overrides = snapshot.relabels
            if output.acute == .exogenousSingleNight { overrides[t] = .exogenous }
            let shadow = U.shadow(rows: rows, at: t, labelOverrides: overrides, before: before, after: snapshot.swc, output: output)
            guard output.activeLayers.swcBand, output.band != .unavailable else {
                #expect(shadow == nil, "day \(t): no band position, no shadow")
                continue
            }
            let made = try #require(shadow, "day \(t): the band position \(output.band) has a shadow")
            positioned += 1
            seen.insert(output.band)
            #expect(made.band == output.band && made.sustainedBand == (output.sustainedBand ?? output.band))
            #expect(made.statistics.weekMean == output.swcRolling7Mean && made.statistics.baselineMean == snapshot.swc.baselineMean)
            #expect(made.statistics.halfWidth == snapshot.swc.bandHalfWidth && made.statistics.bandDay == snapshot.swc.lastRecomputeDay)
            #expect(made.previous == before.sustained && made.cycleID == output.cycleID)
            #expect(abs(made.daily.below + made.daily.within + made.daily.above - 1) <= 1e-12)
        }
        #expect(positioned > 80, "premise: most days after the band is established have a position (\(positioned))")
        #expect(seen == [.below, .within, .above], "premise: the dip and the rise reach both sides of the band (\(seen))")
    }

    @Test("A band kept from an earlier day whose window was relabelled since does not reproduce: no windows")
    func relabelledWindowGivesNoWindows() throws {
        let rows = Self.engineRows()
        var state = SWCState()
        for t in 0...90 { _ = SWCBand.step(&state, rows: rows, at: t) }
        #expect(SWCBand.uncertaintyWindows(rows: rows, at: 90, labelOverrides: [:], state: state) != nil)
        let relabelled = SWCBand.uncertaintyWindows(rows: rows, at: 90, labelOverrides: [80: .exogenous], state: state)
        #expect(relabelled == nil, "night 80 left the window after the band was computed: the centre no longer reproduces")
    }
}

extension FeatureRow {
    /// The same row with another ln rMSSD (test helper).
    func withLnRMSSD(_ value: Double?) -> FeatureRow {
        FeatureRow(
            cycleID: cycleID, cycleStart: cycleStart, timezoneOffset: timezoneOffset, labels: labels,
            lnRMSSD: value, sleepRHR: sleepRHR, spo2: spo2, skinTemp: skinTemp,
            isCalibrating: isCalibrating, isScored: isScored,
            totalSleepTime: totalSleepTime, remTime: remTime, slowWaveTime: slowWaveTime,
            respiratoryRate: respiratoryRate, sleepOnset: sleepOnset, sleepEnd: sleepEnd,
            strain: strain, steps: steps, walkingSpeed: walkingSpeed, vo2Max: vo2Max, standHours: standHours,
            isWorkday: isWorkday, hardwareChanged: hardwareChanged, lnSDNN: lnSDNN,
            precedingDaytimeZeroStepHR: precedingDaytimeZeroStepHR, walkingHeartRate: walkingHeartRate,
            heartRateRecovery: heartRateRecovery
        )
    }
}
