import Foundation
import Testing
import TestSupport
import VitalsCore
@testable import ModelEngine

/// TS-1 (research report `docs/research/2026-11-01-backend-and-prediction-research.md`, "Testing and determinism: calibrate the
/// filter, not only its fingerprint"): simulation-based calibration (SBC; Talts, Betancourt, Simpson, Vehtari & Gelman 2018) of the
/// production discount DLM, `DiscountDLM.step`. Fingerprints prove that the filter reproduces; this checks that its posteriors mean
/// what they say. The filter is closed form, so no MCMC is needed: every rank below is an exact posterior CDF value (a PIT).
///
/// **Generative model** (the one the filter's conjugate updates are exact for: West & Harrison, 2nd ed., section 4.6 with the
/// discount evolution of section 6.3), drawn per series from the filter's own prior (`FeatureModelSpecs.prior`, `warmup: []`, the
/// production path, n₀ = 1):
/// - noise precision φ = 1/V ~ Gamma(n₀/2, rate n₀S₀/2), i.e. n₀S₀φ ~ χ²(n₀);
/// - θ₀ | φ ~ N(m₀, V·C₀/S₀) (the prior covariance is on the observation scale, R-3-8);
/// - θ_t = Gθ_{t−1} + ω_t, ω_t ~ N(0, V·W*_t), where W*_t = R*_t − G C*_{t−1} Gᵀ comes from the scale-free discount recursion
///   (R* = G C* Gᵀ / δ, C* = R* − R*F Fᵀ R* / (Fᵀ R* F + k_t) on observed nights, C* = R* on missing ones), written out below
///   independently of the engine's matrix code. With one block, W*_t = (1/δ − 1)·G C*_{t−1} Gᵀ ⪰ 0 is a proper evolution
///   variance and does not depend on the data. On hardware-change nights the level cell gets (k − 1)·W*_level more (R4-4-1, k = 10);
/// - y_t = Fᵀθ_t + ν_t, ν_t ~ N(0, V·k_t): k_t = 4 on a fifth of the nights (short slow-wave or calibrating, spec 5.6–5.7);
///   15% of nights are missing completely at random.
///
/// **Calibrated path (plain arm, must pass).** The production blocks and discount factors (the level layout of respiratory rate,
/// skin temperature and SpO₂; the trend layout of VO₂ max and walking speed, also sleep RHR's first block), the production prior,
/// missing nights, noise multipliers and the hardware-change multiplier (on both layouts; in production it reaches a trend block
/// through sleep RHR), with δ_v = 1, ν = ∞ and no clipping. Exact, so every PIT
/// below is iid uniform, and the series' joint log predictive density obeys the marginal-likelihood identity exactly.
///
/// **Production arm (bounded deviation).** The production spec as it is (`FeatureModelSpecs.spec`: δ_v = 0.98, Student-t weight
/// ν = 4, standardized residual clip ±3) on the same simulated data. It deviates on purpose: the t weight is a one-step
/// approximation (about 93% Gaussian efficiency for ψ(z) = 5z/(4 + z²), so state errors run about 4–5% wider than reported), δ_v
/// forgets on purpose (n saturates near 50, so the precision posterior is wider than the truth needs), and clipping slows the first
/// nights of learning when the noise scale is far from S₀. The bound below was declared before the first run.
///
/// **Test quantities.** (1) the true level's posterior PIT, T_n((θ − m)/√C₀₀), at nights 1, 7, 30 and 60; (2) the true slope's at
/// night 60 (trend); (3) the true precision's, P(φ ≤ φ_true | D₆₀) under Gamma(n/2, nS/2); (4) the one-step predictive PIT of every
/// observed night under T_n(f, Q), pooled (independent and uniform under the model, Rosenblatt 1952); (5) Modrák et al. (2023)'s
/// data-dependent quantity, the joint log predictive density of the series given the precision, log p(y₁…y₆₀ | φ) =
/// Σ log N(y_t | f_t, Q_t/(S_{t−1}φ)), ranked under the precision posterior (plain arm only; exact there); and (6) the identity
/// Σ_t ln p(y_t | D_{t−1}) = log p(y | φ) + log p(φ) − log p(φ | y) between the engine's `logPredictiveDensity` and the
/// normal-gamma closed form (Chib 1995), to 1e-9 relative.
///
/// **Thresholds (declared before the first run).**
/// - Plain arm, each test quantity: χ² over 20 equal bins ≤ 43.82 (χ²₁₉ upper 0.1%), Kolmogorov–Smirnov √n·D ≤ 1.95 (upper 0.1%),
///   and the 50% and 90% central-interval coverage within 3.29 binomial standard errors (two-sided 0.1%). About 60 such checks per
///   run, so the family-wise false-alarm rate is at most about 5% (Bonferroni); the seeds are fixed, so a run is reproducible.
/// - Production arm, level and slope at night 60 and the predictive PIT of nights 15–60: D ≤ 0.08, 50% coverage in [0.40, 0.60],
///   90% coverage in [0.84, 0.96] (expected near 0.48 and 0.88 from the efficiency loss; the width is sampling noise at 1,000 series
///   plus margin). Precision at night 60: D ≤ 0.12, 50% coverage in [0.45, 0.70], 90% coverage in [0.86, 0.99] (expected over-cover,
///   near 0.60 and 0.96: δ_v keeps n near 35 at night 60 where the exponentially weighted S has an effective size near 54). Nights
///   1–14 of the predictive PIT and the levels at nights 1, 7 and 30 are printed, not bounded (clipping is still catching up there).
///
/// **Out of scope.** Multi-block layouts (lnRMSSD, sleep RHR with its regression block, behavioural features with the weekday
/// indicator, the menstrual Fourier block): component discounting R = D P D with different δ per block gives W = D P D − P, which
/// need not be positive semi-definite, so there is no generative model to simulate from. The `.regressionOnly` and `.none` masks,
/// covariate marginalization (`regressorVariances`), δ_level reselection (`DiscountReselector`) and everything `EngineRunner` does
/// around the filter (CUSUM freezes, label masks, checkpoints). Calibration under the filter's own prior, not under real data.
///
/// **First run (1 November 2026, Linux; the bounds above were not changed after it).** Plain arm: every check passes; the largest χ²
/// is 28.8 and the largest √n·D 1.28 at 10,000 series; the identity holds to 1.5e-15. Production arm at 10,000 series (level,
/// trend): level at night 60 covers 0.882 / 0.886 of its 90% intervals (KS 0.016 / 0.021), the slope 0.885, the predictive PIT of
/// nights 15–60 0.897 / 0.903; precision at night 60 covers 0.943 / 0.884 (KS 0.043 / 0.086), so for the trend the precision
/// posterior is shifted rather than only wider. Unbounded, for the record: the level at night 1 covers 0.823 / 0.791 and the
/// predictive PIT of nights 1–14 0.856 / 0.850 (the prior's n₀ = 1 makes the first nights' residuals heavy-tailed, and the t
/// weight and the clip act on them).
///
/// Size: 1,000 series of 60 nights per layout by default (both arms, about 0.7 s on Linux); 10,000 under `DV_SLOW_TESTS=1`
/// (about 8 s).
@Suite("DiscountDLM simulation-based calibration (TS-1)")
struct DLMSimulationBasedCalibrationTests {

    // MARK: - Design (fixed before the first run)

    /// The two single-block production layouts.
    enum Layout: String, CaseIterable, Sendable, CustomTestStringConvertible {
        /// Local level: respiratory rate (also skin temperature and SpO₂). G = [1], F = [1].
        case level
        /// Local linear trend: VO₂ max (also walking speed, and sleep RHR's first block). G = [[1, 1], [0, 1]], F = [1, 0].
        case trend

        var key: FeatureKey {
            switch self {
            case .level: .respiratoryRate
            case .trend: .vo2Max
            }
        }

        var testDescription: String { rawValue }
    }

    static let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    static let nights = 60
    static let levelCheckpoints = [1, 7, 30, 60]
    static let missingProbability = 0.15
    static let inflatedNoiseProbability = 0.2
    static let inflatedNoiseMultiplier = EngineParameters.calibratingNoiseVarianceMultiplier
    /// Every fourth series has a hardware change: ×10 on the level's process noise for 14 nights from night 20 (spec 5.7).
    static let hardwareChangeNights = 20..<(20 + EngineParameters.hardwareChangeDurationDays)
    /// The production arm's predictive PIT is bounded from this night on.
    static let productionBurnIn = 15
    static let quickReplications = 1_000
    static let fullReplications = 10_000

    // Plain arm: upper 0.1% points.
    static let chiSquareCritical = 43.82
    static let kolmogorovCritical = 1.95
    static let coverageZ = 3.29

    /// A preregistered deviation bound for the production arm.
    struct DeviationBound {
        let maximumKS: Double
        let coverage50: ClosedRange<Double>
        let coverage90: ClosedRange<Double>
    }

    static let productionStateBound = DeviationBound(maximumKS: 0.08, coverage50: 0.40...0.60, coverage90: 0.84...0.96)
    static let productionPrecisionBound = DeviationBound(maximumKS: 0.12, coverage50: 0.45...0.70, coverage90: 0.86...0.99)

    // MARK: - Tests

    @Test("Plain conjugate arm is calibrated: level, slope, noise precision, predictive and joint-density ranks", arguments: Layout.allCases)
    func plainArmIsCalibrated(layout: Layout) throws {
        let run = try #require(Self.quickRuns[layout])
        Self.report(run, layout: layout, label: "quick")
        Self.expectPlainCalibrated(run.plain, layout: layout)
    }

    @Test("The engine's log predictive densities obey the normal-gamma marginal-likelihood identity", arguments: Layout.allCases)
    func logPredictiveDensityIdentity(layout: Layout) throws {
        let run = try #require(Self.quickRuns[layout])
        #expect(run.plain.worstIdentityError <= 1e-9, "\(layout): worst relative error \(run.plain.worstIdentityError)")
    }

    @Test("Production arm (t weights, clip ±3, δ_v 0.98) stays within its preregistered deviation bound", arguments: Layout.allCases)
    func productionArmWithinBound(layout: Layout) throws {
        let run = try #require(Self.quickRuns[layout])
        Self.expectProductionWithinBound(run.production, layout: layout)
    }

    @Test("Full: 10,000 series per layout, both arms", .slowGate, arguments: Layout.allCases)
    func fullRun(layout: Layout) {
        let run = Self.simulate(layout, replications: Self.fullReplications)
        Self.report(run, layout: layout, label: "full")
        Self.expectPlainCalibrated(run.plain, layout: layout)
        #expect(run.plain.worstIdentityError <= 1e-9, "\(layout): worst relative error \(run.plain.worstIdentityError)")
        Self.expectProductionWithinBound(run.production, layout: layout)
    }

    @Test("Helpers: the regularized incomplete gamma matches closed forms and χ² table points")
    func incompleteGammaMatchesReferences() {
        // χ²(2): P(1, x/2) = 1 − e^{−x/2}.
        for x in [0.01, 0.5, 1, 2.5, 7, 20] {
            #expect(abs(Self.regularizedLowerGamma(1, x / 2) - (1 - exp(-x / 2))) <= 1e-13)
        }
        // χ² upper 5% points (Abramowitz & Stegun table 26.8): df 1 → 3.841459, df 10 → 18.307038, df 60 → 79.081944.
        #expect(abs(Self.regularizedLowerGamma(0.5, 3.841459 / 2) - 0.95) <= 1e-6)
        #expect(abs(Self.regularizedLowerGamma(5, 18.307038 / 2) - 0.95) <= 1e-6)
        #expect(abs(Self.regularizedLowerGamma(30, 79.081944 / 2) - 0.95) <= 1e-6)
    }

    // MARK: - Assertions

    static func expectPlainCalibrated(_ arm: ArmTally, layout: Layout, sourceLocation: SourceLocation = #_sourceLocation) {
        for checkpoint in levelCheckpoints {
            expectUniform(arm.levelPIT[checkpoint] ?? [], "\(layout) level, night \(checkpoint)", sourceLocation: sourceLocation)
        }
        if layout == .trend {
            expectUniform(arm.slopePIT, "\(layout) slope, night \(nights)", sourceLocation: sourceLocation)
        }
        expectUniform(arm.precisionPIT, "\(layout) precision, night \(nights)", sourceLocation: sourceLocation)
        expectUniform(arm.predictivePIT + arm.earlyPredictivePIT, "\(layout) one-step predictive", sourceLocation: sourceLocation)
        expectUniform(arm.jointDensityPIT, "\(layout) joint log predictive density", sourceLocation: sourceLocation)
    }

    static func expectProductionWithinBound(_ arm: ArmTally, layout: Layout, sourceLocation: SourceLocation = #_sourceLocation) {
        expectWithin(productionStateBound, arm.levelPIT[nights] ?? [], "\(layout) level, night \(nights)", sourceLocation: sourceLocation)
        if layout == .trend {
            expectWithin(productionStateBound, arm.slopePIT, "\(layout) slope, night \(nights)", sourceLocation: sourceLocation)
        }
        expectWithin(
            productionStateBound, arm.predictivePIT, "\(layout) predictive, nights \(productionBurnIn)–\(nights)",
            sourceLocation: sourceLocation
        )
        expectWithin(
            productionPrecisionBound, arm.precisionPIT, "\(layout) precision, night \(nights)", sourceLocation: sourceLocation
        )
    }

    static func expectUniform(_ pits: [Double], _ label: String, sourceLocation: SourceLocation) {
        let summary = Uniformity(pits)
        #expect(summary.count >= 500, "\(label): only \(summary.count) values", sourceLocation: sourceLocation)
        #expect(summary.chiSquare <= chiSquareCritical, "\(label): χ² = \(summary.chiSquare)", sourceLocation: sourceLocation)
        #expect(
            summary.ks * Double(summary.count).squareRoot() <= kolmogorovCritical, "\(label): KS D = \(summary.ks)",
            sourceLocation: sourceLocation
        )
        for (nominal, observed) in [(0.5, summary.coverage50), (0.9, summary.coverage90)] {
            let tolerance = coverageZ * (nominal * (1 - nominal) / Double(summary.count)).squareRoot()
            #expect(
                abs(observed - nominal) <= tolerance, "\(label): \(nominal) coverage \(observed)", sourceLocation: sourceLocation
            )
        }
    }

    static func expectWithin(_ bound: DeviationBound, _ pits: [Double], _ label: String, sourceLocation: SourceLocation) {
        let summary = Uniformity(pits)
        #expect(summary.count >= 500, "\(label): only \(summary.count) values", sourceLocation: sourceLocation)
        #expect(summary.ks <= bound.maximumKS, "\(label): KS D = \(summary.ks)", sourceLocation: sourceLocation)
        #expect(bound.coverage50.contains(summary.coverage50), "\(label): 50% coverage \(summary.coverage50)", sourceLocation: sourceLocation)
        #expect(bound.coverage90.contains(summary.coverage90), "\(label): 90% coverage \(summary.coverage90)", sourceLocation: sourceLocation)
    }

    /// One line per test quantity, so a run's measured statistics can be quoted (the log of `swift test`).
    static func report(_ run: CalibrationRun, layout: Layout, label: String) {
        func line(_ arm: String, _ name: String, _ pits: [Double]) {
            let s = Uniformity(pits)
            let text = String(
                format: "%@ %@ %@ %@: n %d, chi2 %.2f, KS %.4f, cov50 %.4f, cov90 %.4f",
                label, layout.rawValue, arm, name, s.count, s.chiSquare, s.ks, s.coverage50, s.coverage90
            )
            print("TS-1 SBC " + text)
        }
        for (arm, tally) in [("plain", run.plain), ("production", run.production)] {
            for checkpoint in levelCheckpoints {
                line(arm, "level@\(checkpoint)", tally.levelPIT[checkpoint] ?? [])
            }
            if layout == .trend { line(arm, "slope@\(nights)", tally.slopePIT) }
            line(arm, "precision@\(nights)", tally.precisionPIT)
            line(arm, "predictive 1-\(productionBurnIn - 1)", tally.earlyPredictivePIT)
            line(arm, "predictive \(productionBurnIn)-\(nights)", tally.predictivePIT)
            if arm == "plain" { line(arm, "joint-lpd", tally.jointDensityPIT) }
        }
        print("TS-1 SBC \(label) \(layout.rawValue) plain identity: worst relative error \(run.plain.worstIdentityError)")
    }

    // MARK: - Simulation

    /// What one arm records over all series.
    struct ArmTally: Sendable {
        var levelPIT: [Int: [Double]] = [:]
        var slopePIT: [Double] = []
        var precisionPIT: [Double] = []
        /// One-step predictive PITs of observed nights before `productionBurnIn`.
        var earlyPredictivePIT: [Double] = []
        /// From `productionBurnIn` on.
        var predictivePIT: [Double] = []
        /// Plain arm only.
        var jointDensityPIT: [Double] = []
        /// Plain arm only: the largest relative gap in the marginal-likelihood identity.
        var worstIdentityError: Double = 0
    }

    struct CalibrationRun: Sendable {
        var plain = ArmTally()
        var production = ArmTally()
    }

    /// The default size, simulated once for the three default tests.
    static let quickRuns: [Layout: CalibrationRun] = Dictionary(
        uniqueKeysWithValues: Layout.allCases.map { ($0, simulate($0, replications: quickReplications)) }
    )

    /// Series r of a layout draws from `SeededGenerator(seed: base + r)`; the full run's seeds include the quick run's.
    static func seedBase(_ layout: Layout) -> UInt64 {
        switch layout {
        case .level: 0x7351_0000
        case .trend: 0x7351_1000_0000
        }
    }

    static func simulate(_ layout: Layout, replications: Int) -> CalibrationRun {
        let productionSpec = FeatureModelSpecs.spec(for: layout.key, profile: profile)
        let plainSpec = DLMSpec(blocks: productionSpec.blocks, varianceDiscount: 1, robustDF: .infinity, residualClip: .infinity)
        let productionModel = DLMModel(spec: productionSpec)
        let plainModel = DLMModel(spec: plainSpec)
        let prior = FeatureModelSpecs.prior(for: layout.key, profile: profile, warmup: [])
        guard case .some(let firstBlock) = productionSpec.blocks.first, productionSpec.blocks.count == 1 else {
            preconditionFailure("SBC covers single-block layouts only")
        }
        let discount = firstBlock.discount
        let dimension = prior.mean.count
        let isTrend = layout == .trend
        let priorDegrees = prior.degreesOfFreedom
        let priorScale = prior.scale
        precondition(priorDegrees == priorDegrees.rounded() && priorDegrees >= 1, "the χ² draw needs an integer n₀")

        var run = CalibrationRun()
        for replication in 0..<replications {
            var random = SeededGenerator(seed: seedBase(layout) &+ UInt64(replication))
            // φ: n₀S₀φ ~ χ²(n₀).
            var chiSquare = 0.0
            for _ in 0..<Int(priorDegrees) {
                let z = random.nextGaussian()
                chiSquare += z * z
            }
            let precision = chiSquare / (priorDegrees * priorScale)
            let sd = (1 / precision).squareRoot()
            // θ₀ | φ ~ N(m₀, V·C₀/S₀).
            var scaleFree = Symmetric2(flat: prior.covariance, dimension: dimension).scaled(by: 1 / priorScale)
            var theta = scaleFree.draw(&random, scale: sd)
            theta.level += prior.mean[0]
            if isTrend { theta.slope += prior.mean[1] }
            let hardwareChange = replication % 4 == 0

            var plain = prior
            var production = prior
            var observedCount = 0
            var sumSquares = 0.0                // Σ e²/Q* (plain arm)
            var halfLogTerms = 0.0              // Σ −½ ln(2π Q*) (plain arm)
            var engineLogDensity = 0.0          // Σ ln p(y_t | D_{t−1}) from the engine (plain arm)

            for night in 1...nights {
                let processMultiplier = hardwareChange && hardwareChangeNights.contains(night)
                    ? EngineParameters.hardwareChangeProcessNoiseMultiplier : 1
                let observed = random.nextUnitOpen() >= missingProbability
                let noiseMultiplier = random.nextUnitOpen() < inflatedNoiseProbability ? inflatedNoiseMultiplier : 1

                // Scale-free reference recursion and the evolution it implies.
                let predicted = scaleFree.evolved(isTrend: isTrend)                    // P* = G C* Gᵀ
                var discounted = predicted.scaled(by: 1 / discount)                    // R* = P*/δ
                if processMultiplier != 1 {
                    discounted.a += (processMultiplier - 1) * (discounted.a - predicted.a)
                }
                let step = discounted.minus(predicted).draw(&random, scale: sd)       // ω ~ N(0, V·W*), W* = R* − P*
                if isTrend { theta.level += theta.slope }                             // Gθ
                theta.level += step.level
                theta.slope += step.slope
                let noise = random.nextGaussian() * sd * noiseMultiplier.squareRoot()
                let value: Double? = observed ? theta.level + noise : nil             // Fᵀθ = the level in both layouts
                scaleFree = observed ? discounted.updated(noiseMultiplier: noiseMultiplier) : discounted

                // The two arms on the same night.
                let observation = DLMObservation(value: value, noiseMultiplier: noiseMultiplier)
                let previousPlainScale = plain.scale
                let plainStep = DiscountDLM.step(
                    &plain, model: plainModel, observation: observation, mask: .all, processNoiseMultiplier: processMultiplier
                )
                let productionStep = DiscountDLM.step(
                    &production, model: productionModel, observation: observation, mask: .all,
                    processNoiseMultiplier: processMultiplier
                )
                if let value {
                    observedCount += 1
                    let plainPIT = predictivePIT(value, plainStep)
                    let productionPIT = predictivePIT(value, productionStep)
                    if night < productionBurnIn {
                        run.plain.earlyPredictivePIT.append(plainPIT)
                        run.production.earlyPredictivePIT.append(productionPIT)
                    } else {
                        run.plain.predictivePIT.append(plainPIT)
                        run.production.predictivePIT.append(productionPIT)
                    }
                    let residual = value - plainStep.forecastMean
                    let scaleFreeForecast = plainStep.forecastScale / previousPlainScale
                    sumSquares += residual * residual / scaleFreeForecast
                    halfLogTerms += -0.5 * log(2 * Double.pi * scaleFreeForecast)
                    engineLogDensity += plainStep.logPredictiveDensity ?? .nan
                }
                if levelCheckpoints.contains(night) {
                    run.plain.levelPIT[night, default: []].append(statePIT(theta.level, plain, component: 0))
                    run.production.levelPIT[night, default: []].append(statePIT(theta.level, production, component: 0))
                }
            }

            if layout == .trend {
                run.plain.slopePIT.append(statePIT(theta.slope, plain, component: 1))
                run.production.slopePIT.append(statePIT(theta.slope, production, component: 1))
            }
            run.plain.precisionPIT.append(precisionPIT(precision, plain))
            run.production.precisionPIT.append(precisionPIT(precision, production))

            // Joint log predictive density given φ (plain arm): g(φ) = (m/2) ln φ − φ·SS/2 + const, under Gamma(n/2, nS/2).
            if observedCount > 0 {
                run.plain.jointDensityPIT.append(
                    jointDensityPIT(
                        truePrecision: precision, observedCount: observedCount, sumSquares: sumSquares,
                        shape: plain.degreesOfFreedom / 2, rate: plain.degreesOfFreedom * plain.scale / 2
                    )
                )
            }
            // Σ ln p(y_t | D_{t−1}) = −½ Σ ln(2π Q*_t) + α₀ ln β₀ − lnΓ(α₀) − α ln β + lnΓ(α).
            let priorShape = priorDegrees / 2
            let priorRate = priorDegrees * priorScale / 2
            let posteriorShape = plain.degreesOfFreedom / 2
            let posteriorRate = plain.degreesOfFreedom * plain.scale / 2
            let closedForm = halfLogTerms + priorShape * log(priorRate) - lgamma(priorShape)
                - posteriorShape * log(posteriorRate) + lgamma(posteriorShape)
            let gap = abs(engineLogDensity - closedForm) / max(1, abs(closedForm))
            run.plain.worstIdentityError = max(run.plain.worstIdentityError, gap.isNaN ? .infinity : gap)
        }
        return run
    }

    /// T_{n_{t−1}}((y − f)/√Q).
    static func predictivePIT(_ value: Double, _ step: DLMStep) -> Double {
        DeterministicStats.studentTCDF((value - step.forecastMean) / step.forecastScale.squareRoot(), df: step.forecastDF)
    }

    /// T_n((θ_i − m_i)/√C_ii).
    static func statePIT(_ truth: Double, _ state: DLMState, component index: Int) -> Double {
        let dimension = state.mean.count
        let sd = state.covariance[index * dimension + index].squareRoot()
        return DeterministicStats.studentTCDF((truth - state.mean[index]) / sd, df: state.degreesOfFreedom)
    }

    /// P(φ ≤ φ_true | D) under Gamma(n/2, rate nS/2).
    static func precisionPIT(_ precision: Double, _ state: DLMState) -> Double {
        regularizedLowerGamma(state.degreesOfFreedom / 2, state.degreesOfFreedom * state.scale * precision / 2)
    }

    /// P_post(g(φ) ≤ g(φ_true)) for g(φ) = (m/2) ln φ − φ·SS/2, φ ~ Gamma(shape, rate). g is concave in u = ln φ with its peak at
    /// ln(m/SS), so {g ≤ g(φ_true)} is (0, φ_low] ∪ [φ_high, ∞) with φ_true one of the two ends; the other is found by bisection.
    static func jointDensityPIT(truePrecision: Double, observedCount: Int, sumSquares: Double, shape: Double, rate: Double) -> Double {
        let half = Double(observedCount) / 2
        func g(_ u: Double) -> Double { half * u - exp(u) * sumSquares / 2 }
        let trueU = log(truePrecision)
        let peak = log(Double(observedCount) / sumSquares)
        let target = g(trueU)
        let direction: Double = trueU > peak ? -1 : 1
        var inside = peak
        var reach = 1.0
        while g(peak + direction * reach) > target { reach *= 2 }
        var outside = peak + direction * reach
        for _ in 0..<200 {
            let middle = (inside + outside) / 2
            if middle == inside || middle == outside { break }
            if g(middle) > target { inside = middle } else { outside = middle }
        }
        let otherU = (inside + outside) / 2
        let lower = min(trueU, otherU)
        let upper = max(trueU, otherU)
        return regularizedLowerGamma(shape, rate * exp(lower)) + 1 - regularizedLowerGamma(shape, rate * exp(upper))
    }

    /// P(a, x), the regularized lower incomplete gamma function (Numerical Recipes 3rd ed. §6.2: series below a + 1, Lentz's
    /// continued fraction for the complement above).
    static func regularizedLowerGamma(_ a: Double, _ x: Double) -> Double {
        precondition(a > 0, "shape must be positive")
        guard x > 0 else { return 0 }
        guard x.isFinite else { return 1 }
        let logPrefactor = a * log(x) - x - lgamma(a)
        if x < a + 1 {
            var term = 1 / a
            var sum = term
            var ap = a
            for _ in 0..<10_000 {
                ap += 1
                term *= x / ap
                sum += term
                if abs(term) < abs(sum) * 1e-16 { break }
            }
            return sum * exp(logPrefactor)
        }
        let tiny = 1e-300
        var b = x + 1 - a
        var c = 1 / tiny
        var d = 1 / b
        var h = d
        for i in 1...10_000 {
            let an = -Double(i) * (Double(i) - a)
            b += 2
            d = an * d + b
            if abs(d) < tiny { d = tiny }
            c = b + an / c
            if abs(c) < tiny { c = tiny }
            d = 1 / d
            let delta = d * c
            h *= delta
            if abs(delta - 1) < 1e-16 { break }
        }
        return 1 - exp(logPrefactor) * h
    }

    // MARK: - Uniformity summaries

    struct Uniformity {
        let count: Int
        /// Pearson χ² over 20 equal-width bins.
        let chiSquare: Double
        /// sup |F_n(u) − u|.
        let ks: Double
        /// Share inside the central 50% and 90% intervals (|u − ½| < level/2).
        let coverage50: Double
        let coverage90: Double

        init(_ pits: [Double]) {
            count = pits.count
            guard !pits.isEmpty else {
                chiSquare = .infinity
                ks = 1
                coverage50 = 0
                coverage90 = 0
                return
            }
            let n = Double(pits.count)
            let bins = 20
            var counts = [Int](repeating: 0, count: bins)
            for u in pits {
                counts[min(bins - 1, max(0, Int(u * Double(bins))))] += 1
            }
            let expected = n / Double(bins)
            chiSquare = counts.reduce(0) { $0 + (Double($1) - expected) * (Double($1) - expected) / expected }
            let sorted = pits.sorted()
            var distance = 0.0
            for (index, u) in sorted.enumerated() {
                distance = max(distance, Double(index + 1) / n - u, u - Double(index) / n)
            }
            ks = distance
            coverage50 = Double(pits.filter { abs($0 - 0.5) < 0.25 }.count) / n
            coverage90 = Double(pits.filter { abs($0 - 0.5) < 0.45 }.count) / n
        }
    }

    // MARK: - Scale-free covariance in scalars (dimension 1 or 2), independent of the engine's `Matrix`

    /// A state draw: the level, and the slope for the trend layout (unused for the level layout).
    struct StateDraw {
        var level: Double
        var slope: Double
    }

    /// A symmetric 1×1 or 2×2 matrix [[a, b], [b, c]]; for dimension 1 only `a` is used (b = c = 0).
    struct Symmetric2 {
        var a: Double
        var b: Double
        var c: Double

        init(a: Double, b: Double, c: Double) {
            self.a = a
            self.b = b
            self.c = c
        }

        init(flat: [Double], dimension: Int) {
            precondition(dimension == 1 || dimension == 2, "dimension 1 or 2")
            self.init(a: flat[0], b: dimension == 2 ? flat[1] : 0, c: dimension == 2 ? flat[3] : 0)
        }

        func scaled(by factor: Double) -> Symmetric2 {
            Symmetric2(a: a * factor, b: b * factor, c: c * factor)
        }

        func minus(_ other: Symmetric2) -> Symmetric2 {
            Symmetric2(a: a - other.a, b: b - other.b, c: c - other.c)
        }

        /// G M Gᵀ: G = [1] for the level layout, [[1, 1], [0, 1]] for the trend layout.
        func evolved(isTrend: Bool) -> Symmetric2 {
            isTrend ? Symmetric2(a: a + 2 * b + c, b: b + c, c: c) : self
        }

        /// The posterior after one observation with F = e₀ (the level) and noise multiplier k: M − (M F)(M F)ᵀ / (Fᵀ M F + k).
        func updated(noiseMultiplier k: Double) -> Symmetric2 {
            let q = a + k
            return Symmetric2(a: a - a * a / q, b: b - a * b / q, c: c - b * b / q)
        }

        /// scale · L z with L the lower Cholesky factor (a zero pivot gives a zero column) and z two standard normals (always two,
        /// so both layouts consume the stream the same way).
        func draw(_ random: inout SeededGenerator, scale: Double) -> StateDraw {
            let z0 = random.nextGaussian()
            let z1 = random.nextGaussian()
            let l00 = max(0, a).squareRoot()
            let l10 = l00 > 0 ? b / l00 : 0
            let l11 = max(0, c - l10 * l10).squareRoot()
            return StateDraw(level: scale * l00 * z0, slope: scale * (l10 * z0 + l11 * z1))
        }
    }
}
