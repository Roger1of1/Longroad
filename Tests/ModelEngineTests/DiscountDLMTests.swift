import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

@Suite("折扣 DLM")
struct DiscountDLMTests {

    // MARK: - 辅助

    /// 全局约束：浮点断言用 abs(a − b) <= tolerance，容差在每条断言旁写明。
    private func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
        abs(a - b) <= tolerance
    }

    /// 生产超参数（规格 5.1，经 Task 1 的 `EngineParameters.FeatureModel`）：观测方差折扣 0.98，ν = 4，裁剪 ±3。
    private func makeSpec(_ blocks: [StateBlock],
                          varianceDiscount: Double = EngineParameters.FeatureModel.varianceDiscount,
                          robustDF: Double = EngineParameters.FeatureModel.robustDegreesOfFreedom,
                          residualClip: Double = EngineParameters.FeatureModel.residualClip) -> DLMSpec {
        DLMSpec(blocks: blocks, varianceDiscount: varianceDiscount, robustDF: robustDF, residualClip: residualClip)
    }

    /// 全部折扣 1、ν = ∞、不裁剪：退化为标准 Kalman 的参数。块本身的折扣由调用方传 1。
    private func kalmanSpec(_ blocks: [StateBlock]) -> DLMSpec {
        DLMSpec(blocks: blocks, varianceDiscount: 1, robustDF: .infinity, residualClip: .infinity)
    }

    private func observation(_ value: Double?,
                             regressors: [Double] = [],
                             indicator: Double = 0,
                             phase: Double? = nil,
                             noise: Double = 1) -> DLMObservation {
        DLMObservation(value: value, regressors: regressors, indicator: indicator, phase: phase, noiseMultiplier: noise)
    }

    /// n×n 单位阵的扁平形式。
    private func identity(_ n: Int) -> [Double] {
        diagonal(Array(repeating: 1, count: n))
    }

    /// 对角阵的扁平形式。
    private func diagonal(_ values: [Double]) -> [Double] {
        let n = values.count
        var flat = [Double](repeating: 0, count: n * n)
        for i in 0..<n { flat[i * n + i] = values[i] }
        return flat
    }

    /// R-4-1 的最大布局：sleepRHR 的 trend + regression(3) + fourier(2) = 9 维。
    private var nineDimensionalSpec: DLMSpec {
        makeSpec([.trend(discount: 0.97),
                  .regression(count: 3, discount: 0.995),
                  .fourier(harmonics: 2, period: 28, discount: 0.99)])
    }

    /// 9 维布局的 sleepRHR 量级先验：水平 50 bpm（SD 5，规格 5.6）、斜率 0（SD 5/56，R-4-4）、
    /// β 中心 (0, 0, +0.55) bpm/z、SD (1, 1, 0.55)（R-4-3）、Fourier 系数 SD 2.0（R-4-4）；观测噪声 2.0² = 4（规格 5.6）。
    private func nineDimensionalPrior(degreesOfFreedom: Double) -> DLMState {
        DLMState(prior: [50, 0, 0, 0, 0.55, 0, 0, 0, 0],
                 covariance: diagonal([25, (5.0 / 56) * (5.0 / 56), 1, 1, 0.3025, 4, 4, 4, 4]),
                 degreesOfFreedom: degreesOfFreedom, scale: 4)
    }

    // MARK: - 结构

    @Test("状态维数按块累加：level 1、trend 2、regression k、indicator 1、fourier 2h，最大布局 9 维")
    func stateDimensionSumsBlocks() {
        #expect(makeSpec([.level(discount: 0.97)]).stateDimension == 1)
        #expect(makeSpec([.trend(discount: 0.97)]).stateDimension == 2)
        #expect(makeSpec([.level(discount: 0.97), .regression(count: 3, discount: 0.995)]).stateDimension == 4)
        #expect(makeSpec([.level(discount: 0.97), .indicator(discount: 0.99)]).stateDimension == 2)
        // 女性 lnRMSSD：level + 3 回归 + 2 阶 Fourier = 8
        #expect(makeSpec([.level(discount: 0.97),
                          .regression(count: 3, discount: 0.995),
                          .fourier(harmonics: 2, period: 28, discount: 0.99)]).stateDimension == 8)
        // R-4-1：sleepRHR 的 trend + 3 回归 + 2 阶 Fourier = 9，是引擎的最大维数
        #expect(nineDimensionalSpec.stateDimension == 9)
    }

    @Test("DLMObservation 的默认参数：regressors []、indicator 0、phase nil、noiseMultiplier 1")
    func observationDefaultsMatchContract() {
        // R-3-5：后四个参数有默认值，Task 6 直接消费（审查发现 4）
        #expect(DLMObservation(value: 1) == DLMObservation(value: 1, regressors: [], indicator: 0, phase: nil, noiseMultiplier: 1))
        let missing = DLMObservation(value: nil)
        #expect(missing.value == nil)
        #expect(missing.regressors.isEmpty)
        #expect(missing.indicator == 0)
        #expect(missing.phase == nil)
        #expect(missing.noiseMultiplier == 1)
    }

    @Test("F 的构造：level 1、trend [1,0]、regression 回归量、indicator 指示值、fourier 每谐波 [1,0]；phase 不参与")
    func observationVectorPerBlock() {
        let spec = makeSpec([.trend(discount: 0.97),
                             .regression(count: 2, discount: 0.995),
                             .indicator(discount: 0.99),
                             .fourier(harmonics: 2, period: 28, discount: 0.99)])
        let f = DiscountDLM.observationVector(spec: spec, observation: observation(nil, regressors: [0.7, -1.2], indicator: 1))
        #expect(f == [1, 0, 0.7, -1.2, 1, 1, 0, 1, 0])
        #expect(DiscountDLM.observationVector(spec: makeSpec([.level(discount: 0.97)]), observation: observation(nil)) == [1])
        // phase 只存不用：带相位与不带相位的 F 逐位相同，预测也相同
        let withPhase = DiscountDLM.observationVector(spec: spec, observation: observation(nil, regressors: [0.7, -1.2], indicator: 1, phase: 1.0))
        #expect(withPhase == f)
        let state = DLMState(prior: [10, 0.1, 1, -1, 2, 0.5, 0.3, -0.2, 0.1], covariance: identity(9), degreesOfFreedom: 10, scale: 1)
        let plain = DiscountDLM.forecast(state, spec: spec, observation: observation(nil, regressors: [0.7, -1.2], indicator: 1))
        let phased = DiscountDLM.forecast(state, spec: spec, observation: observation(nil, regressors: [0.7, -1.2], indicator: 1, phase: 2.5))
        #expect(plain.mean == phased.mean)
        #expect(plain.scale == phased.scale)
    }

    @Test("G 的构造：trend 把斜率加进水平并耦合协方差，regression 与 indicator 为恒等，fourier 按 2πj/period 旋转且整周期后复位")
    func evolutionMatrixPerBlock() {
        let spec = kalmanSpec([.trend(discount: 1), .regression(count: 1, discount: 1), .fourier(harmonics: 1, period: 4, discount: 1)])
        let g = DiscountDLM.evolutionMatrix(spec: spec)
        #expect(g.rows == 5 && g.cols == 5)
        // trend 块 [[1, 1], [0, 1]]
        #expect(g[0, 0] == 1 && g[0, 1] == 1 && g[1, 0] == 0 && g[1, 1] == 1)
        // regression 块 [1]，与其他块无耦合
        #expect(g[2, 2] == 1 && g[0, 2] == 0 && g[2, 0] == 0 && g[2, 3] == 0)
        // fourier 块：ω = 2π/4 = π/2，[[cos ω, sin ω], [−sin ω, cos ω]] = [[0, 1], [−1, 0]]（W&H 8.6 的约定）
        #expect(isApproximatelyEqual(g[3, 3], 0, tolerance: 1e-12))   // cos(π/2) = 6.1e-17
        #expect(isApproximatelyEqual(g[3, 4], 1, tolerance: 1e-12))
        #expect(isApproximatelyEqual(g[4, 3], -1, tolerance: 1e-12))
        #expect(isApproximatelyEqual(g[4, 4], 0, tolerance: 1e-12))
        // 通过缺失步观察 a = G m：m = [10, 0.5, −0.03, 1, 0] → [10.5, 0.5, −0.03, 0, −1]
        var state = DLMState(prior: [10, 0.5, -0.03, 1, 0], covariance: identity(5), degreesOfFreedom: 10, scale: 1)
        _ = DiscountDLM.step(&state, spec: spec, observation: observation(nil, regressors: [0]), mask: .all, processNoiseMultiplier: 1)
        let expected = [10.5, 0.5, -0.03, 0, -1]
        for i in 0..<5 {
            #expect(isApproximatelyEqual(state.mean[i], expected[i], tolerance: 1e-12))
        }
        // 折扣全为 1 时 R = G C Gᵀ：trend 块 [[1,1],[0,1]]·I·[[1,0],[1,1]] = [[2, 1], [1, 1]]
        #expect(isApproximatelyEqual(state.covariance[0 * 5 + 0], 2, tolerance: 1e-12))
        #expect(isApproximatelyEqual(state.covariance[0 * 5 + 1], 1, tolerance: 1e-12))
        #expect(isApproximatelyEqual(state.covariance[1 * 5 + 0], 1, tolerance: 1e-12))
        #expect(isApproximatelyEqual(state.covariance[1 * 5 + 1], 1, tolerance: 1e-12))
        // 再走 3 个缺失步：Fourier 块转满一周（4 × π/2）回到 [1, 0]，趋势又加了 3 次斜率 → 12.0
        for _ in 0..<3 {
            _ = DiscountDLM.step(&state, spec: spec, observation: observation(nil, regressors: [0]), mask: .all, processNoiseMultiplier: 1)
        }
        #expect(isApproximatelyEqual(state.mean[0], 12.0, tolerance: 1e-12))
        #expect(isApproximatelyEqual(state.mean[3], 1, tolerance: 1e-12))
        #expect(isApproximatelyEqual(state.mean[4], 0, tolerance: 1e-12))

        // 审查发现 1：第 j 个谐波转角 ω_j = 2πj/period（规格 5.1「2 阶 Fourier」）。
        // harmonics: 2、period 4：ω₁ = π/2、ω₂ = π，第二谐波块 = [[−1, 0], [0, −1]]；丢掉 j 的实现会让两个谐波同步。
        let two = kalmanSpec([.level(discount: 1), .fourier(harmonics: 2, period: 4, discount: 1)])
        let g2 = DiscountDLM.evolutionMatrix(spec: two)
        #expect(g2.rows == 5 && g2.cols == 5)
        #expect(isApproximatelyEqual(g2[3, 3], -1, tolerance: 1e-12))
        #expect(isApproximatelyEqual(g2[3, 4], 0, tolerance: 1e-12))   // sin(π) = 1.2e-16
        #expect(isApproximatelyEqual(g2[4, 3], 0, tolerance: 1e-12))
        #expect(isApproximatelyEqual(g2[4, 4], -1, tolerance: 1e-12))
        // 从 m = [0, 1, 0, 1, 0] 走两个缺失步：1 步后第一谐波转 π/2 → [0, −1]，第二谐波转 π → [−1, 0]；
        // 2 步后第一谐波转半周被取反 → [−1, 0]，第二谐波转满一周复位 → [1, 0]
        var twoState = DLMState(prior: [0, 1, 0, 1, 0], covariance: identity(5), degreesOfFreedom: 10, scale: 1)
        _ = DiscountDLM.step(&twoState, spec: two, observation: observation(nil), mask: .all, processNoiseMultiplier: 1)
        let afterOne = [0.0, 0, -1, -1, 0]
        for i in 0..<5 {
            #expect(isApproximatelyEqual(twoState.mean[i], afterOne[i], tolerance: 1e-12))
        }
        _ = DiscountDLM.step(&twoState, spec: two, observation: observation(nil), mask: .all, processNoiseMultiplier: 1)
        let afterTwo = [0.0, -1, 0, 1, 0]
        for i in 0..<5 {
            #expect(isApproximatelyEqual(twoState.mean[i], afterTwo[i], tolerance: 1e-12))
        }
    }

    @Test("一步预测按各块组合：level + regression 加权回归量、level + indicator 按指示值开关、trend 先加斜率")
    func forecastUsesBlockObservationVectors() {
        // level + regression(2)：f = 10 + 1·2 − 1·3 = 9
        let regression = kalmanSpec([.level(discount: 1), .regression(count: 2, discount: 1)])
        let regressionState = DLMState(prior: [10, 1, -1], covariance: identity(3), degreesOfFreedom: 10, scale: 1)
        let regressionForecast = DiscountDLM.forecast(regressionState, spec: regression, observation: observation(nil, regressors: [2, 3]))
        #expect(isApproximatelyEqual(regressionForecast.mean, 9, tolerance: 1e-12))
        // level + indicator：工作日 12，非工作日 10
        let indicator = kalmanSpec([.level(discount: 1), .indicator(discount: 1)])
        let indicatorState = DLMState(prior: [10, 2], covariance: identity(2), degreesOfFreedom: 10, scale: 1)
        #expect(isApproximatelyEqual(DiscountDLM.forecast(indicatorState, spec: indicator, observation: observation(nil, indicator: 1)).mean, 12, tolerance: 1e-12))
        #expect(isApproximatelyEqual(DiscountDLM.forecast(indicatorState, spec: indicator, observation: observation(nil, indicator: 0)).mean, 10, tolerance: 1e-12))
        // trend：F = [1, 0]，但 a = G m 先把斜率加进水平 → 10.5
        let trend = kalmanSpec([.trend(discount: 1)])
        let trendState = DLMState(prior: [10, 0.5], covariance: identity(2), degreesOfFreedom: 10, scale: 1)
        #expect(isApproximatelyEqual(DiscountDLM.forecast(trendState, spec: trend, observation: observation(nil)).mean, 10.5, tolerance: 1e-12))
    }

    // MARK: - 规格第 13 节的 DLM 性质

    @Test("缺失日：后验均值等于先验，协方差按块折扣变宽，跨块项除以 √(δᵢδⱼ)，n、S 不变")
    func missingDayKeepsMeanAndDiscountsCovariance() {
        // 规格 5.1：δ_level 0.97，δ_regression 0.995；规格 5.6：lnRMSSD 观测噪声 0.15² = 0.0225
        let spec = makeSpec([.level(discount: 0.97), .regression(count: 1, discount: 0.995)])
        var state = DLMState(prior: [4.0, -0.03], covariance: [1, 0.5, 0.5, 1], degreesOfFreedom: 10, scale: 0.0225)
        let before = state
        let step = DiscountDLM.step(&state, spec: spec, observation: observation(nil, regressors: [1.0]), mask: .all, processNoiseMultiplier: 1)
        // G = I，a = m 逐位相等
        #expect(state.mean == before.mean)
        // 手算：1/0.97 = 1.030927835051547；0.5/√(0.97·0.995) = 0.508947044626508；1/0.995 = 1.005025125628141
        #expect(isApproximatelyEqual(state.covariance[0], 1.030927835051547, tolerance: 1e-12))
        #expect(isApproximatelyEqual(state.covariance[1], 0.508947044626508, tolerance: 1e-12))
        #expect(isApproximatelyEqual(state.covariance[2], 0.508947044626508, tolerance: 1e-12))
        #expect(isApproximatelyEqual(state.covariance[3], 1.005025125628141, tolerance: 1e-12))
        #expect(state.degreesOfFreedom == before.degreesOfFreedom)
        #expect(state.scale == before.scale)
        // 输出：没有残差类量，权重 1，水平取先验
        #expect(step.innovation == nil)
        #expect(step.standardizedInnovation == nil)
        #expect(step.logPredictiveDensity == nil)
        #expect(step.deviationFromLevel == nil)
        #expect(step.robustWeight == 1)
        #expect(step.level == 4.0)
        #expect(isApproximatelyEqual(step.levelVariance, 1.030927835051547, tolerance: 1e-12))
        // 预测量照常：f = 4 − 0.03·1 = 3.97；Q = R₀₀ + 2R₀₁ + R₁₁ + S = 3.076347049932703
        #expect(isApproximatelyEqual(step.forecastMean, 3.97, tolerance: 1e-12))
        #expect(isApproximatelyEqual(step.forecastScale, 3.076347049932703, tolerance: 1e-12))
        #expect(step.forecastDF == 10)
    }

    @Test("全部折扣为 1 且 ν→∞ 时两步递推与教科书 Kalman 手算逐位一致")
    func degeneratesToTextbookKalman() throws {
        // 已知观测方差 V = 1：n = 1e12 让 S 实际固定（第 1 步 z² = 1，S 精确不变；第 2 步相对漂移 5e-13）
        // level + regression(1)，m₀ = [10, 0]，C₀ = diag(4, 1)
        let spec = kalmanSpec([.level(discount: 1), .regression(count: 1, discount: 1)])
        var state = DLMState(prior: [10, 0], covariance: [4, 0, 0, 1], degreesOfFreedom: 1e12, scale: 1)
        let tolerance = 1e-9   // S 的有限 n 漂移 ≤ 5e-13，Joseph 形式与 R − AAᵀQ 只差舍入
        // 第 1 步 x = 2，y = 13：F = [1, 2]，R = C₀
        //   f = 10；Q = FᵀRF + V = 4 + 4 + 1 = 9；e = 3；A = RF/Q = [4, 2]/9
        //   m = [10 + 12/9, 6/9] = [34/3, 2/3]
        //   C = R − A Aᵀ Q = [[4 − 16/9, −8/9], [−8/9, 1 − 4/9]] = [[20/9, −8/9], [−8/9, 5/9]]
        let step1 = DiscountDLM.step(&state, spec: spec, observation: observation(13, regressors: [2]), mask: .all, processNoiseMultiplier: 1)
        let e1 = try #require(step1.innovation)
        #expect(isApproximatelyEqual(step1.forecastMean, 10, tolerance: tolerance))
        #expect(isApproximatelyEqual(step1.forecastScale, 9, tolerance: tolerance))
        #expect(isApproximatelyEqual(e1, 3, tolerance: tolerance))
        #expect(step1.robustWeight == 1)
        #expect(isApproximatelyEqual(state.mean[0], 34.0 / 3, tolerance: tolerance))
        #expect(isApproximatelyEqual(state.mean[1], 2.0 / 3, tolerance: tolerance))
        #expect(isApproximatelyEqual(state.covariance[0], 20.0 / 9, tolerance: tolerance))
        #expect(isApproximatelyEqual(state.covariance[1], -8.0 / 9, tolerance: tolerance))
        #expect(isApproximatelyEqual(state.covariance[2], -8.0 / 9, tolerance: tolerance))
        #expect(isApproximatelyEqual(state.covariance[3], 5.0 / 9, tolerance: tolerance))
        #expect(isApproximatelyEqual(state.scale, 1, tolerance: tolerance))
        #expect(isApproximatelyEqual(step1.level, 34.0 / 3, tolerance: tolerance))
        #expect(isApproximatelyEqual(step1.levelVariance, 20.0 / 9, tolerance: tolerance))
        // 第 2 步 x = 1，y = 13：F = [1, 1]，R = C₁
        //   f = 34/3 + 2/3 = 12；FᵀRF = 20/9 − 16/9 + 5/9 = 1；Q = 2；e = 1
        //   RF = [12/9, −3/9]；A = [2/3, −1/6]；m = [12, 1/2]
        //   C = R − A Aᵀ Q = [[20/9 − 8/9, −8/9 + 2/9], [·, 5/9 − 1/18]] = [[4/3, −2/3], [−2/3, 1/2]]
        let step2 = DiscountDLM.step(&state, spec: spec, observation: observation(13, regressors: [1]), mask: .all, processNoiseMultiplier: 1)
        let e2 = try #require(step2.innovation)
        #expect(isApproximatelyEqual(step2.forecastMean, 12, tolerance: tolerance))
        #expect(isApproximatelyEqual(step2.forecastScale, 2, tolerance: tolerance))
        #expect(isApproximatelyEqual(e2, 1, tolerance: tolerance))
        #expect(isApproximatelyEqual(state.mean[0], 12, tolerance: tolerance))
        #expect(isApproximatelyEqual(state.mean[1], 0.5, tolerance: tolerance))
        #expect(isApproximatelyEqual(state.covariance[0], 4.0 / 3, tolerance: tolerance))
        #expect(isApproximatelyEqual(state.covariance[1], -2.0 / 3, tolerance: tolerance))
        #expect(isApproximatelyEqual(state.covariance[2], -2.0 / 3, tolerance: tolerance))
        #expect(isApproximatelyEqual(state.covariance[3], 0.5, tolerance: tolerance))
        #expect(isApproximatelyEqual(state.degreesOfFreedom, 1e12 + 2, tolerance: tolerance))
    }

    @Test("未知观测方差的两步递推与 West & Harrison 4.6 手算一致，含 Student-t 对数预测密度，C 为观测尺度")
    func matchesWestHarrisonUnknownVarianceRecursion() throws {
        // level only，δ = 1，ν = ∞，不裁剪；m₀ = 0，C₀ = 1，n₀ = 2，S₀ = 1（d₀ = n₀S₀ = 2）
        let spec = kalmanSpec([.level(discount: 1)])
        var state = DLMState(prior: [0], covariance: [1], degreesOfFreedom: 2, scale: 1)
        let tolerance = 1e-12
        // 第 1 步 y = 2：R = 1，f = 0，Q = R + S = 2，e = 2，z² = 2，A = 1/2
        //   m = 1；C_pre = R − A²Q = 1/2；n = 3；d = 2 + S·z² = 4；S = 4/3；C = C_pre·(S_new/S_old) = 2/3（R-3-8：观测尺度）
        //   ln p(2 | 0, 2, n = 2) = lnΓ(3/2) − lnΓ(1) − ½ ln(2π·2) − (3/2) ln(1 + 4/4) = −2.426015131959809
        let step1 = DiscountDLM.step(&state, spec: spec, observation: observation(2), mask: .all, processNoiseMultiplier: 1)
        let density1 = try #require(step1.logPredictiveDensity)
        #expect(isApproximatelyEqual(step1.forecastMean, 0, tolerance: tolerance))
        #expect(isApproximatelyEqual(step1.forecastScale, 2, tolerance: tolerance))
        #expect(step1.forecastDF == 2)
        #expect(isApproximatelyEqual(state.mean[0], 1, tolerance: tolerance))
        #expect(isApproximatelyEqual(state.covariance[0], 2.0 / 3, tolerance: tolerance))
        #expect(isApproximatelyEqual(state.degreesOfFreedom, 3, tolerance: tolerance))
        #expect(isApproximatelyEqual(state.scale, 4.0 / 3, tolerance: tolerance))
        #expect(isApproximatelyEqual(density1, -2.426015131959809, tolerance: 1e-9))   // 不同 libm 的 lgamma 末位可差 1e-15
        // 审查发现 5 / R-3-8：DLMStep.levelVariance 也是观测尺度（未缩放会是 C_pre = 1/2）
        #expect(isApproximatelyEqual(step1.levelVariance, 2.0 / 3, tolerance: tolerance))
        // 第 2 步 y = 2：R = 2/3，f = 1，Q = 2/3 + 4/3 = 2，e = 1，z² = 1/2，A = 1/3
        //   m = 4/3；C_pre = 2/3 − 2/9 = 4/9；n = 4；d = 4 + (4/3)(1/2) = 14/3；S = 7/6；C = (4/9)·(7/6)/(4/3) = 7/18
        //   ln p(2 | 1, 2, n = 3) = −1.655763799557999
        let step2 = DiscountDLM.step(&state, spec: spec, observation: observation(2), mask: .all, processNoiseMultiplier: 1)
        let density2 = try #require(step2.logPredictiveDensity)
        #expect(isApproximatelyEqual(step2.forecastMean, 1, tolerance: tolerance))
        #expect(isApproximatelyEqual(step2.forecastScale, 2, tolerance: tolerance))
        #expect(step2.forecastDF == 3)
        #expect(isApproximatelyEqual(state.mean[0], 4.0 / 3, tolerance: tolerance))
        #expect(isApproximatelyEqual(state.covariance[0], 7.0 / 18, tolerance: tolerance))
        #expect(isApproximatelyEqual(state.degreesOfFreedom, 4, tolerance: tolerance))
        #expect(isApproximatelyEqual(state.scale, 7.0 / 6, tolerance: tolerance))
        #expect(isApproximatelyEqual(density2, -1.655763799557999, tolerance: 1e-9))
        // 审查发现 5 / R-3-8：未缩放会是 C_pre = 4/9
        #expect(isApproximatelyEqual(step2.levelVariance, 7.0 / 18, tolerance: tolerance))
    }

    @Test("稳健更新：标准化残差裁剪到 3，w = 5/13，均值与方差更新都用裁剪残差，后验比高斯更新拉得少")
    func robustUpdateDownweightsOutlier() throws {
        // level only，δ = 1（R = C = 1），S = 1，n = 10；f = 0，Q = 2；观测 y = 10√2 即 e/√Q = 10
        // 规格 5.1：ν = 4，裁剪 ±3，δ_v = 0.98
        let robust = DLMSpec(blocks: [.level(discount: 1)], varianceDiscount: 0.98, robustDF: 4, residualClip: 3)
        let gaussian = DLMSpec(blocks: [.level(discount: 1)], varianceDiscount: 0.98, robustDF: .infinity, residualClip: .infinity)
        let y = 10 * 2.0.squareRoot()
        var robustState = DLMState(prior: [0], covariance: [1], degreesOfFreedom: 10, scale: 1)
        var gaussianState = robustState
        let robustStep = DiscountDLM.step(&robustState, spec: robust, observation: observation(y), mask: .all, processNoiseMultiplier: 1)
        let gaussianStep = DiscountDLM.step(&gaussianState, spec: gaussian, observation: observation(y), mask: .all, processNoiseMultiplier: 1)
        let robustZ = try #require(robustStep.standardizedInnovation)
        let gaussianZ = try #require(gaussianStep.standardizedInnovation)
        let robustInnovation = try #require(robustStep.innovation)
        // 未裁剪 z = 10；裁剪后 z = 3；w = (4 + 1)/(4 + 9) = 5/13
        #expect(robustZ == 3)
        #expect(isApproximatelyEqual(gaussianZ, 10, tolerance: 1e-12))
        #expect(isApproximatelyEqual(robustStep.robustWeight, 5.0 / 13, tolerance: 1e-12))
        #expect(gaussianStep.robustWeight == 1)
        // 创新残差本身不裁剪
        #expect(isApproximatelyEqual(robustInnovation, y, tolerance: 1e-12))
        // 高斯（不裁剪）：A = R/(R + V) = 1/2，m = A·e = 5√2 = 7.071067811865476
        // 稳健（R-3-9）：V′ = 1/w = 13/5，Q′ = R + V′ = 3.6，A = R/Q′ = 1/3.6；
        //   均值用裁剪残差 e_c = clip(z)·√Q = 3·√2 = 4.242640687119285，m = A·e_c = 3√2/3.6 = 1.178511301977579
        //   （若用原始 e = 10√2：m = 10√2/3.6 = 3.928371006591931，影响随 z 线性回升，不再有界）
        #expect(isApproximatelyEqual(gaussianState.mean[0], 7.071067811865476, tolerance: 1e-12))
        #expect(isApproximatelyEqual(robustState.mean[0], 1.178511301977579, tolerance: 1e-12))
        // 方差更新（R-3-2）：d′ = 0.98·10·1 + 1·3² = 18.8，n′ = 10.8，S′ = 1.740740740740741
        // 若用未裁剪的 e²/Q = 100，S′ 会是 109.8/10.8 = 10.17
        #expect(isApproximatelyEqual(robustState.degreesOfFreedom, 10.8, tolerance: 1e-12))
        #expect(isApproximatelyEqual(robustState.scale, 1.740740740740741, tolerance: 1e-12))
        // Joseph 形式再按 S′/S 缩放（与 e 无关，不受 R-3-9 影响）：
        //   C_pre = (1 − 1/3.6)²·1 + (1/3.6)²·2.6 = 0.722222222222222；C = C_pre·1.7407… = 1.257201646090535
        #expect(isApproximatelyEqual(robustState.covariance[0], 1.257201646090535, tolerance: 1e-12))
        // 审查发现 5 / R-3-8：levelVariance 与状态里的 C[0,0] 逐位相同（都是观测尺度）
        #expect(robustStep.levelVariance == robustState.covariance[0])
        // 对数预测密度用未裁剪的 e 与原始 Q（模型诊断），两种参数下 f、Q、n 相同，故逐位相等
        let robustDensity = try #require(robustStep.logPredictiveDensity)
        let gaussianDensity = try #require(gaussianStep.logPredictiveDensity)
        #expect(robustDensity == gaussianDensity)
    }

    @Test("R-3-9 有界影响：同一先验下 z = 10 与 z = 100 的更新后状态逐位相等，诊断量仍用原始残差；regressionOnly 同理")
    func robustUpdateHasBoundedInfluence() throws {
        // level only，δ = 1，S = 1，n = 10：R = 1，f = 0，Q = 2。y = 10√2（z = 10）与 y = 100√2（z = 100）都裁到 z = 3，
        // 裁剪残差 e_c = 3·√Q 逐位相同，w 相同 → A、m、C、n、S 全部逐位相同；若均值用原始 e，m 会相差 10 倍。
        let spec = DLMSpec(blocks: [.level(discount: 1)], varianceDiscount: 0.98, robustDF: 4, residualClip: 3)
        let prior = DLMState(prior: [0], covariance: [1], degreesOfFreedom: 10, scale: 1)
        var ten = prior
        var hundred = prior
        let tenStep = DiscountDLM.step(&ten, spec: spec, observation: observation(10 * 2.0.squareRoot()), mask: .all, processNoiseMultiplier: 1)
        let hundredStep = DiscountDLM.step(&hundred, spec: spec, observation: observation(100 * 2.0.squareRoot()), mask: .all, processNoiseMultiplier: 1)
        #expect(ten.mean[0] == hundred.mean[0])
        #expect(ten == hundred)
        #expect(tenStep.standardizedInnovation == 3)
        #expect(hundredStep.standardizedInnovation == 3)
        #expect(tenStep.robustWeight == hundredStep.robustWeight)
        #expect(tenStep.level == hundredStep.level)
        // 诊断量用原始 e：创新差 90√2，对数预测密度随 |e| 单调下降
        let tenInnovation = try #require(tenStep.innovation)
        let hundredInnovation = try #require(hundredStep.innovation)
        #expect(isApproximatelyEqual(hundredInnovation - tenInnovation, 90 * 2.0.squareRoot(), tolerance: 1e-12))
        let tenDensity = try #require(tenStep.logPredictiveDensity)
        let hundredDensity = try #require(hundredStep.logPredictiveDensity)
        #expect(hundredDensity < tenDensity)
        // 裁剪边界连续：y = 3√2（z ≈ 3，落在裁剪点上）的更新量与 z = 10 的只差舍入，影响函数在 3 处封顶而非跳变
        var boundary = prior
        _ = DiscountDLM.step(&boundary, spec: spec, observation: observation(3 * 2.0.squareRoot()), mask: .all, processNoiseMultiplier: 1)
        #expect(isApproximatelyEqual(boundary.mean[0], ten.mean[0], tolerance: 1e-12))
        // regressionOnly 的回归块同样有界：level(0.97) + regression(1, 0.995)，f = 3.955，Q = 0.426206…，
        // y = f + 10√Q 与 y = f + 100√Q 都裁到 z = 3 → β 与整个状态逐位相同
        let partialSpec = makeSpec([.level(discount: 0.97), .regression(count: 1, discount: 0.995)])
        let partialPrior = DLMState(prior: [4.0, -0.03], covariance: [0.36, 0.01, 0.01, 0.0009], degreesOfFreedom: 10, scale: 0.0225)
        let forecast = DiscountDLM.forecast(partialPrior, spec: partialSpec, observation: observation(nil, regressors: [1.5]))
        var partialTen = partialPrior
        var partialHundred = partialPrior
        _ = DiscountDLM.step(&partialTen, spec: partialSpec,
                             observation: observation(forecast.mean + 10 * forecast.scale.squareRoot(), regressors: [1.5]),
                             mask: .regressionOnly, processNoiseMultiplier: 1)
        _ = DiscountDLM.step(&partialHundred, spec: partialSpec,
                             observation: observation(forecast.mean + 100 * forecast.scale.squareRoot(), regressors: [1.5]),
                             mask: .regressionOnly, processNoiseMultiplier: 1)
        #expect(partialTen.mean[1] == partialHundred.mean[1])
        #expect(partialTen == partialHundred)
        #expect(partialTen.mean[1] != partialPrior.mean[1])   // 确实更新了 β，不是两边都没动
    }

    @Test("观测噪声倍数进入 Q、增益与方差更新：×4 时增益减小、S 的增量按 e²/Q 缩小")
    func noiseMultiplierEntersGainAndVarianceUpdate() throws {
        // 高斯（ν = ∞、不裁剪），level only，δ = 1：R = C = 1，S = 1，n = 10，δ_v = 0.98，y = 3
        // ×4：Q = 1 + 4 = 5，A = 1/5，m = 0.6，z² = 9/5 = 1.8，n′ = 10.8，d′ = 9.8 + 1.8 = 11.6，S′ = 1.074074074074074
        //     C_pre = (1 − 1/5)²·1 + (1/5)²·4 = 0.8，C = 0.8·S′ = 0.859259259259259
        // ×1：Q = 2，A = 1/2，m = 1.5，z² = 4.5，d′ = 14.3，S′ = 1.324074074074074，C = 0.5·S′ = 0.662037037037037
        let spec = DLMSpec(blocks: [.level(discount: 1)], varianceDiscount: 0.98, robustDF: .infinity, residualClip: .infinity)
        var inflated = DLMState(prior: [0], covariance: [1], degreesOfFreedom: 10, scale: 1)
        var plain = inflated
        let inflatedStep = DiscountDLM.step(&inflated, spec: spec, observation: observation(3, noise: 4), mask: .all, processNoiseMultiplier: 1)
        let plainStep = DiscountDLM.step(&plain, spec: spec, observation: observation(3, noise: 1), mask: .all, processNoiseMultiplier: 1)
        let inflatedZ = try #require(inflatedStep.standardizedInnovation)
        let plainZ = try #require(plainStep.standardizedInnovation)
        #expect(isApproximatelyEqual(inflatedStep.forecastScale, 5, tolerance: 1e-12))
        #expect(isApproximatelyEqual(plainStep.forecastScale, 2, tolerance: 1e-12))
        #expect(isApproximatelyEqual(inflatedZ * inflatedZ, 1.8, tolerance: 1e-12))
        #expect(isApproximatelyEqual(plainZ * plainZ, 4.5, tolerance: 1e-12))
        #expect(isApproximatelyEqual(inflated.mean[0], 0.6, tolerance: 1e-12))
        #expect(isApproximatelyEqual(plain.mean[0], 1.5, tolerance: 1e-12))
        #expect(isApproximatelyEqual(inflated.scale, 1.074074074074074, tolerance: 1e-12))
        #expect(isApproximatelyEqual(plain.scale, 1.324074074074074, tolerance: 1e-12))
        #expect(isApproximatelyEqual(inflated.covariance[0], 0.859259259259259, tolerance: 1e-12))
        #expect(isApproximatelyEqual(plain.covariance[0], 0.662037037037037, tolerance: 1e-12))
        // 两条路径的 n 相同：n′ 与倍数无关
        #expect(inflated.degreesOfFreedom == plain.degreesOfFreedom)
    }

    @Test("regressionOnly 掩码：只更新回归块，水平分量的均值与方差与先验逐位相等，跨块协方差 = R_0β·(1 − F_β·K_β)（R4-5-2），n、S 不变")
    func regressionOnlyMaskFreezesLevel() throws {
        let spec = makeSpec([.level(discount: 0.97), .regression(count: 1, discount: 0.995)])
        let initial = DLMState(prior: [4.0, -0.03], covariance: [0.36, 0.01, 0.01, 0.0009], degreesOfFreedom: 10, scale: 0.0225)
        // 参照：同一先验走缺失路径，得到折扣先验 (a, R)
        var prior = initial
        _ = DiscountDLM.step(&prior, spec: spec, observation: observation(nil, regressors: [1.5]), mask: .all, processNoiseMultiplier: 1)
        var partial = initial
        let step = DiscountDLM.step(&partial, spec: spec, observation: observation(3.5, regressors: [1.5]), mask: .regressionOnly, processNoiseMultiplier: 1)
        // 水平分量逐位等于先验
        #expect(partial.mean[0] == prior.mean[0])
        #expect(partial.covariance[0] == prior.covariance[0])
        #expect(step.level == prior.mean[0])
        #expect(step.levelVariance == prior.covariance[0])
        // n、S 不变（R-3-3）
        #expect(partial.degreesOfFreedom == initial.degreesOfFreedom)
        #expect(partial.scale == initial.scale)
        // 诊断量照常：f = 4 − 0.03·1.5 = 3.955，e = −0.455，d = y − a[0] = −0.5
        let innovation = try #require(step.innovation)
        let deviation = try #require(step.deviationFromLevel)
        #expect(isApproximatelyEqual(innovation, -0.455, tolerance: 1e-12))
        #expect(isApproximatelyEqual(deviation, -0.5, tolerance: 1e-12))
        // 回归块按子模型更新（手算，R-3-4：y′ − F_rᵀa_r = e）：
        //   R_ββ = 0.0009/0.995 = 0.000904522613065；F_β = 1.5
        //   全模型 Q = 0.426206019175544，z = e/√Q = −0.696949975633885，w = 5/(4 + z²) = 1.114643473612268
        //   V′ = 0.0225/w；Q_β = 1.5²·R_ββ + V′；A_β = 1.5·R_ββ/Q_β；β′ = −0.03 + A_β·e = −0.057781675510706
        //   C_ββ = (1 − 1.5·A_β)²·R_ββ + A_β²·V′ = 0.000821679249126
        #expect(isApproximatelyEqual(step.forecastScale, 0.426206019175544, tolerance: 1e-12))
        #expect(isApproximatelyEqual(step.robustWeight, 1.114643473612268, tolerance: 1e-12))
        #expect(isApproximatelyEqual(partial.mean[1], -0.057781675510706, tolerance: 1e-12))
        #expect(isApproximatelyEqual(partial.covariance[3], 0.000821679249126, tolerance: 1e-12))
        #expect(partial.covariance[3] < prior.covariance[3])
        // 跨块（R4-5-2，限制增益的全矩阵 Joseph 形式）：C′_0β = R_0β − (R_0β·F_β)·K_β，K_β = A_β = 0.061058627496058
        //   R_0β = 0.01/√(0.97·0.995) = 0.010178940892530，C′_0β = 0.009246672652138；两侧逐位相同。
        //   2.7.0 把它留在先验值 R_0β：C_ββ 收缩而 C_0β 不变，长串部分更新后协方差失去正定性（`RegressionOnlyJosephTests`）。
        #expect(isApproximatelyEqual(prior.covariance[1], 0.010178940892530, tolerance: 1e-12))
        #expect(isApproximatelyEqual(partial.covariance[1], 0.009246672652138, tolerance: 1e-12))
        #expect(partial.covariance[1] == partial.covariance[2])
    }

    @Test("regressionOnly 有 Fourier 块时：y′ 减掉水平与 Fourier 的贡献，β 的更新与只有回归块的等价子模型一致")
    func regressionOnlySubtractsAllNonRegressionBlocks() throws {
        // R-3-4：y′ = y − Σ_{非回归块} F_bᵀa_b。level + regression(1) + fourier(1, period 4)，δ 全为 1（G 的旋转仍生效）。
        // m = [4, −0.03, 0.2, 0]，Fourier 一步旋转 π/2 后 a_fourier = [0, −0.2]，F_fourier = [1, 0] → 贡献 0
        // 但 level 贡献 4；e = y − (4 − 0.03·1.5 + 0) = 3.5 − 3.955 = −0.455。
        // 若实现只减 a[level]（原控制者写法）仍得 −0.455；换成 m = [4, −0.03, 0, 0.2] 则 a_fourier = [0.2, 0]，贡献 0.2，e = −0.655。
        let spec = DLMSpec(blocks: [.level(discount: 1), .regression(count: 1, discount: 1), .fourier(harmonics: 1, period: 4, discount: 1)],
                           varianceDiscount: 0.98, robustDF: 4, residualClip: 3)
        var state = DLMState(prior: [4, -0.03, 0, 0.2], covariance: diagonal([0.36, 0.0009, 0.01, 0.01]), degreesOfFreedom: 10, scale: 0.0225)
        let step = DiscountDLM.step(&state, spec: spec, observation: observation(3.5, regressors: [1.5]), mask: .regressionOnly, processNoiseMultiplier: 1)
        let innovation = try #require(step.innovation)
        #expect(isApproximatelyEqual(step.forecastMean, 4.155, tolerance: 1e-12))
        #expect(isApproximatelyEqual(innovation, -0.655, tolerance: 1e-12))
        // 等价子模型：只有回归块，先验 β ~ (−0.03, 0.0009)，观测 y′ = 3.5 − 4 − 0.2 = −0.7，权重用全模型的 z
        // 全模型 Q = 0.36 + 2.25·0.0009 + 0.01 + 0.0225 = 0.394525；z = −0.655/√Q；w = 5/(4 + z²)
        let fullQ = 0.36 + 2.25 * 0.0009 + 0.01 + 0.0225
        #expect(isApproximatelyEqual(step.forecastScale, fullQ, tolerance: 1e-12))
        let z = -0.655 / fullQ.squareRoot()
        let w = 5 / (4 + z * z)
        let robustV = 0.0225 / w
        let qBeta = 2.25 * 0.0009 + robustV
        let aBeta = 1.5 * 0.0009 / qBeta
        let expectedBeta = -0.03 + aBeta * (-0.655)
        let expectedCBeta = (1 - 1.5 * aBeta) * (1 - 1.5 * aBeta) * 0.0009 + aBeta * aBeta * robustV
        #expect(isApproximatelyEqual(step.robustWeight, w, tolerance: 1e-12))
        #expect(isApproximatelyEqual(state.mean[1], expectedBeta, tolerance: 1e-12))
        #expect(isApproximatelyEqual(state.covariance[1 * 4 + 1], expectedCBeta, tolerance: 1e-12))
        // 水平与 Fourier 分量等于折扣先验（δ = 1 → 协方差不变，均值按 G 旋转）
        #expect(state.mean[0] == 4)
        #expect(isApproximatelyEqual(state.mean[2], 0.2, tolerance: 1e-12))
        #expect(isApproximatelyEqual(state.mean[3], 0, tolerance: 1e-12))
        #expect(state.covariance[0] == 0.36)
        #expect(state.covariance[2 * 4 + 2] == 0.01)
    }

    @Test("none 掩码等同缺失：状态与输出都与缺失日逐位相同，但折扣仍然发生")
    func noneMaskEqualsMissing() {
        let spec = makeSpec([.level(discount: 0.97), .regression(count: 1, discount: 0.995)])
        let initial = DLMState(prior: [4.0, -0.03], covariance: [0.36, 0.01, 0.01, 0.0009], degreesOfFreedom: 10, scale: 0.0225)
        var missing = initial
        let missingStep = DiscountDLM.step(&missing, spec: spec, observation: observation(nil, regressors: [1.5]), mask: .all, processNoiseMultiplier: 1)
        var skipped = initial
        let skippedStep = DiscountDLM.step(&skipped, spec: spec, observation: observation(3.5, regressors: [1.5]), mask: UpdateMask.none, processNoiseMultiplier: 1)
        #expect(skipped == missing)
        #expect(skippedStep == missingStep)
        #expect(skippedStep.innovation == nil)
        #expect(skippedStep.deviationFromLevel == nil)
        #expect(skippedStep.logPredictiveDensity == nil)
        #expect(skipped != initial)
    }

    @Test("没有回归块时 regressionOnly 不改动状态（等同折扣先验），但观测存在故诊断量照常输出")
    func regressionOnlyWithoutRegressionBlockKeepsPrior() throws {
        // 行为特征：level + indicator（步数量纲）
        let spec = makeSpec([.level(discount: 0.97), .indicator(discount: 0.99)])
        let initial = DLMState(prior: [8000, 500], covariance: [1e6, 0, 0, 1e4], degreesOfFreedom: 10, scale: 4e6)
        var prior = initial
        _ = DiscountDLM.step(&prior, spec: spec, observation: observation(nil, indicator: 1), mask: .all, processNoiseMultiplier: 1)
        var partial = initial
        let step = DiscountDLM.step(&partial, spec: spec, observation: observation(9000, indicator: 1), mask: .regressionOnly, processNoiseMultiplier: 1)
        #expect(partial == prior)
        let innovation = try #require(step.innovation)
        let deviation = try #require(step.deviationFromLevel)
        #expect(isApproximatelyEqual(innovation, 500, tolerance: 1e-9))     // 9000 − (8000 + 500·1)
        #expect(isApproximatelyEqual(deviation, 1000, tolerance: 1e-9))     // 9000 − 8000
        #expect(step.logPredictiveDensity != nil)
    }

    @Test("deviationFromLevel 用更新前的先验水平 a[0]：不减协变量，也不用更新后的水平")
    func deviationUsesPriorLevelOnly() throws {
        // level + regression(1)：m = [10, 1]，x = 2，y = 13 → f = 12，e = 1，d = 13 − 10 = 3
        let spec = kalmanSpec([.level(discount: 1), .regression(count: 1, discount: 1)])
        var state = DLMState(prior: [10, 1], covariance: [1, 0, 0, 1], degreesOfFreedom: 10, scale: 1)
        let step = DiscountDLM.step(&state, spec: spec, observation: observation(13, regressors: [2]), mask: .all, processNoiseMultiplier: 1)
        let innovation = try #require(step.innovation)
        let deviation = try #require(step.deviationFromLevel)
        #expect(isApproximatelyEqual(innovation, 1, tolerance: 1e-12))
        #expect(isApproximatelyEqual(deviation, 3, tolerance: 1e-12))
        #expect(state.mean[0] != 10)   // 更新后的水平已变；d 若用它就不会是 3
        // trend：先验水平 a[0] = level + slope = 10.5，y = 11 → d = 0.5
        let trend = kalmanSpec([.trend(discount: 1)])
        var trendState = DLMState(prior: [10, 0.5], covariance: [1, 0, 0, 1], degreesOfFreedom: 10, scale: 1)
        let trendStep = DiscountDLM.step(&trendState, spec: trend, observation: observation(11), mask: .all, processNoiseMultiplier: 1)
        let trendDeviation = try #require(trendStep.deviationFromLevel)
        #expect(isApproximatelyEqual(trendDeviation, 0.5, tolerance: 1e-12))
    }

    @Test("R4-4-1：processNoiseMultiplier 只加在水平那一格——R₀₀ += (k − 1)·W_level，W_level = R₀₀ − P₀₀；斜率、跨块项与 k = 1 逐位相同")
    func processNoiseMultiplierScalesLevelCellOnly() {
        // 控制者裁定 R4-4-1（2026-09-24，修订阶段 2 的 R-3-1）：规格 5.7「水平项过程噪声 ×10」只作用于水平分量。
        // level(0.97) + regression(1, 0.995)，C = [[1, 0.2], [0.2, 1]]，G = I，P = C，缺失步，k = 10（规格 5.7 硬件更换）
        //   R₀₀ = 1/0.97 + 9·(1/0.97 − 1) = 1.309278350515464（首块只有水平：与 R-3-1 的等效折扣 1/δ′ 数学上相同）
        //   R₀₁ = 0.2/√(0.97·0.995) = 0.203578817850603（R-3-1 会放大成 0.2/√(δ′·0.995) = 0.2294，R4-4-1 不动跨项）
        //   R₁₁ = 1/0.995 = 1.005025125628141，与 k 无关
        #expect(EngineParameters.hardwareChangeProcessNoiseMultiplier == 10)   // 规格 5.7
        let spec = makeSpec([.level(discount: 0.97), .regression(count: 1, discount: 0.995)])
        var boosted = DLMState(prior: [4, 0], covariance: [1, 0.2, 0.2, 1], degreesOfFreedom: 10, scale: 0.0225)
        _ = DiscountDLM.step(&boosted, spec: spec, observation: observation(nil, regressors: [1]), mask: .all,
                             processNoiseMultiplier: EngineParameters.hardwareChangeProcessNoiseMultiplier)
        var plain = DLMState(prior: [4, 0], covariance: [1, 0.2, 0.2, 1], degreesOfFreedom: 10, scale: 0.0225)
        _ = DiscountDLM.step(&plain, spec: spec, observation: observation(nil, regressors: [1]), mask: .all, processNoiseMultiplier: 1)
        #expect(isApproximatelyEqual(boosted.covariance[0], 1.309278350515464, tolerance: 1e-12))
        #expect(boosted.covariance[1] == plain.covariance[1])
        #expect(boosted.covariance[2] == plain.covariance[2])
        #expect(boosted.covariance[3] == plain.covariance[3])
        #expect(isApproximatelyEqual(plain.covariance[0], 1.030927835051547, tolerance: 1e-12))
        #expect(isApproximatelyEqual(plain.covariance[1], 0.203578817850603, tolerance: 1e-12))
        #expect(isApproximatelyEqual(plain.covariance[3], 1.005025125628141, tolerance: 1e-12))
        // δ = 1 没有过程噪声（W_level = R₀₀ − P₀₀ = 0），放大 10 倍仍为零：C 不变
        let noNoise = kalmanSpec([.level(discount: 1)])
        var fixed = DLMState(prior: [4], covariance: [1], degreesOfFreedom: 10, scale: 1)
        _ = DiscountDLM.step(&fixed, spec: noNoise, observation: observation(nil), mask: .all, processNoiseMultiplier: 10)
        #expect(fixed.covariance[0] == 1)
        // 首块是 2 维 trend（睡眠 RHR）：只有水平那一格变，斜率方差与水平—斜率协方差与 k = 1 逐位相同——
        // 这正是 R4-4-1 要的：斜率不再跟着放大去吸收设备阶跃。C = I，P = G C Gᵀ = [[2, 1], [1, 1]]，R = P/0.97：
        //   R₀₀ = 2/0.97 + 9·(2/0.97 − 2) = 2.618556701030928；R₀₁ = R₁₁ = 1/0.97 = 1.030927835051546（R-3-1 是 1/δ′ = 1.3093）
        let trendSpec = makeSpec([.trend(discount: 0.97)])
        var trendBoosted = DLMState(prior: [4, 0], covariance: identity(2), degreesOfFreedom: 10, scale: 4)
        var trendPlain = trendBoosted
        _ = DiscountDLM.step(&trendBoosted, spec: trendSpec, observation: observation(nil), mask: .all, processNoiseMultiplier: 10)
        _ = DiscountDLM.step(&trendPlain, spec: trendSpec, observation: observation(nil), mask: .all, processNoiseMultiplier: 1)
        #expect(isApproximatelyEqual(trendBoosted.covariance[0], 2.618556701030928, tolerance: 1e-12))
        #expect(trendBoosted.covariance[1] == trendPlain.covariance[1])
        #expect(trendBoosted.covariance[2] == trendPlain.covariance[2])
        #expect(trendBoosted.covariance[3] == trendPlain.covariance[3])
        #expect(isApproximatelyEqual(trendPlain.covariance[3], 1.030927835051546, tolerance: 1e-12))
        // 有观测时同样只经 R 生效：k = 10 的一步预测尺度大于 k = 1（Task 6 的硬件更换测试依赖此单调性）
        var observedBoosted = DLMState(prior: [4, 0], covariance: [1, 0.2, 0.2, 1], degreesOfFreedom: 10, scale: 0.0225)
        var observedPlain = observedBoosted
        let boostedStep = DiscountDLM.step(&observedBoosted, spec: spec, observation: observation(4.1, regressors: [1]), mask: .all, processNoiseMultiplier: 10)
        let plainStep = DiscountDLM.step(&observedPlain, spec: spec, observation: observation(4.1, regressors: [1]), mask: .all, processNoiseMultiplier: 1)
        #expect(boostedStep.forecastScale > plainStep.forecastScale)
        // 审查发现 2：精确值 Q = FᵀRF + S = R₀₀ + 2R₀₁ + R₁₁ + 0.0225（F = [1, 1]）。
        // 若 V 也被 k 放大（S·k），boosted 的 Q 会多出 9·0.0225 = 0.2025；若跨项也放大（R-3-1），会多出 2·0.0258 = 0.0517。
        #expect(isApproximatelyEqual(boostedStep.forecastScale,
                                     1.309278350515464 + 2 * 0.203578817850603 + 1.005025125628141 + 0.0225,   // 2.721382112597811
                                     tolerance: 1e-12))
        #expect(isApproximatelyEqual(plainStep.forecastScale,
                                     1.030927835051547 + 2 * 0.203578817850603 + 1.005025125628141 + 0.0225,   // 2.465610596380894
                                     tolerance: 1e-12))
    }

    @Test("R4-4-1：k = 1 的折扣先验与 2.5.0（R-3-1 的等效折扣写法，δ′ = δ/(δ + 1·(1 − δ))）逐位相同——平日路径一位不变")
    func unitMultiplierMatchesEquivalentDiscountBitwise() {
        // 2.5.0 的写法：D = diag(1/√δ′ᵢ)，首块 δ′ = δ/(δ + k(1 − δ))，k = 1。δ ∈ [0.5, 1] 时 1 − δ 精确（Sterbenz），
        // δ + (1 − δ) 恰为 1，所以 δ′ = δ 逐位成立；这里按旧式逐项重算、与新实现比 storage 的每一位。
        func legacyPrior(_ state: DLMState, spec: DLMSpec) -> [Double] {
            var factors: [Double] = []
            for (index, block) in spec.blocks.enumerated() {
                let delta = index == 0 ? block.discount / (block.discount + 1 * (1 - block.discount)) : block.discount
                factors.append(contentsOf: repeatElement(1 / delta.squareRoot(), count: block.dimension))
            }
            let dim = spec.stateDimension
            var R = Matrix.sandwich(DiscountDLM.evolutionMatrix(spec: spec), Matrix(rows: dim, cols: dim, storage: state.covariance))
            R.scaleRowsAndColumns(by: factors)
            R.symmetrize()
            return R.storage
        }
        let specs: [DLMSpec] = [
            makeSpec([.level(discount: 0.97)]),
            makeSpec([.level(discount: 0.95), .regression(count: 3, discount: 0.995)]),
            makeSpec([.level(discount: 0.98), .indicator(discount: 0.99)]),
            makeSpec([.trend(discount: 0.97)]),
            nineDimensionalSpec,
        ]
        var generator = SeededGenerator(seed: 41)
        for spec in specs {
            let dim = spec.stateDimension
            // 随机的对称正定 C = A Aᵀ + I
            let a = (0..<(dim * dim)).map { _ in generator.nextGaussian() }
            var covariance = [Double](repeating: 0, count: dim * dim)
            for i in 0..<dim {
                for j in 0..<dim {
                    var sum = i == j ? 1.0 : 0.0
                    for k in 0..<dim { sum += a[i * dim + k] * a[j * dim + k] }
                    covariance[i * dim + j] = sum
                }
            }
            let state = DLMState(prior: (0..<dim).map(Double.init), covariance: covariance, degreesOfFreedom: 10, scale: 1)
            let (_, R) = DiscountDLM.discountedPrior(state, spec: spec, processNoiseMultiplier: 1)
            #expect(R.storage == legacyPrior(state, spec: spec), "\(spec.blocks)")
        }
    }

    @Test("无变化的高斯序列上标准化创新均值≈0、SD≈1，S 从 4 倍错误初值收敛，n → 1/(1−δ_v) = 50，C 为观测尺度")
    func standardizedInnovationsAreStandardOnStationaryGaussian() throws {
        // 规格 13「Student-t 残差在无变化时近似标准分布」。lnRMSSD 量纲：真值 4.0，σ = 0.15（规格 5.6 观测噪声初值）
        // 生产参数：δ_level 0.97，δ_v 0.98，ν 4，裁剪 3（规格 5.1，经 EngineParameters.FeatureModel）
        let levelDiscount = EngineParameters.FeatureModel.levelDiscount
        let spec = makeSpec([.level(discount: levelDiscount)])
        let sigma = try #require(EngineParameters.FeatureModel.specifiedObservationNoiseSD[.lnRMSSD])
        // 先验 SD 0.60（规格 5.6），S 故意错 4 倍
        let priorSD = EngineParameters.FeatureModel.lnRMSSDPriorSDUnder45
        var state = DLMState(prior: [4.0], covariance: [priorSD * priorSD], degreesOfFreedom: 10, scale: 4 * sigma * sigma)
        var generator = SeededGenerator(seed: 20_260_914)
        let burnIn = 200
        let sampleCount = 1500
        var standardized: [Double] = []
        var scales: [Double] = []
        var varianceRatios: [Double] = []
        for t in 0..<(burnIn + sampleCount) {
            let y = 4.0 + sigma * generator.nextGaussian()
            let step = DiscountDLM.step(&state, spec: spec, observation: observation(y), mask: .all, processNoiseMultiplier: 1)
            if t >= burnIn {
                standardized.append(try #require(step.standardizedInnovation))
            }
            if t >= burnIn + sampleCount - 1000 {
                scales.append(state.scale)
                varianceRatios.append(step.levelVariance / state.scale)
            }
        }
        let mean = try #require(DeterministicStats.mean(standardized))
        let sd = try #require(DeterministicStats.sampleSD(standardized))
        let meanScale = try #require(DeterministicStats.mean(scales))
        let meanRatio = try #require(DeterministicStats.mean(varianceRatios))
        // 容差：1500 个近似独立样本，均值的标准误 ≈ 1/√1500 ≈ 0.026，0.1 约为 4 倍标准误；
        // SD 的标准误 ≈ 1/√3000 ≈ 0.018，t(50) 的 SD ≈ 1.01，[0.9, 1.1] 约为 5 倍标准误。
        #expect(abs(mean) <= 0.1)
        #expect(sd >= 0.9 && sd <= 1.1)
        // S 的有效样本量 ≈ 1/(1−δ_v) = 50，单点相对 SD ≈ √(2/50) ≈ 0.2；取最后 1000 天均值后 ≈ 0.05，±25% 约为 5 倍。
        // 初值 4σ² 若不学习会停在 0.09，远在区间外。
        #expect(meanScale >= 0.75 * sigma * sigma && meanScale <= 1.25 * sigma * sigma)
        // n 的不动点 1/(1 − 0.98) = 50；1700 步后 0.98¹⁷⁰⁰ ≈ 1e-15
        #expect(isApproximatelyEqual(state.degreesOfFreedom, 50, tolerance: 1e-9))
        // R-3-8：C 是观测尺度。局部水平模型稳态 C/S = 1 − δ = 0.03（推导：C = R·V/(R + V)，R = C/δ）；
        // 典型残差的稳健权重 w ≈ 1.1 把有效观测方差压到 S/w，实测 1000 天均值 ≈ 0.0285（11 个种子都在 [0.0284, 0.0287]），
        // 取 [0.024, 0.036] 留 ±20%。若存的是未乘 S 的 C*，比值会是 0.03/S ≈ 1.33，远在区间外。
        #expect(meanRatio >= 0.024 && meanRatio <= 0.036)
    }

    // MARK: - 数值稳定性、纯函数性、确定性、编解码

    @Test("9 维全模型跑 120 步（含缺失、离群、噪声倍数、部分更新、过程噪声放大、n₀ = 1）：协方差逐位对称、对角非负、Q 与 S 为正且有限")
    func covarianceStaysSymmetricAndPositive() {
        let spec = nineDimensionalSpec
        #expect(spec.stateDimension == 9)
        // R-4-2：initialDegreesOfFreedom = 1 是最不稳的起点（Cauchy 型预测分布），用它做压力测试
        var state = nineDimensionalPrior(degreesOfFreedom: 1)
        var generator = SeededGenerator(seed: 7)
        for t in 0..<120 {
            let regressors = [generator.nextGaussian(), generator.nextGaussian(), 0.5 * generator.nextGaussian()]
            let noise = generator.nextGaussian()
            let outlier = t % 30 == 0 ? 8.0 : 0.0                       // 每 30 天一个 +8 bpm 的离群点
            let value: Double? = t % 9 == 4 ? nil : 50 + 2.0 * noise + outlier
            let mask: UpdateMask = t % 7 == 3 ? .regressionOnly : .all
            let step = DiscountDLM.step(&state, spec: spec,
                                        observation: observation(value, regressors: regressors, noise: t % 11 == 0 ? 4 : 1),
                                        mask: mask,
                                        processNoiseMultiplier: t < EngineParameters.hardwareChangeDurationDays
                                            ? EngineParameters.hardwareChangeProcessNoiseMultiplier : 1)   // 规格 5.7 硬件更换的前 14 天
            #expect(step.forecastScale > 0 && step.forecastScale.isFinite)
            #expect(state.scale > 0 && state.scale.isFinite)
            let allFinite = state.mean.allSatisfy { $0.isFinite }
            #expect(allFinite)
            var symmetric = true
            var nonNegativeDiagonal = true
            for i in 0..<9 {
                let covariance: [Double] = state.covariance
                if !(covariance[i * 9 + i] >= 0) { nonNegativeDiagonal = false }
                for j in 0..<9 where covariance[i * 9 + j] != covariance[j * 9 + i] {
                    symmetric = false
                }
            }
            #expect(symmetric)
            #expect(nonNegativeDiagonal)
        }
    }

    @Test("forecast 不改状态，且与 step（k = 1）的 forecastMean / forecastScale / forecastDF 逐位相同；观测噪声倍数进入 Q")
    func forecastIsPureAndMatchesStep() {
        let spec = makeSpec([.level(discount: 0.97), .regression(count: 1, discount: 0.995)])
        let state = DLMState(prior: [4.0, -0.03], covariance: [0.36, 0.01, 0.01, 0.0009], degreesOfFreedom: 10, scale: 0.0225)
        let inflated = observation(3.8, regressors: [1.5], noise: 4)
        let forecast = DiscountDLM.forecast(state, spec: spec, observation: inflated)
        var stepped = state
        let step = DiscountDLM.step(&stepped, spec: spec, observation: inflated, mask: .all, processNoiseMultiplier: 1)
        #expect(forecast.mean == step.forecastMean)
        #expect(forecast.scale == step.forecastScale)
        #expect(forecast.df == step.forecastDF)
        #expect(stepped != state)   // step 改了状态；forecast 的 state 是 let，编译期保证不改
        // 规格 5.6/5.7：噪声倍数 ×4 时 Q 比 ×1 大 3·S
        let plain = DiscountDLM.forecast(state, spec: spec, observation: observation(3.8, regressors: [1.5], noise: 1))
        #expect(isApproximatelyEqual(forecast.scale - plain.scale, 3 * 0.0225, tolerance: 1e-12))
        #expect(forecast.mean == plain.mean)
        // 预测与掩码无关（R-3-6）：三种掩码下 step 的预测量逐位相同
        for mask in [UpdateMask.all, UpdateMask.regressionOnly, UpdateMask.none] {
            var copy = state
            let masked = DiscountDLM.step(&copy, spec: spec, observation: inflated, mask: mask, processNoiseMultiplier: 1)
            #expect(masked.forecastMean == forecast.mean)
            #expect(masked.forecastScale == forecast.scale)
            #expect(masked.forecastDF == forecast.df)
        }
    }

    @Test("同一观测序列两次重放：状态与每步输出逐位相同")
    func replayIsBitwiseDeterministic() {
        let spec = nineDimensionalSpec
        var generator = SeededGenerator(seed: 42)
        var sequence: [(observation: DLMObservation, mask: UpdateMask, processNoise: Double)] = []
        for t in 0..<200 {
            let noise = generator.nextGaussian()
            let regressors = [generator.nextGaussian(), generator.nextGaussian(), generator.nextGaussian()]
            let value: Double? = t % 13 == 5 ? nil : 50 + 2.0 * noise
            let mask: UpdateMask = t % 11 == 2 ? .regressionOnly : (t % 23 == 7 ? UpdateMask.none : .all)
            sequence.append((observation(value, regressors: regressors, noise: t % 17 == 0 ? 4 : 1), mask, t < 14 ? 10 : 1))
        }
        func replay() -> (state: DLMState, steps: [DLMStep]) {
            var state = nineDimensionalPrior(degreesOfFreedom: 10)
            var steps: [DLMStep] = []
            for item in sequence {
                steps.append(DiscountDLM.step(&state, spec: spec, observation: item.observation, mask: item.mask, processNoiseMultiplier: item.processNoise))
            }
            return (state, steps)
        }
        let first = replay()
        let second = replay()
        #expect(first.state == second.state)
        #expect(first.steps == second.steps)
        #expect(first.steps.count == 200)
        #expect(first.state != nineDimensionalPrior(degreesOfFreedom: 10))
    }

    @Test("Codable 往返：DLMSpec（五种块）、DLMState、UpdateMask 编解码后相等")
    func codableRoundTrip() throws {
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        // 9 维生理布局（trend、regression、fourier）与行为布局（level、indicator）合起来覆盖五种块
        let physiological = nineDimensionalSpec
        let behavioral = makeSpec([.level(discount: 0.97), .indicator(discount: 0.99)])
        for spec in [physiological, behavioral] {
            let decoded = try decoder.decode(DLMSpec.self, from: try encoder.encode(spec))
            #expect(decoded == spec)
            #expect(decoded.stateDimension == spec.stateDimension)
        }
        // 跑一步让协方差的非对角项非零、n 与 S 变成非整数，再往返
        var state = nineDimensionalPrior(degreesOfFreedom: 10)
        _ = DiscountDLM.step(&state, spec: physiological, observation: observation(53.1, regressors: [0.4, -0.2, 1.1]), mask: .all, processNoiseMultiplier: 1)
        #expect(state.covariance[0 * 9 + 1] != 0)
        #expect(isApproximatelyEqual(state.degreesOfFreedom, 10.8, tolerance: 1e-12))   // 0.98·10 + 1
        let decodedState = try decoder.decode(DLMState.self, from: try encoder.encode(state))
        #expect(decodedState == state)
        for mask in [UpdateMask.all, UpdateMask.regressionOnly, UpdateMask.none] {
            let decodedMask = try decoder.decode(UpdateMask.self, from: try encoder.encode(mask))
            #expect(decodedMask == mask)
        }
    }
}
