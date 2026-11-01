import Foundation
import Testing
import TestSupport
import VitalsCore
@testable import ModelEngine

/// `.regressionOnly` 部分更新（TRAINING 夜、CUSUM 冻结期）的正定性与对拍（控制者裁定 R4-5-2，ModelEngine 2.8.0）。
///
/// 缺陷（阶段 2 R-3-4 的实现，2.0.0–2.7.0）：只用子块增益把回归子块 C_rr 换成 Joseph 形式的后验，水平块与跨块协方差 C_or 留在先验值。
/// C_rr 收缩而 C_or 不变不是任何增益下的协方差，整个矩阵会失去正定性——回放实验室（`docs/replay-results.md` 第 11.3 节）里
/// 36 / 120 个合成用户的睡眠 RHR DLM 某天起非有限、此后停摆。
///
/// 裁定的修法：全矩阵 Joseph 形式、增益 K 的非回归分量强制为 0。F̃ 只在回归分量上等于 F，K_r = R_rr F_r / q_R，
/// q_R = F_rᵀ R_rr F_r + V′。M = I − K F̃ᵀ 按（非回归 o，回归 r）分块是 blockdiag(I, I − K_r F_rᵀ)，于是
///   C′ = M R Mᵀ + K V′ Kᵀ：
///   C′_rr  = (I − K_r F_rᵀ) R_rr (I − K_r F_rᵀ)ᵀ + K_r V′ K_rᵀ   （与旧实现相同，逐位不变）
///   C′_oo′ = R_oo′                                                 （水平方差与冻结语义不变）
///   C′_oj  = [R_or (I − K_r F_rᵀ)ᵀ]_oj = R_oj − (Σ_{l∈回归} R_ol F_l)·K_j   （新增的跨块项）
/// det M = 1 − F_rᵀK_r = V′/q_R > 0，M 可逆，R 正定 ⇒ M R Mᵀ 正定，再加半正定的 K V′ Kᵀ 仍正定。
@Suite("regressionOnly 部分更新：限制增益的全矩阵 Joseph 形式（R4-5-2）")
struct RegressionOnlyJosephTests {

    // MARK: - 辅助

    /// 生产超参数：观测方差折扣 0.98，ν = 4，裁剪 ±3。
    private func makeSpec(_ blocks: [StateBlock]) -> DLMSpec {
        DLMSpec(blocks: blocks,
                varianceDiscount: EngineParameters.FeatureModel.varianceDiscount,
                robustDF: EngineParameters.FeatureModel.robustDegreesOfFreedom,
                residualClip: EngineParameters.FeatureModel.residualClip)
    }

    /// Cholesky 分解 C = L Lᵀ 的最小主元 d_j = C_jj − Σ_{k<j} L_jk²。任一主元不是正的有限数就停下并返回 nil（分解失败）。
    private func minimumCholeskyPivot(_ flat: [Double], dimension n: Int) -> Double? {
        var lower = [Double](repeating: 0, count: n * n)
        var minimum = Double.infinity
        for j in 0..<n {
            var pivot = flat[j * n + j]
            for k in 0..<j { pivot -= lower[j * n + k] * lower[j * n + k] }
            guard pivot.isFinite, pivot > 0 else { return nil }
            minimum = min(minimum, pivot)
            let diagonal = pivot.squareRoot()
            lower[j * n + j] = diagonal
            for i in (j + 1)..<n {
                var sum = flat[i * n + j]
                for k in 0..<j { sum -= lower[i * n + k] * lower[j * n + k] }
                lower[i * n + j] = sum / diagonal
            }
        }
        return minimum
    }

    /// 随机正定先验：C = D (B Bᵀ/n + 0.2 I) D，B 的元素是标准正态，D = diag(各分量的量级)。各分量之间都有相关。
    private func randomCovariance(scales: [Double], generator: inout SeededGenerator) -> [Double] {
        let n = scales.count
        var b = [Double](repeating: 0, count: n * n)
        for index in b.indices { b[index] = generator.nextGaussian() }
        var flat = [Double](repeating: 0, count: n * n)
        for i in 0..<n {
            for j in 0..<n {
                var sum = 0.0
                for k in 0..<n { sum += b[i * n + k] * b[j * n + k] }
                let correlation = sum / Double(n) + (i == j ? 0.2 : 0)
                flat[i * n + j] = scales[i] * correlation * scales[j]
            }
        }
        return flat
    }

    /// 性质测试的一种布局：块、各分量量级（先验 SD 的数量级）、先验中心、观测噪声 SD。
    private struct Layout {
        let name: String
        let spec: DLMSpec
        let scales: [Double]
        let center: [Double]
        let noiseSD: Double
    }

    /// 生产里有回归块的四种布局（`FeatureModelSpecs`）：睡眠 RHR（男 5 维、女 9 维）、ln rMSSD（男 4 维、女 8 维）。
    private var layouts: [Layout] {
        let regression = StateBlock.regression(count: 3, discount: EngineParameters.FeatureModel.regressionDiscount)
        let fourier = StateBlock.fourier(harmonics: 2, period: 28, discount: EngineParameters.FeatureModel.fourierDiscount)
        let trend = StateBlock.trend(discount: EngineParameters.FeatureModel.trendDiscount)
        let level = StateBlock.level(discount: EngineParameters.FeatureModel.levelDiscount)
        return [
            Layout(name: "睡眠 RHR·女（9 维）", spec: makeSpec([trend, regression, fourier]),
                   scales: [5, 0.09, 1, 1, 0.55, 2, 2, 2, 2], center: [50, 0, 0, 0, 0.55, 0, 0, 0, 0], noiseSD: 2),
            Layout(name: "睡眠 RHR·男（5 维）", spec: makeSpec([trend, regression]),
                   scales: [5, 0.09, 1, 1, 0.55], center: [50, 0, 0, 0, 0.55], noiseSD: 2),
            Layout(name: "ln rMSSD·女（8 维）", spec: makeSpec([level, regression, fourier]),
                   scales: [0.3, 0.03, 0.04, 0.05, 0.1, 0.1, 0.1, 0.1], center: [4, -0.03, 0.03, 0, 0, 0, 0, 0], noiseSD: 0.2),
            Layout(name: "ln rMSSD·男（4 维）", spec: makeSpec([level, regression]),
                   scales: [0.3, 0.03, 0.04, 0.05], center: [4, -0.03, 0.03, 0], noiseSD: 0.2),
        ]
    }

    /// 一段随机序列：冻结段（`.regressionOnly`，长 1…40 天，覆盖 28 天上限与 TRAINING 的两夜）与正常更新段（`.all`，1…6 天）交替，
    /// 约 10% 缺失、5% 噪声倍数 ×4、少量 +4 SD 离群；一半试验的前 14 步带硬件更换的过程噪声 ×10。
    private func randomSequence(
        layout: Layout, steps: Int, hardwareChange: Bool, generator: inout SeededGenerator
    ) -> [(observation: DLMObservation, mask: UpdateMask, processNoise: Double)] {
        let regressorCount = layout.spec.blocks.reduce(0) { total, block in
            if case .regression(let count, _) = block { return total + count }
            return total
        }
        let trueBeta = (0..<regressorCount).map { _ in layout.noiseSD * 0.5 * generator.nextGaussian() }
        var masks: [UpdateMask] = []
        while masks.count < steps {
            masks += Array(repeating: UpdateMask.regressionOnly, count: 1 + Int(generator.next() % 40))
            masks += Array(repeating: UpdateMask.all, count: 1 + Int(generator.next() % 6))
        }
        return (0..<steps).map { t in
            let regressors = (0..<regressorCount).map { _ in generator.nextGaussian() }
            let signal = zip(trueBeta, regressors).reduce(layout.center[0]) { $0 + $1.0 * $1.1 }
            let outlier = generator.nextUnitOpen() < 0.03 ? 4 * layout.noiseSD : 0
            let value: Double? = generator.nextUnitOpen() < 0.1
                ? nil
                : signal + layout.noiseSD * generator.nextGaussian() + outlier
            let noise = generator.nextUnitOpen() < 0.05 ? 4.0 : 1.0
            let processNoise = hardwareChange && t < EngineParameters.hardwareChangeDurationDays
                ? EngineParameters.hardwareChangeProcessNoiseMultiplier : 1
            return (DLMObservation(value: value, regressors: regressors, noiseMultiplier: noise), masks[t], processNoise)
        }
    }

    // MARK: - (a) 性质：任意正定先验、数百步部分更新后仍正定

    @Test("性质：随机正定先验与观测，400 步里约 85% 是 regressionOnly（冻结段 1…40 天）、其余 all 与缺失，四种有回归块的布局各 6 次，每步后 Cholesky 成功（最小主元 > 0）")
    func partialUpdatesKeepCovariancePositiveDefinite() {
        var generator = SeededGenerator(seed: 2_026_092_452)
        var failures: [String] = []
        var regressionOnlySteps = 0
        for layout in layouts {
            let n = layout.spec.stateDimension
            for trial in 0..<6 {
                let covariance = randomCovariance(scales: layout.scales, generator: &generator)
                var state = DLMState(prior: layout.center, covariance: covariance,
                                     degreesOfFreedom: trial % 2 == 0 ? 1 : 10,
                                     scale: layout.noiseSD * layout.noiseSD)
                #expect(minimumCholeskyPivot(covariance, dimension: n) != nil)
                let sequence = randomSequence(layout: layout, steps: 400, hardwareChange: trial % 2 == 1, generator: &generator)
                for (t, item) in sequence.enumerated() {
                    _ = DiscountDLM.step(&state, spec: layout.spec, observation: item.observation, mask: item.mask,
                                         processNoiseMultiplier: item.processNoise)
                    if item.mask == .regressionOnly, item.observation.value != nil { regressionOnlySteps += 1 }
                    let pivot = minimumCholeskyPivot(state.covariance, dimension: n)
                    if pivot == nil || !state.mean.allSatisfy(\.isFinite) {
                        failures.append("\(layout.name) 第 \(trial) 次第 \(t) 步（\(item.mask)）")
                        break
                    }
                }
            }
        }
        #expect(failures.isEmpty, "Cholesky 失败：\(failures.prefix(6).joined(separator: "；"))，共 \(failures.count) / 24 次试验")
        // 前提：确实做了几千次有观测的部分更新（不是全被缺失吞掉）
        #expect(regressionOnlySteps > 6_000)
    }

    // MARK: - (b) 数值对拍：numpy 按全矩阵 Joseph（非回归增益为 0）直接算

    /// 常量由 `tools/regression_only_joseph.py` 打印（numpy 2.4，按 C′ = (I − K F̃ᵀ) R (I − K F̃ᵀ)ᵀ + K V′ Kᵀ 直接算全矩阵，
    /// 不经 Swift 的分块展开）：
    ///   f = 52.27, Q = 9.271960045457469, e = 2.029999999999994, z = 0.6666690018230018, w = 1.1249992118839087,
    ///   V′ = 4.266669655672011, q_R = 4.933202318988594, K = [0, 0, 0.06356273651883543, −0.07660124657398117, 0]；
    ///   跨块修正量最大 |C′_or − R_or| = 0.0364（旧实现差这么多）。
    @Test("数值对拍：5 维 trend + regression(2) + indicator（回归块夹在中间、先验稠密），C′ 的 25 项与 numpy 全矩阵 Joseph 逐项相差 ≤ 1e-12；均值、n、S、水平方差同样对上")
    func matchesFullMatrixJosephComputedIndependently() {
        let spec = makeSpec([.trend(discount: 0.97), .regression(count: 2, discount: 0.995), .indicator(discount: 0.99)])
        var state = DLMState(prior: [52.0, 0.05, -0.4, 0.6, 1.2],
                             covariance: [2.0, 0.05, 0.30, -0.20, 0.10,
                                          0.05, 0.01, 0.004, -0.003, 0.002,
                                          0.30, 0.004, 0.50, 0.08, 0.05,
                                          -0.20, -0.003, 0.08, 0.40, -0.04,
                                          0.10, 0.002, 0.05, -0.04, 0.30],
                             degreesOfFreedom: 12, scale: 3.2)
        let step = DiscountDLM.step(&state, spec: spec,
                                    observation: DLMObservation(value: 54.3, regressors: [0.8, -1.1], indicator: 1, noiseMultiplier: 1.5),
                                    mask: .regressionOnly, processNoiseMultiplier: 1)
        let expectedMean: [Double] = [52.05, 0.05, -0.2709676448667645, 0.44449946945481866, 1.2]
        let expectedCovariance: [Double] = [
            2.175257731958763, 0.06185567010309279, 0.2792571907155578, -0.17025858258974996, 0.10408705173684661,
            0.06185567010309279, 0.010309278350515465, 0.003651025487316814, -0.002546864552998105, 0.0020409225830754236,
            0.2792571907155578, 0.003651025487316814, 0.4825813328704758, 0.104421697418173, 0.04499835951147076,
            -0.17025858258974996, -0.002546864552998105, 0.104421697418173, 0.3730632475258122, -0.03381924611760896,
            0.10408705173684661, 0.0020409225830754236, 0.04499835951147076, -0.03381924611760896, 0.30303030303030304,
        ]
        for (index, expected) in expectedMean.enumerated() {
            // 容差 1e-12：数值量级 ≤ 52，双精度舍入 ~1e-14
            #expect(abs(state.mean[index] - expected) <= 1e-12, "m′[\(index)] = \(state.mean[index])，numpy \(expected)")
        }
        for (index, expected) in expectedCovariance.enumerated() {
            // 容差 1e-12：数值量级 ≤ 2.2，两边求和顺序不同，差在 1e-15 量级
            #expect(abs(state.covariance[index] - expected) <= 1e-12,
                    "C′[\(index / 5), \(index % 5)] = \(state.covariance[index])，numpy \(expected)")
        }
        // n、S 不变（R-3-3）；输出的水平与水平方差是先验的（C′_00 = R_00）
        #expect(state.degreesOfFreedom == 12)
        #expect(state.scale == 3.2)
        #expect(abs(step.level - 52.05) <= 1e-12)
        #expect(abs(step.levelVariance - expectedCovariance[0]) <= 1e-12)
        #expect(abs(step.robustWeight - 1.1249992118839087) <= 1e-12)
    }

    // MARK: - (c) 只改跨块：其余逐位不变

    /// 2.7.0 的 `.regressionOnly` 分支原样（R4-5-2 之前）：同一先验、同一稳健权重，只把回归子块换成子模型的 Joseph 后验。
    /// 用来断言修法只动了跨块——均值、回归子块、非回归块之间、诊断输出与它逐位相同。
    private func legacyRegressionOnly(
        _ state: DLMState, spec: DLMSpec, observation: DLMObservation, processNoiseMultiplier: Double
    ) -> (mean: [Double], covariance: Matrix, step: DLMStep)? {
        guard let y = observation.value else { return nil }
        let model = DLMModel(spec: spec)
        let (a, R) = DiscountDLM.discountedPrior(state, model: model, processNoiseMultiplier: processNoiseMultiplier)
        let F = DiscountDLM.observationVector(spec: spec, observation: observation)
        let f = Matrix.dot(F, a)
        let FRF = Matrix.dot(F, R.multiplied(by: F))
        let V = state.scale * observation.noiseMultiplier
        let Q = FRF + V
        let e = y - f
        let sqrtQ = Q.squareRoot()
        let rawZ = e / sqrtQ
        let z = min(max(rawZ, -spec.residualClip), spec.residualClip)
        let w = spec.robustDF.isFinite ? (spec.robustDF + 1) / (spec.robustDF + z * z) : 1
        let clippedResidual = abs(rawZ) <= spec.residualClip ? e : z * sqrtQ
        let robustV = V / w
        let regression = model.regressionIndices
        var m = a
        var C = R
        if !regression.isEmpty {
            let aR = regression.map { a[$0] }
            let FR = regression.map { F[$0] }
            let RR = R.submatrix(rows: regression, cols: regression)
            let RRF = RR.multiplied(by: FR)
            let qR = Matrix.dot(FR, RRF) + robustV
            let AR = RRF.map { $0 / qR }
            let mR = zip(aR, AR).map { $0 + $1 * clippedResidual }
            let MR = Matrix.identityMinusOuter(AR, FR)
            var cR = Matrix.sandwich(MR, RR)
            cR.addScaledOuter(AR, by: robustV)
            for (k, index) in regression.enumerated() { m[index] = mR[k] }
            C.setSubmatrix(cR, rows: regression, cols: regression)
        }
        C.symmetrize()
        let step = DLMStep(forecastMean: f, forecastScale: Q, forecastDF: state.degreesOfFreedom,
                           innovation: e, standardizedInnovation: z, robustWeight: w,
                           logPredictiveDensity: DiscountDLM.studentTLogDensity(residual: e, scale: Q, df: state.degreesOfFreedom),
                           level: a[0], levelVariance: R[0, 0], deviationFromLevel: y - a[0])
        return (m, C, step)
    }

    @Test("只改跨块：每个有观测的 regressionOnly 步，均值、回归子块 C′_rr、非回归块之间、n、S 与全部诊断输出都与 2.7.0 的写法逐位相同")
    func onlyCrossBlockChanges() throws {
        var generator = SeededGenerator(seed: 20_260_925)
        var compared = 0
        var crossBlockDiffers = 0
        for layout in layouts {
            let n = layout.spec.stateDimension
            let regression = Set(DiscountDLM.regressionIndices(spec: layout.spec))
            let covariance = randomCovariance(scales: layout.scales, generator: &generator)
            var state = DLMState(prior: layout.center, covariance: covariance, degreesOfFreedom: 10,
                                 scale: layout.noiseSD * layout.noiseSD)
            for item in randomSequence(layout: layout, steps: 200, hardwareChange: true, generator: &generator) {
                let before = state
                let step = DiscountDLM.step(&state, spec: layout.spec, observation: item.observation, mask: item.mask,
                                            processNoiseMultiplier: item.processNoise)
                guard item.mask == .regressionOnly,
                      let legacy = legacyRegressionOnly(before, spec: layout.spec, observation: item.observation,
                                                         processNoiseMultiplier: item.processNoise) else { continue }
                compared += 1
                #expect(step == legacy.step)
                #expect(state.mean == legacy.mean)
                #expect(state.degreesOfFreedom == before.degreesOfFreedom)
                #expect(state.scale == before.scale)
                var sameOutsideCross = true
                var differsInCross = false
                for i in 0..<n {
                    for j in 0..<n {
                        let value = state.covariance[i * n + j]
                        if regression.contains(i) == regression.contains(j) {
                            if value != legacy.covariance[i, j] { sameOutsideCross = false }
                        } else if value != legacy.covariance[i, j] {
                            differsInCross = true
                        }
                    }
                }
                #expect(sameOutsideCross)
                if differsInCross { crossBlockDiffers += 1 }
            }
        }
        #expect(compared > 400)
        // 修法确实动了跨块（稠密先验上几乎每一步都动）
        #expect(crossBlockDiffers > compared / 2)
    }

    /// 序列的逐位指纹：每步的状态（均值、协方差、n、S）与输出（缺省的可选量记 0）按位模式做 FNV-1a 64。
    private func fingerprint(spec: DLMSpec, initial: DLMState,
                             sequence: [(observation: DLMObservation, mask: UpdateMask, processNoise: Double)]) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        func mix(_ value: Double) {
            var bits = value.bitPattern
            for _ in 0..<8 {
                hash ^= bits & 0xff
                hash = hash &* 0x0000_0100_0000_01b3
                bits >>= 8
            }
        }
        var state = initial
        for item in sequence {
            let step = DiscountDLM.step(&state, spec: spec, observation: item.observation, mask: item.mask,
                                        processNoiseMultiplier: item.processNoise)
            state.mean.forEach(mix)
            state.covariance.forEach(mix)
            mix(state.degreesOfFreedom)
            mix(state.scale)
            [step.forecastMean, step.forecastScale, step.forecastDF, step.innovation ?? 0, step.standardizedInnovation ?? 0,
             step.robustWeight, step.logPredictiveDensity ?? 0, step.level, step.levelVariance, step.deviationFromLevel ?? 0]
                .forEach(mix)
        }
        return hash
    }

    /// 9 维布局（睡眠 RHR·女）、没有 regressionOnly 的 200 步：`.all`、`.none`、缺失、离群、噪声倍数、前 14 步过程噪声 ×10。
    private func allPathSequence() -> [(observation: DLMObservation, mask: UpdateMask, processNoise: Double)] {
        var generator = SeededGenerator(seed: 42)
        return (0..<200).map { t in
            let regressors = [generator.nextGaussian(), generator.nextGaussian(), generator.nextGaussian()]
            let value: Double? = t % 13 == 5 ? nil : 50 + 2.0 * generator.nextGaussian() + (t % 37 == 0 ? 9 : 0)
            let mask: UpdateMask = t % 23 == 7 ? .none : .all
            return (DLMObservation(value: value, regressors: regressors, noiseMultiplier: t % 17 == 0 ? 4 : 1), mask, t < 14 ? 10 : 1)
        }
    }

    /// 两个常量是 2.7.0 源码（4f27b38，修法之前）在同一序列上算出后钉住的。
    @Test("`.all` 路径逐位不变：9 维布局、不含 regressionOnly 的 200 步，状态与输出的逐位指纹等于 2.7.0 源码的值")
    func allPathIsBitwiseUnchanged() {
        let spec = layouts[0].spec
        var generator = SeededGenerator(seed: 11)
        let initial = DLMState(prior: [50, 0, 0, 0, 0.55, 0, 0, 0, 0],
                               covariance: randomCovariance(scales: layouts[0].scales, generator: &generator),
                               degreesOfFreedom: 1, scale: 4)
        #expect(fingerprint(spec: spec, initial: initial, sequence: allPathSequence()) == Self.allPathFingerprint)
    }

    @Test("没有回归块的布局逐位不变：水平、趋势、水平 + 指示、水平 + Fourier 在混有 regressionOnly 的序列上，状态与输出的逐位指纹等于 2.7.0 源码的值")
    func layoutsWithoutRegressionAreBitwiseUnchanged() {
        let specs: [(DLMSpec, [Double])] = [
            (makeSpec([.level(discount: 0.97)]), [15]),
            (makeSpec([.trend(discount: 0.97)]), [45, 0]),
            (makeSpec([.level(discount: 0.97), .indicator(discount: 0.99)]), [8000, 500]),
            (makeSpec([.level(discount: 0.97), .fourier(harmonics: 2, period: 28, discount: 0.99)]), [34, 0, 0, 0, 0]),
        ]
        var generator = SeededGenerator(seed: 7)
        var hashes: [UInt64] = []
        for (spec, center) in specs {
            #expect(DiscountDLM.regressionIndices(spec: spec).isEmpty)
            let scales = center.map { max(abs($0) * 0.05, 0.1) }
            let initial = DLMState(prior: center, covariance: randomCovariance(scales: scales, generator: &generator),
                                   degreesOfFreedom: 10, scale: scales[0] * scales[0])
            let sequence: [(observation: DLMObservation, mask: UpdateMask, processNoise: Double)] = (0..<150).map { t in
                let value: Double? = t % 11 == 3 ? nil : center[0] + scales[0] * generator.nextGaussian()
                let mask: UpdateMask = t % 5 == 1 || t % 7 == 2 ? .regressionOnly : (t % 19 == 4 ? .none : .all)
                return (DLMObservation(value: value, indicator: Double(t % 2), noiseMultiplier: 1), mask, t < 14 ? 10 : 1)
            }
            hashes.append(fingerprint(spec: spec, initial: initial, sequence: sequence))
        }
        #expect(hashes == Self.withoutRegressionFingerprints)
    }

    /// TS-4 (1 November 2026): the macOS values stay the authority; the glibc values beside them (`PlatformFingerprint`) were
    /// computed on Linux from the ModelEngine 2.19.0 source and only guard the Linux check. Here the inputs differ too: the
    /// sequences draw from `SeededGenerator.nextGaussian()` (Box–Muller, `log` and `cos`). A bare DLM makes no decision, so no
    /// cross-platform decision check stands beside these values.
    private static let allPathFingerprint: UInt64 = PlatformFingerprint.expected(
        macOS: 6_689_824_995_356_088_301, linux: 9_488_355_183_752_859_009
    )
    private static let withoutRegressionFingerprints: [UInt64] = PlatformFingerprint.expected(
        macOS: [
            11_328_508_111_867_462_955, 17_184_839_218_929_075_364, 2_002_203_964_306_592_713, 2_046_417_432_849_263_455,
        ],
        linux: [
            17_550_995_714_449_460_699, 12_874_187_150_091_808_194, 11_213_541_251_074_726_436, 17_098_243_234_373_714_224,
        ]
    )
}
