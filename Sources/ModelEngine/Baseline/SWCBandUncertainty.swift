import Foundation
import VitalsCore

/// RD-1, shadow only (docs/research/2026-11-01-backend-and-prediction-research.md, "Readiness keeps the trial convention but lacks a
/// scoreable record"): how sure the slope's band decision is. For the day's SWC band position it gives P(below), P(within) and
/// P(above), with and without the tier's hysteresis, from two uncertainties: that of the 7-night mean (s/√n_eff, n_eff from an AR(1)
/// coefficient φ) and that of the band's centre and SD (Student-t for the centre, scaled χ² for the SD). It is never drawn and changes
/// no engine output: `SWCBand.step` is untouched, nothing here is in `DailyEngineOutput` or `EngineSnapshot`, and no fingerprint
/// reads it. `Ingestion.EngineService` records it for the settled day; the issued-readiness record copies it (EV-1) and lr-inspect
/// scores it (EV-3, EV-4).
///
/// **The question.** The band rule compares the 7-night mean x̄₇ with the band centre x̄_b ± w, w = max(0.5 × s_b, f) (spec 5.5; f the
/// half-width floor, 0.06 or 0.20 for SDNN-only nights). Both means and the SD are estimates from a few nights. RD-1 asks: if the
/// rule were applied to the quantities they estimate, the expected window means μ₇ and μ_b and the night-to-night SD σ, which position
/// would it give? With U = (μ₇ − μ_b) / max(0.5 σ, f) the daily position is below for U < −1, above for U > 1 and within otherwise,
/// and the sustained (hysteresis) position is `SustainedBandState.advance` applied to U from the day's previous state.
///
/// **The model.** Within the windows (at most 35 calendar days), nightly ln HRV is a stationary Gaussian AR(1) with marginal SD σ
/// and lag-one coefficient φ: Cov(xᵢ, xⱼ) = σ² φ^|i−j| for row indices i, j (rows are calendar days; missing and excluded nights
/// are simply absent, so gaps need no special case).
/// - **The difference of the two means.** With aᵢ = 1{i ∈ W₇}/n₇ − 1{i ∈ W_b}/n_b over the union of both windows' nights (they share
///   up to six), Var(x̄₇ − x̄_b) = σ² v, v = Σᵢ Σⱼ aᵢ aⱼ φ^|i−j|. For one window alone this is σ²/n_eff with
///   n_eff = n² / Σᵢ Σⱼ φ^|i−j| (Bayley & Hammersley 1946, "The 'effective' number of independent observations in an autocorrelated
///   time series", J. R. Stat. Soc. Suppl. 8, 184–197, https://doi.org/10.2307/2983560); for independent, disjoint windows
///   v = 1/n₇ + 1/n_b. Given σ, flat priors on the means give μ₇ − μ_b ~ N(x̄₇ − x̄_b, σ² v).
/// - **The SD.** (n_b − 1) s_b² = xᵀMx, M = I − 11ᵀ/n_b. For x ~ N(μ1, σ²R): E[xᵀMx] = σ² tr(MR) and Var[xᵀMx] = 2σ⁴ tr((MR)²)
///   (moments of a quadratic form in normal variables; Mathai & Provost 1992, *Quadratic Forms in Random Variables*, Theorem
///   3.2b.2). Matching a scaled χ² to those two moments (Satterthwaite 1946, "An approximate distribution of estimates of variance
///   components", Biometrics Bulletin 2, 110–114, https://doi.org/10.2307/3002019) gives ν = tr(MR)² / tr((MR)²) degrees of freedom
///   and the scale σ̂² = (n_b − 1) s_b² / tr(MR), and the posterior σ² | data = ν σ̂² / χ²_ν. With φ = 0 this is exactly the textbook
///   normal model under the Jeffreys prior p(μ, σ²) ∝ σ⁻²: ν = n_b − 1, σ̂ = s_b, σ² scaled-inverse-χ²(n_b − 1, s_b²), and the
///   centre's marginal posterior is Student-t with n_b − 1 degrees of freedom and scale s_b/√n_b (Gelman et al., *Bayesian Data
///   Analysis*, 3rd ed., 2013, section 3.2). Here the centre's Student-t comes out of the same integral: μ₇ − μ_b is normal given σ,
///   so it is Student-t with ν degrees of freedom, location x̄₇ − x̄_b and scale σ̂√v once σ is integrated out.
/// - **φ.** The adjacent-pair estimator the engine already has for the confirmation layer's AR(1) φ (`AdjacentPairPhi`, with its
///   shrinkage constants, `EngineParameters.SWCUncertainty`), applied to the baseline window's ln HRV nights. The confirmation
///   layer's own φ̂ (`ARCalibrationResult.phi`) is fitted to sleeping-RHR residuals, exists only from 56 scored nights while the band
///   starts at 28, and is not recorded per day; the same estimator on the band's own nights has none of those gaps.
///
/// **The probability.** For a threshold τ, P(U ≤ τ) = E_σ[Φ((τ·max(0.5 σ, f) − d) / (σ√v))], d = x̄₇ − x̄_b, Φ the standard normal
/// CDF (`DeterministicStats.normalCDF`). The expectation is a one-dimensional integral over δ = ln(Q/ν), Q = νσ̂²/σ² ~ χ²_ν, whose
/// density is ∝ exp(−(ν/2)(e^δ − 1 − δ)) and with σ = σ̂ e^(−δ/2). It is evaluated with the composite Simpson rule (Abramowitz &
/// Stegun 25.4.6), split at the floor's kink 0.5 σ = f, over the range where the log density is within 40 nats of its peak, and
/// normalised by the same rule's integral of the density. Each position's probability is the mass of the U-intervals the rule maps
/// to it (the thresholds ±1 and ±(1 ± m) bound every interval on which `advance` gives one answer).
///
/// **Determinism.** Fixed node sets, fixed-count bisection and sums in a fixed order: the same inputs give the same bits on one
/// platform. The integral calls `exp`, `expm1`, `log` and `erfc`, so Linux and macOS may differ in the last bits (B3, TS-4): that is
/// why nothing here feeds a fingerprinted output.
public enum SWCBandUncertainty {

    /// The method and its version, recorded with every result. Bump it with any change to what it computes.
    public static let method = "rd1-band-uncertainty 1.0.0"

    /// One eligible night: its row index (the engine's day index) and its ln HRV.
    public struct Night: Sendable, Equatable, Codable {
        public let day: Int
        public let value: Double

        public init(day: Int, value: Double) {
            self.day = day
            self.value = value
        }
    }

    // MARK: - Statistics

    /// The sufficient statistics of one day's band decision (type doc for every symbol).
    public struct Statistics: Sendable, Equatable, Codable {
        /// t, the day whose position this is.
        public let dayIndex: Int
        /// L, the day the band was computed (`SWCState.lastRecomputeDay`).
        public let bandDay: Int
        /// n₇: eligible nights in the 7-night window.
        public let weekNights: Int
        /// n_b: eligible nights the band was computed from.
        public let baselineNights: Int
        /// Nights in both windows.
        public let sharedNights: Int
        /// x̄₇, the engine's 7-night mean (`DailyEngineOutput.swcRolling7Mean`, bit for bit).
        public let weekMean: Double
        /// x̄_b, the band centre (`SWCState.baselineMean`, bit for bit).
        public let baselineMean: Double
        /// s_b, the sample SD (n − 1) of the baseline nights.
        public let baselineSD: Double
        /// f.
        public let halfWidthFloor: Double
        /// The SD multiplier of the half-width (0.5, spec 5.5).
        public let sdMultiplier: Double
        /// φ.
        public let phi: Double
        /// Calendar-adjacent pairs among the baseline nights (what φ was estimated from; below 10, φ is the shrink target).
        public let adjacentPairs: Int
        /// v: Var(x̄₇ − x̄_b) = σ² v.
        public let differenceVariance: Double
        /// n²/ΣΣφ^|i−j| of the 7-night window (audit; v already holds it).
        public let weekEffectiveNights: Double
        /// The same for the baseline nights (audit).
        public let baselineEffectiveNights: Double
        /// ν, the Satterthwaite degrees of freedom of s_b.
        public let sdDegreesOfFreedom: Double
        /// σ̂, the scale of the σ posterior (s_b √((n_b − 1)/tr(MR)); s_b when φ = 0).
        public let sdScale: Double

        public init(
            dayIndex: Int, bandDay: Int, weekNights: Int, baselineNights: Int, sharedNights: Int, weekMean: Double,
            baselineMean: Double, baselineSD: Double, halfWidthFloor: Double, sdMultiplier: Double, phi: Double, adjacentPairs: Int,
            differenceVariance: Double, weekEffectiveNights: Double, baselineEffectiveNights: Double, sdDegreesOfFreedom: Double,
            sdScale: Double
        ) {
            self.dayIndex = dayIndex
            self.bandDay = bandDay
            self.weekNights = weekNights
            self.baselineNights = baselineNights
            self.sharedNights = sharedNights
            self.weekMean = weekMean
            self.baselineMean = baselineMean
            self.baselineSD = baselineSD
            self.halfWidthFloor = halfWidthFloor
            self.sdMultiplier = sdMultiplier
            self.phi = phi
            self.adjacentPairs = adjacentPairs
            self.differenceVariance = differenceVariance
            self.weekEffectiveNights = weekEffectiveNights
            self.baselineEffectiveNights = baselineEffectiveNights
            self.sdDegreesOfFreedom = sdDegreesOfFreedom
            self.sdScale = sdScale
        }

        /// d = x̄₇ − x̄_b.
        public var difference: Double { weekMean - baselineMean }

        /// The engine's half-width, max(0.5 × s_b, f): `SWCState.bandHalfWidth` bit for bit.
        public var halfWidth: Double { max(sdMultiplier * baselineSD, halfWidthFloor) }
    }

    /// The statistics of a decision from its two windows (each ascending by day, as `SWCBand.uncertaintyWindows` gives them). nil
    /// without a week night, with fewer than two baseline nights, with days out of order, or when a derived quantity is not finite
    /// and positive.
    public static func statistics(
        week: [Night], baseline: [Night], dayIndex: Int, bandDay: Int, halfWidthFloor: Double,
        sdMultiplier: Double = EngineParameters.SWC.sdMultiplier
    ) -> Statistics? {
        guard !week.isEmpty, baseline.count >= 2, isAscending(week), isAscending(baseline),
              halfWidthFloor > 0, sdMultiplier > 0,
              let weekMean = DeterministicStats.mean(week.map(\.value)),
              let baselineMean = DeterministicStats.mean(baseline.map(\.value)),
              let baselineSD = DeterministicStats.sampleSD(baseline.map(\.value)) else { return nil }
        typealias P = EngineParameters.SWCUncertainty
        let tuples = baseline.map { (day: $0.day, value: $0.value) }
        let phi = AdjacentPairPhi.estimate(
            z: tuples, shrinkTarget: P.phiShrinkTarget, priorPairs: P.phiPriorPairs, minimumPairs: P.phiMinimumPairs,
            bounds: P.phiBounds
        )
        let firstDay = min(week[0].day, baseline[0].day)
        let lastDay = max(week[week.count - 1].day, baseline[baseline.count - 1].day)
        let powers = powerTable(phi, upTo: lastDay - firstDay)

        // v over the union of the two windows' nights, in day order.
        let weekWeight = 1 / Double(week.count)
        let baselineWeight = 1 / Double(baseline.count)
        var union: [(day: Int, weight: Double)] = []
        var shared = 0
        var w = 0
        var b = 0
        while w < week.count || b < baseline.count {
            if b == baseline.count || (w < week.count && week[w].day < baseline[b].day) {
                union.append((week[w].day, weekWeight))
                w += 1
            } else if w == week.count || baseline[b].day < week[w].day {
                union.append((baseline[b].day, -baselineWeight))
                b += 1
            } else {
                union.append((week[w].day, weekWeight - baselineWeight))
                shared += 1
                w += 1
                b += 1
            }
        }
        var variance = 0.0
        for i in union.indices {
            for j in union.indices {
                variance += union[i].weight * union[j].weight * powers[abs(union[i].day - union[j].day)]
            }
        }

        // Satterthwaite for s_b: A = MR on the baseline nights; tr(A) and tr(A²).
        let n = baseline.count
        let days = baseline.map(\.day)
        var columnSums = [Double](repeating: 0, count: n)
        for j in 0..<n {
            var sum = 0.0
            for i in 0..<n { sum += powers[abs(days[i] - days[j])] }
            columnSums[j] = sum
        }
        let count = Double(n)
        func a(_ i: Int, _ j: Int) -> Double { powers[abs(days[i] - days[j])] - columnSums[j] / count }
        var traceA = 0.0
        var traceA2 = 0.0
        for i in 0..<n {
            traceA += a(i, i)
            for j in 0..<n { traceA2 += a(i, j) * a(j, i) }
        }
        let degrees = traceA * traceA / traceA2
        let scale = baselineSD * ((count - 1) / traceA).squareRoot()
        let weekEffective = effectiveNights(week.map(\.day), powers: powers)
        let baselineEffective = effectiveNights(days, powers: powers)
        guard variance.isFinite, variance > 0, degrees.isFinite, degrees > 0, scale.isFinite, scale >= 0,
              weekEffective.isFinite, baselineEffective.isFinite else { return nil }
        return Statistics(
            dayIndex: dayIndex, bandDay: bandDay, weekNights: week.count, baselineNights: n, sharedNights: shared,
            weekMean: weekMean, baselineMean: baselineMean, baselineSD: baselineSD, halfWidthFloor: halfWidthFloor,
            sdMultiplier: sdMultiplier, phi: phi, adjacentPairs: AdjacentPairPhi.adjacentPairs(tuples).count,
            differenceVariance: variance, weekEffectiveNights: weekEffective, baselineEffectiveNights: baselineEffective,
            sdDegreesOfFreedom: degrees, sdScale: scale
        )
    }

    // MARK: - P(U ≤ τ)

    /// P(U ≤ τ) for each finite τ in `thresholds`, in their order (type doc, "The probability"). Non-decreasing in τ. A point mass
    /// when σ̂ = 0 (every baseline night equal): U = d/f, and P(U ≤ τ) is 1 when d ≤ τ f. nil for a threshold that is not finite or
    /// statistics outside their domain (ν ≤ 0, v < 0, f ≤ 0, anything not finite).
    public static func cumulative(_ statistics: Statistics, at thresholds: [Double]) -> [Double]? {
        let d = statistics.difference
        let floor = statistics.halfWidthFloor
        let multiplier = statistics.sdMultiplier
        let sigmaHat = statistics.sdScale
        let nu = statistics.sdDegreesOfFreedom
        let rootV = statistics.differenceVariance.squareRoot()
        guard thresholds.allSatisfy(\.isFinite), d.isFinite, floor.isFinite, floor > 0, multiplier.isFinite, multiplier > 0,
              sigmaHat.isFinite, sigmaHat >= 0, nu.isFinite, nu > 0, rootV.isFinite else { return nil }
        if sigmaHat == 0 {
            return thresholds.map { $0 * floor - d >= 0 ? 1 : 0 }
        }
        var totals = [Double](repeating: 0, count: thresholds.count)
        var mass = 0.0
        for node in nodes(nu: nu, kink: 2 * log(sigmaHat * multiplier / floor)) {
            let sigma = sigmaHat * exp(-node.delta / 2)
            let halfWidth = max(multiplier * sigma, floor)
            let spread = sigma * rootV
            mass += node.weight
            for (k, tau) in thresholds.enumerated() {
                totals[k] += node.weight * normalProbability(tau * halfWidth - d, spread: spread)
            }
        }
        guard mass > 0, mass.isFinite else { return nil }
        return totals.map { min(max($0 / mass, 0), 1) }
    }

    // MARK: - Positions

    /// P(below), P(within), P(above); they sum to 1.
    public struct PositionProbabilities: Sendable, Equatable, Codable {
        public let below: Double
        public let within: Double
        public let above: Double

        public init(below: Double, within: Double, above: Double) {
            self.below = below
            self.within = within
            self.above = above
        }

        /// All the probability on `position` (`.unavailable` has none, so it gives nil).
        public static func certain(_ position: BandPosition) -> PositionProbabilities? {
            switch position {
            case .below: PositionProbabilities(below: 1, within: 0, above: 0)
            case .within: PositionProbabilities(below: 0, within: 1, above: 0)
            case .above: PositionProbabilities(below: 0, within: 0, above: 1)
            case .unavailable: nil
            }
        }

        public func probability(of position: BandPosition) -> Double {
            switch position {
            case .below: below
            case .within: within
            case .above: above
            case .unavailable: 0
            }
        }
    }

    /// The daily position (no hysteresis): below for U < −1, above for U > 1, within otherwise.
    public static func dailyPositions(_ statistics: Statistics) -> PositionProbabilities? {
        guard statistics.sdScale > 0 else {
            return PositionProbabilities.certain(pointDaily(statistics))
        }
        return positions(statistics, thresholds: [-1, 1]) { u in u > 1 ? .above : (u < -1 ? .below : .within) }
    }

    /// The sustained position: `previous.advance` applied to U (the hysteresis rule, `SustainedBandState`, with `settings`).
    public static func sustainedPositions(
        _ statistics: Statistics, previous: SustainedBandState, settings: SustainedBandSettings = .production
    ) -> PositionProbabilities? {
        guard statistics.sdScale > 0 else {
            return PositionProbabilities.certain(pointSustained(statistics, previous: previous, settings: settings))
        }
        let m = settings.marginHalfWidths
        let thresholds = Array(Set([-(1 + m), -1, -(1 - m), 1 - m, 1, 1 + m])).sorted()
        return positions(statistics, thresholds: thresholds) { u in
            var state = previous
            return state.advance(rolling7Mean: u, center: 0, halfWidth: 1, settings: settings)
        }
    }

    /// The band rule on the point estimates, with the engine's own expressions (`SWCBand.bandPosition`): what the engine decided.
    public static func pointDaily(_ statistics: Statistics) -> BandPosition {
        let center = statistics.baselineMean
        let halfWidth = statistics.halfWidth
        if statistics.weekMean > center + halfWidth { return .above }
        if statistics.weekMean < center - halfWidth { return .below }
        return .within
    }

    /// The hysteresis rule on the point estimates (`SustainedBandState.advance`, as `SWCBand.step` calls it).
    public static func pointSustained(
        _ statistics: Statistics, previous: SustainedBandState, settings: SustainedBandSettings = .production
    ) -> BandPosition {
        var state = previous
        return state.advance(
            rolling7Mean: statistics.weekMean, center: statistics.baselineMean, halfWidth: statistics.halfWidth, settings: settings
        )
    }

    // MARK: - The day's shadow

    /// What `EngineService` records for a settled day: the statistics, the hysteresis state before the day, both vectors, and the
    /// engine's own positions that day (the points the vectors collapse to as the uncertainty goes to zero).
    public struct Shadow: Sendable, Equatable, Codable {
        public let method: String
        public let cycleID: CycleID
        public let statistics: Statistics
        /// `SWCState.sustained` before the day's step.
        public let previous: SustainedBandState
        public let settings: SustainedBandSettings
        public let daily: PositionProbabilities
        public let sustained: PositionProbabilities
        /// `DailyEngineOutput.band` and `.sustainedBand` of the day.
        public let band: BandPosition
        public let sustainedBand: BandPosition

        public init(
            method: String = SWCBandUncertainty.method, cycleID: CycleID, statistics: Statistics, previous: SustainedBandState,
            settings: SustainedBandSettings, daily: PositionProbabilities, sustained: PositionProbabilities, band: BandPosition,
            sustainedBand: BandPosition
        ) {
            self.method = method
            self.cycleID = cycleID
            self.statistics = statistics
            self.previous = previous
            self.settings = settings
            self.daily = daily
            self.sustained = sustained
            self.band = band
            self.sustainedBand = sustainedBand
        }
    }

    /// Day t's shadow, from what the engine had at t: `rows` (through t), the `labelOverrides` `SWCBand.step` was given at t,
    /// `before` = the `SWCState` before the day's step and `after` = after it, and the day's `output`. nil when the SWC layer was
    /// inactive or the position unavailable, or when the rebuilt decision does not reproduce the engine's: the windows must give the
    /// state's centre and half-width (`SWCBand.uncertaintyWindows`), their 7-night mean must be `output.swcRolling7Mean`, and the
    /// rule on the point estimates must give `output.band` and `output.sustainedBand` (equal by construction; a mismatch would mean
    /// a bug, and the vector would not collapse to the issued position, so none is made).
    public static func shadow(
        rows: [FeatureRow], at t: Int, labelOverrides: [Int: ContextLabel], before: SWCState, after: SWCState,
        output: DailyEngineOutput, settings: SustainedBandSettings = .production
    ) -> Shadow? {
        guard output.activeLayers.swcBand, output.band != .unavailable, output.dayIndex == t, rows.indices.contains(t),
              rows[t].cycleID == output.cycleID, let engineMean = output.swcRolling7Mean,
              let windows = SWCBand.uncertaintyWindows(rows: rows, at: t, labelOverrides: labelOverrides, state: after),
              let statistics = statistics(
                week: windows.week, baseline: windows.baseline, dayIndex: t, bandDay: windows.bandDay,
                halfWidthFloor: windows.halfWidthFloor
              ),
              statistics.weekMean == engineMean else { return nil }
        let sustainedBand = output.sustainedBand ?? output.band
        guard pointDaily(statistics) == output.band,
              pointSustained(statistics, previous: before.sustained, settings: settings) == sustainedBand,
              let daily = dailyPositions(statistics),
              let sustained = sustainedPositions(statistics, previous: before.sustained, settings: settings) else { return nil }
        return Shadow(
            cycleID: output.cycleID, statistics: statistics, previous: before.sustained, settings: settings, daily: daily,
            sustained: sustained, band: output.band, sustainedBand: sustainedBand
        )
    }

    // MARK: - Private

    /// The masses of the U-intervals cut by `thresholds` (ascending), each given to `outcome` of a point inside it, normalised to
    /// sum to 1.
    private static func positions(
        _ statistics: Statistics, thresholds: [Double], outcome: (Double) -> BandPosition
    ) -> PositionProbabilities? {
        guard let cdf = cumulative(statistics, at: thresholds) else { return nil }
        var below = 0.0
        var within = 0.0
        var above = 0.0
        for k in 0...thresholds.count {
            let lower = k == 0 ? 0 : cdf[k - 1]
            let upper = k == thresholds.count ? 1 : cdf[k]
            let point: Double
            if k == 0 {
                point = thresholds[0] - 1
            } else if k == thresholds.count {
                point = thresholds[k - 1] + 1
            } else {
                point = (thresholds[k - 1] + thresholds[k]) / 2
            }
            let massOfInterval = max(upper - lower, 0)
            switch outcome(point) {
            case .below: below += massOfInterval
            case .within: within += massOfInterval
            case .above: above += massOfInterval
            case .unavailable: return nil
            }
        }
        let total = below + within + above
        guard total > 0, total.isFinite else { return nil }
        return PositionProbabilities(below: below / total, within: within / total, above: above / total)
    }

    /// P(N(0, spread²) ≤ x); a step when the spread is 0.
    private static func normalProbability(_ x: Double, spread: Double) -> Double {
        guard spread > 0 else { return x >= 0 ? 1 : 0 }
        return DeterministicStats.normalCDF(x / spread)
    }

    /// The quadrature nodes over δ with their weights (the composite Simpson coefficient × the step / 3 × the unnormalised
    /// density), on the range where (ν/2)(e^δ − 1 − δ) ≤ 40, split at `kink` when it lies inside.
    private static func nodes(nu: Double, kink: Double) -> [(delta: Double, weight: Double)] {
        typealias P = EngineParameters.SWCUncertainty
        let target = 2 * P.quadratureTailNats / nu
        let lower = bisect(low: -(target + 2), high: 0, target: target, increasingAbove: false)
        let upper = bisect(low: 0, high: log(target + 2) + 2, target: target, increasingAbove: true)
        var pieces: [(Double, Double)] = [(lower, upper)]
        if kink.isFinite, kink > lower, kink < upper {
            pieces = [(lower, kink), (kink, upper)]
        }
        var result: [(delta: Double, weight: Double)] = []
        let intervals = P.quadratureIntervals
        result.reserveCapacity(pieces.count * (intervals + 1))
        for (a, b) in pieces {
            let step = (b - a) / Double(intervals)
            for i in 0...intervals {
                let delta = i == intervals ? b : a + Double(i) * step
                let coefficient: Double = (i == 0 || i == intervals) ? 1 : (i % 2 == 1 ? 4 : 2)
                let density = exp(-(nu / 2) * (expm1(delta) - delta))
                result.append((delta, coefficient * step / 3 * density))
            }
        }
        return result
    }

    /// g(δ) = e^δ − 1 − δ; the δ on one side of 0 where g = `target`, by a fixed number of bisection steps. g decreases on δ < 0
    /// and increases on δ > 0.
    private static func bisect(low: Double, high: Double, target: Double, increasingAbove: Bool) -> Double {
        var low = low
        var high = high
        for _ in 0..<EngineParameters.SWCUncertainty.quadratureBisectionSteps {
            let middle = (low + high) / 2
            let above = expm1(middle) - middle > target
            if above == increasingAbove {
                high = middle
            } else {
                low = middle
            }
        }
        return increasingAbove ? high : low
    }

    /// φ^k for k = 0...maximum, by repeated multiplication (φ⁰ = 1).
    private static func powerTable(_ phi: Double, upTo maximum: Int) -> [Double] {
        var powers = [Double](repeating: 0, count: max(maximum, 0) + 1)
        powers[0] = 1
        if maximum >= 1 {
            for k in 1...maximum { powers[k] = powers[k - 1] * phi }
        }
        return powers
    }

    /// n² / ΣᵢΣⱼ φ^|i−j| over `days`.
    private static func effectiveNights(_ days: [Int], powers: [Double]) -> Double {
        var sum = 0.0
        for i in days {
            for j in days { sum += powers[abs(i - j)] }
        }
        let n = Double(days.count)
        return n * n / sum
    }

    private static func isAscending(_ nights: [Night]) -> Bool {
        zip(nights, nights.dropFirst()).allSatisfy { $0.day < $1.day }
    }
}
