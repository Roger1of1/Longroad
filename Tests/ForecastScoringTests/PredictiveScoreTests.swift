import Foundation
import Testing
@testable import ForecastScoring
@testable import ModelEngine
import VitalsCore

/// The Student-t and normal CRPS, log score and PIT, the central interval and the counters. Golden values come from
/// tools/forecast_scoring_reference.py, which does not use the closed forms below: section 1 integrates the CRPS's definition
/// ∫ (F(x) − 1{x ≥ y})² dx numerically with the elementary t CDFs (ν = 2…5) and erfc; sections 2 and 3 give elementary forms
/// derived by hand (stated at each test).
@Suite("ForecastScoring: Student-t and normal CRPS, log score, PIT and interval coverage")
struct PredictiveScoreTests {

    static func studentT(_ location: Double = 0, _ scale: Double = 1, df: Double) throws -> StudentTPredictive {
        try #require(StudentTPredictive(location: location, scale: scale, degreesOfFreedom: df))
    }

    @Test("ν = 2: the CRPS is √(2 + z²) − π/(2√2), derived from the kernel form E|T − y| − ½E|T − T′|")
    func studentTTwo() throws {
        // f₂(x) = (2 + x²)^(−3/2) gives E|T − y| = √(2 + y²) and E|T − T′| = ∫ (2 + y²)^(−1) dy = π/√2.
        let standard = try Self.studentT(df: 2)
        for z in [-25.0, -3, -1, 0, 0.5, 1, 4] {
            let closed = (2 + z * z).squareRoot() - Double.pi / (2 * 2.0.squareRoot())
            #expect(abs(standard.crps(z) - closed) < 1e-13 * max(1, closed), "z = \(z)")
        }
        // Location 1, scale 2, outcome 3: z = 1, CRPS = 2 (√3 − π/(2√2)) (reference section 2: 0.6213300730292857 per unit scale).
        let shifted = try Self.studentT(1, 2, df: 2)
        #expect(abs(shifted.crps(3) - 2 * 0.6213300730292857) < 1e-13)
        #expect(abs(standard.crps(0) - 0.3034928278335036) < 1e-14)
    }

    @Test("Golden CRPS values from numerical integration of the definition (ν = 2…5, the normal), to 1e-12")
    func goldenCRPS() throws {
        // tools/forecast_scoring_reference.py section 1 (20-point Gauss–Legendre on 2,000 pieces per half-line).
        let studentCases: [(df: Double, z: Double, crps: Double)] = [
            (2, 0.0, 0.3034928278335017), (2, 0.5, 0.3892792654604067), (3, 0.0, 0.2756644477108884),
            (3, 1.0, 0.608997781044224), (4, -1.5, 0.9636892218148951), (5, 3.0, 2.33875894625358),
        ]
        for item in studentCases {
            let value = try Self.studentT(df: item.df).crps(item.z)
            #expect(abs(value - item.crps) < 1e-12, "ν = \(item.df), z = \(item.z): \(value)")
        }
        // Location-scale: σ · c_ν((y − μ)/σ).
        #expect(abs(try Self.studentT(-2, 0.5, df: 3).crps(-1.5) - 0.5 * 0.608997781044224) < 1e-12)
        let normalCases: [(z: Double, crps: Double)] = [(0, 0.23369497725510774), (1, 0.6024413576276078), (-1.5, 0.9944240039774501)]
        let normal = try #require(NormalPredictive(mean: 0, standardDeviation: 1))
        for item in normalCases {
            #expect(abs(normal.crps(item.z) - item.crps) < 1e-12, "z = \(item.z)")
        }
        // N(0, 1) at its mean: 2φ(0) − 1/√π = (√2 − 1)/√π.
        #expect(abs(normal.crps(0) - (2.0.squareRoot() - 1) / Double.pi.squareRoot()) < 1e-15)
        #expect(abs(try #require(NormalPredictive(mean: 10, standardDeviation: 3)).crps(13) - 3 * 0.6024413576276078) < 1e-12)
    }

    @Test("As ν grows the Student-t CRPS approaches the normal CRPS, the gap shrinking roughly as 1/ν")
    func normalLimit() throws {
        let normal = try #require(NormalPredictive(mean: 0, standardDeviation: 1))
        for z in [0.0, 0.7, -2, 3] {
            var previous = Double.infinity
            for df in [5.0, 50, 500, 5_000, 50_000, 500_000] {
                let gap = abs(try Self.studentT(df: df).crps(z) - normal.crps(z))
                #expect(gap < previous, "z = \(z), ν = \(df): \(gap) ≥ \(previous)")
                #expect(gap * df < 1, "z = \(z), ν = \(df): gap \(gap)")
                previous = gap
            }
            #expect(previous < 1e-5)
        }
    }

    @Test("CRPS edge cases: +∞ for ν ≤ 1 and infinite outcomes, NaN for NaN; symmetric in z; least at the location")
    func crpsEdges() throws {
        #expect(try Self.studentT(df: 1).crps(0) == .infinity && Self.studentT(df: 0.5).crps(2) == .infinity)
        let t = try Self.studentT(3, 2, df: 4)
        #expect(t.crps(.infinity) == .infinity && t.crps(-.infinity) == .infinity && t.crps(.nan).isNaN)
        #expect(StudentTPredictive(location: 0, scale: 0, degreesOfFreedom: 3) == nil)
        #expect(StudentTPredictive(location: .nan, scale: 1, degreesOfFreedom: 3) == nil)
        #expect(StudentTPredictive(location: 0, scale: 1, degreesOfFreedom: .infinity) == nil)
        #expect(NormalPredictive(mean: 0, standardDeviation: -1) == nil)
        for offset in [0.1, 0.5, 1.5, 6] {
            #expect(abs(t.crps(3 + offset) - t.crps(3 - offset)) < 1e-14)
            #expect(t.crps(3 + offset) > t.crps(3))
        }
    }

    @Test("Log score: elementary forms for t₂, t₃ and the normal; the negative of the engine's one-step log predictive density")
    func logScore() throws {
        // t₂: f₂(z) = (2 + z²)^(−3/2), so −ln f₂(1) = 1.5 ln 3. t₃: f₃(z) = 2 / (π√3 (1 + z²/3)²). Reference section 3.
        #expect(abs(try Self.studentT(df: 2).logScore(1) - 1.6479184330021646) < 1e-14)
        #expect(abs(try Self.studentT(df: 3).logScore(0) - 1.0008888496235095) < 1e-14)
        #expect(abs(try Self.studentT(5, 2, df: 3).logScore(7) - 2.2694001750870165) < 1e-14)
        let normal = try #require(NormalPredictive(mean: -1, standardDeviation: 1))
        #expect(abs(normal.logScore(0) - 1.4189385332046727) < 1e-14)
        #expect(normal.logScore(.infinity) == .infinity)
        // The DLM's diagnostic `logPredictiveDensity` with residual e = y − f, Q = σ², n = ν.
        for df in [2.5, 4, 12, 50] {
            for (scale, residual) in [(0.08, 0.05), (0.3, -0.9), (1.7, 2.2)] {
                let ours = try Self.studentT(4.1, scale, df: df).logScore(4.1 + residual)
                let engine = DiscountDLM.studentTLogDensity(residual: residual, scale: scale * scale, df: df)
                #expect(abs(ours + engine) < 1e-12 * max(1, abs(engine)), "ν = \(df), σ = \(scale), e = \(residual)")
            }
        }
    }

    @Test("PIT: the engine's CDF matches the elementary t₂ and t₃ CDFs and Φ; limits at ±∞")
    func pit() throws {
        // Reference section 3: F₂(1) = ½ + 1/(2√3); F₃(1) = ⅔ + √3/(4π); F₃(−2); Φ(1).
        #expect(abs(try Self.studentT(df: 2).pit(1) - 0.7886751345948129) < 1e-13)
        #expect(abs(try Self.studentT(10, 3, df: 3).pit(13) - 0.8044988905221148) < 1e-13)
        #expect(abs(try Self.studentT(df: 3).pit(-2) - 0.06966298427942152) < 1e-13)
        #expect(abs(try #require(NormalPredictive(mean: 0, standardDeviation: 1)).pit(1) - 0.8413447460685429) < 1e-14)
        let t = try Self.studentT(df: 4)
        #expect(t.pit(.infinity) == 1 && t.pit(-.infinity) == 0 && t.pit(0) == 0.5)
    }

    @Test("Central interval: t₂'s 80 % half-width is 0.8/√0.18; outcomes at the predictive's own quantiles cover at the nominal rate")
    func coverage() throws {
        // t_p for ν = 2 is (2p − 1)/√(2p(1 − p)): 1.8856180831641272 at p = 0.9 (reference section 3).
        let interval = try #require(try Self.studentT(1, 0.5, df: 2).centralInterval(probability: 0.8))
        #expect(abs(interval.upperBound - (1 + 0.5 * 1.8856180831641272)) < 1e-9)
        #expect(abs(interval.lowerBound - (1 - 0.5 * 1.8856180831641272)) < 1e-9)
        #expect(try Self.studentT(df: 2).centralInterval(probability: 1) == nil)

        // 1,000 outcomes at the quantiles (i + ½)/1000 of the forecast itself: the PITs are those levels, so 800 of them lie in
        // [0.1, 0.9] and each tenth of [0, 1] holds 100.
        let forecast = try Self.studentT(52.3, 0.9, df: 7)
        var byPIT = try #require(IntervalCoverage(nominal: 0.8))
        var byInterval = try #require(IntervalCoverage(nominal: 0.8))
        var histogram = try #require(PITHistogram(bins: 10))
        let eighty = try #require(forecast.centralInterval(probability: 0.8))
        #expect(byPIT.rate == nil)
        for index in 0..<1_000 {
            let level = (Double(index) + 0.5) / 1_000
            let outcome = 52.3 + 0.9 * DeterministicStats.studentTQuantile(level, df: 7)
            let pit = forecast.pit(outcome)
            #expect(abs(pit - level) < 1e-10)
            byPIT.record(pit: pit)
            byInterval.record(outcome, in: eighty)
            histogram.record(pit)
        }
        #expect(byPIT.inside == 800 && byPIT.below == 100 && byPIT.above == 100 && byPIT.rate == 0.8)
        #expect(byInterval == byPIT)
        #expect(histogram.counts == [Int](repeating: 100, count: 10) && histogram.total == 1_000 && histogram.rejected == 0)
    }

    @Test("Counters: bin edges, rejected PIT values, invalid levels")
    func counters() throws {
        var histogram = try #require(PITHistogram(bins: 4))
        for pit in [0, 0.25, 0.5, 0.999, 1, -0.1, .nan, 1.5] {
            histogram.record(pit)
        }
        #expect(histogram.counts == [1, 1, 1, 2] && histogram.rejected == 3)
        #expect(PITHistogram(bins: 0) == nil)
        #expect(IntervalCoverage(nominal: 0) == nil && IntervalCoverage(nominal: 1) == nil)
        var coverage = try #require(IntervalCoverage(nominal: 0.5))
        for pit in [0.2, 0.25, 0.5, 0.75, 0.9, .nan] {
            coverage.record(pit: pit)
        }
        #expect(coverage.below == 1 && coverage.inside == 3 && coverage.above == 1 && coverage.count == 5)
        coverage.record(2, in: 2...3)
        coverage.record(3.5, in: 2...3)
        #expect(coverage.inside == 4 && coverage.above == 2)
    }
}
