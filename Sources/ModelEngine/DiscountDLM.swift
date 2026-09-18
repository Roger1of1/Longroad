import Foundation

/// 折扣动态线性模型（规格 5.1）。全部特征共用，纯函数、无状态、确定性。
///
/// 数学依据：West & Harrison《Bayesian Forecasting and Dynamic Models》第 2 版，
/// 4.6 节（未知观测方差：逆伽马共轭、Student-t 预测、C 按 S_t/S_{t−1} 缩放）与
/// 6.3 节（分块折扣 R = D P D，D = blockdiag(δᵢ^{-1/2} I)，跨块项自然得到 /√(δᵢδⱼ)）。
/// 稳健更新是 Student-t 尺度混合的一步近似：观测方差 V 换成 V/w，w = (ν+1)/(ν+z²)；
/// 均值更新用裁剪后的残差 e_c = clip(z)·√Q（R-3-9），使一夜观测对状态的影响有界；
/// `innovation` 与 `logPredictiveDensity` 是诊断量，仍用原始 e。
///
/// 一步的顺序（对应 `step` 里的编号段）：
///   1. 折扣先验   a = G m，R = D (G C Gᵀ) D；第一块的 δ 按 processNoiseMultiplier 折算成等效折扣（R-3-1）
///   2. 一步预测   f = Fᵀa，Q = FᵀRF + S·k_obs，自由度 n（R-3-6：与掩码无关）
///   3. 缺失       m = a，C = R，n、S 不变
///   4. 残差       e = y − f，z = clip(e/√Q, ±residualClip)，e_c = z·√Q，w，ln p(y)，d_t = y − a[0]
///   5. 更新       .none 同缺失（R-3-6）；.all Joseph 形式全量更新（均值用 e_c，R-3-9）+ 方差更新（R-3-2 用裁剪 z²）；
///                 .regressionOnly 只更新回归子块（R-3-4，均值同用 e_c），n、S 不变（R-3-3）
///
/// 维度不匹配一律 `precondition`（R-3-7：编程错误，不是数据问题）。
public enum DiscountDLM {

    // MARK: - 公开接口

    public static func step(
        _ state: inout DLMState,
        spec: DLMSpec,
        observation: DLMObservation,
        mask: UpdateMask,
        processNoiseMultiplier: Double
    ) -> DLMStep {
        let dim = spec.stateDimension
        precondition(state.mean.count == dim && state.covariance.count == dim * dim,
                     "DLMState 维度 \(state.mean.count) 与 DLMSpec 维度 \(dim) 不一致")
        precondition(processNoiseMultiplier > 0, "processNoiseMultiplier 必须为正")
        precondition(observation.noiseMultiplier > 0, "noiseMultiplier 必须为正")

        // 1. 折扣先验
        let (a, R) = discountedPrior(state, spec: spec, processNoiseMultiplier: processNoiseMultiplier)

        // 2. 一步预测
        let F = observationVector(spec: spec, observation: observation)
        let f = Matrix.dot(F, a)
        let RF = R.multiplied(by: F)
        let FRF = Matrix.dot(F, RF)
        let n = state.degreesOfFreedom
        let S = state.scale
        let V = S * observation.noiseMultiplier
        let Q = FRF + V

        // 3. 缺失：后验 = 折扣后的先验（规格 5.1「缺失日跳过更新、后验等于先验」）
        guard let y = observation.value else {
            return applyPrior(&state, a: a, R: R, forecastMean: f, forecastScale: Q, forecastDF: n)
        }

        // 4. 残差与稳健权重（规格 5.1：ν ≈ 4，标准化残差裁剪 ±3）。ν = ∞ 时 w = 1（高斯）
        let e = y - f
        let sqrtQ = Q.squareRoot()
        let rawZ = e / sqrtQ
        let z = clamp(rawZ, to: spec.residualClip)
        let w = spec.robustDF.isFinite ? (spec.robustDF + 1) / (spec.robustDF + z * z) : 1
        // R-3-9：均值更新用裁剪后的残差 e_c = z·√Q，使影响函数在 |z| > residualClip 后有界
        //（若用原始 e，ψ 在裁剪点之后随 z 线性回升，10σ 的夜比 2σ 的夜推得更远）。
        // 未裁剪时直接取 e，不经 z·√Q 往返（避免 1 ulp 的舍入差）；裁剪时 e_c = ±residualClip·√Q。
        let clippedResidual = abs(rawZ) <= spec.residualClip ? e : z * sqrtQ
        let logDensity = studentTLogDensity(residual: e, scale: Q, df: n)   // 诊断量：原始 e、原始 Q
        let deviation = y - a[0]                       // 规格 5.4：d_t = y − 先验水平
        let robustV = V / w                            // 稳健化后的观测方差 S·k_obs/w

        switch mask {
        case .none:
            // TRAVEL：等同缺失（规格 5.2「该夜观测保留但不入滤波」；R-3-6）
            return applyPrior(&state, a: a, R: R, forecastMean: f, forecastScale: Q, forecastDF: n)

        case .all:
            // 5a. 全量更新：Q′ 用稳健化后的观测方差重算，A = RF/Q′，m = a + A·e_c（R-3-9：裁剪残差）
            let robustQ = FRF + robustV
            let A = RF.map { $0 / robustQ }
            let m = zip(a, A).map { $0 + $1 * clippedResidual }
            // Joseph 形式：C = (I − AFᵀ) R (I − AFᵀ)ᵀ + A V′ Aᵀ（全局约束：数值稳定性）
            let M = Matrix.identity(dim) - Matrix.outer(A, F)
            let cUnscaled = M * R * M.transposed() + Matrix.outer(A, A).scaled(by: robustV)
            // 方差更新（W&H 4.6 + 折扣 δ_v）：n′ = δ_v·n + 1，d′ = δ_v·d + S·z²，d = n·S
            // z 是裁剪后的标准化残差（R-3-2）；|e/√Q| ≤ residualClip 时 S·z² = S·e²/Q
            let nNew = spec.varianceDiscount * n + 1
            let dNew = spec.varianceDiscount * n * S + S * z * z
            let sNew = dNew / nNew
            // C 按 S_new/S_old 缩放（W&H 4.6，得到观测尺度的 C，R-3-8），再对称化（全局约束）
            let C = cUnscaled.scaled(by: sNew / S).symmetrized()
            state.mean = m
            state.covariance = C.storage
            state.degreesOfFreedom = nNew
            state.scale = sNew
            return DLMStep(forecastMean: f, forecastScale: Q, forecastDF: n,
                           innovation: e, standardizedInnovation: z, robustWeight: w,
                           logPredictiveDensity: logDensity,
                           level: m[0], levelVariance: C[0, 0],
                           deviationFromLevel: deviation)

        case .regressionOnly:
            // 5b. 部分更新：只动回归块（TRAINING / CUSUM 冻结，规格 5.2）。
            // 子模型 y′ = y − Σ_{非回归块} F_bᵀa_b = F_rᵀθ_r + ε，于是 y′ − F_rᵀa_r = y − f = e（R-3-4）。
            // 稳健权重沿用全模型的 z；子块增益用 Q_r = F_rᵀR_rrF_r + V′；均值同样用裁剪残差 e_c（R-3-9）。
            let regression = regressionIndices(spec: spec)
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
                let MR = Matrix.identity(regression.count) - Matrix.outer(AR, FR)
                let cR = MR * RR * MR.transposed() + Matrix.outer(AR, AR).scaled(by: robustV)
                for (k, index) in regression.enumerated() { m[index] = mR[k] }
                C.setSubmatrix(cR, rows: regression, cols: regression)
            }
            // 水平块与跨块协方差保持先验值（R 已逐位对称，对称化不改变它们）；n、S 不变（R-3-3）
            let symmetric = C.symmetrized()
            state.mean = m
            state.covariance = symmetric.storage
            return DLMStep(forecastMean: f, forecastScale: Q, forecastDF: n,
                           innovation: e, standardizedInnovation: z, robustWeight: w,
                           logPredictiveDensity: logDensity,
                           level: a[0], levelVariance: R[0, 0],
                           deviationFromLevel: deviation)
        }
    }

    /// 一步预测，不改状态。processNoiseMultiplier 按 1 计算；与 `step`（k = 1）的预测量逐位相同。
    public static func forecast(
        _ state: DLMState,
        spec: DLMSpec,
        observation: DLMObservation
    ) -> (mean: Double, scale: Double, df: Double) {
        let dim = spec.stateDimension
        precondition(state.mean.count == dim && state.covariance.count == dim * dim,
                     "DLMState 维度 \(state.mean.count) 与 DLMSpec 维度 \(dim) 不一致")
        precondition(observation.noiseMultiplier > 0, "noiseMultiplier 必须为正")
        let (a, R) = discountedPrior(state, spec: spec, processNoiseMultiplier: 1)
        let F = observationVector(spec: spec, observation: observation)
        let f = Matrix.dot(F, a)
        let RF = R.multiplied(by: F)
        let Q = Matrix.dot(F, RF) + state.scale * observation.noiseMultiplier
        return (mean: f, scale: Q, df: state.degreesOfFreedom)
    }

    // MARK: - 内部构件（@testable 可见）

    /// 折扣先验：a = G m，R = D (G C Gᵀ) D，D = diag(1/√δ)。
    /// 第一块的 δ 按 processNoiseMultiplier 折算成等效折扣（R-3-1：放大的是 W = R − P，不是 R）。
    static func discountedPrior(_ state: DLMState, spec: DLMSpec, processNoiseMultiplier: Double) -> (a: [Double], R: Matrix) {
        let dim = spec.stateDimension
        let G = evolutionMatrix(spec: spec)
        let C = Matrix(rows: dim, cols: dim, storage: state.covariance)
        let a = G.multiplied(by: state.mean)
        let P = G * C * G.transposed()
        var factors: [Double] = []
        factors.reserveCapacity(dim)
        for (index, block) in spec.blocks.enumerated() {
            let delta = index == 0
                ? effectiveDiscount(block.discount, processNoiseMultiplier: processNoiseMultiplier)
                : block.discount
            factors.append(contentsOf: repeatElement(1 / delta.squareRoot(), count: block.dimension))
        }
        var R = Matrix(rows: dim, cols: dim)
        for i in 0..<dim {
            for j in 0..<dim {
                R[i, j] = P[i, j] * factors[i] * factors[j]
            }
        }
        // 对称化：让缺失路径与部分更新路径拿到逐位相同的先验协方差
        return (a, R.symmetrized())
    }

    /// R-3-1：k 倍过程噪声等价于把折扣 δ 换成 δ′，使 (1/δ′ − 1) = k·(1/δ − 1)：
    /// δ′ = δ / (δ + k(1 − δ))。k = 1 → δ′ = δ；δ = 1 → δ′ = 1（没有过程噪声就无从放大）。
    static func effectiveDiscount(_ delta: Double, processNoiseMultiplier k: Double) -> Double {
        delta / (delta + k * (1 - delta))
    }

    /// G = blockdiag(各块的演化块)。
    static func evolutionMatrix(spec: DLMSpec) -> Matrix {
        Matrix.blockDiagonal(spec.blocks.map(\.evolutionBlock))
    }

    /// F = 各块观测分量的拼接。
    static func observationVector(spec: DLMSpec, observation: DLMObservation) -> [Double] {
        spec.blocks.flatMap { $0.observationComponents(for: observation) }
    }

    /// 回归块在状态向量里的下标（可能为空）。
    static func regressionIndices(spec: DLMSpec) -> [Int] {
        var indices: [Int] = []
        var offset = 0
        for block in spec.blocks {
            if block.isRegression {
                indices.append(contentsOf: offset..<(offset + block.dimension))
            }
            offset += block.dimension
        }
        return indices
    }

    /// Student-t 对数密度 ln p(y | f, Q, n)，e = y − f：
    /// lnΓ((n+1)/2) − lnΓ(n/2) − ½ ln(nπQ) − ((n+1)/2)·ln(1 + e²/(nQ))。
    /// `lgamma` 来自 Foundation（Darwin libm）。n 很大（>1e9）时两项 lnΓ 相消损失精度，生产中 n ≤ 1/(1−δ_v) = 50。
    static func studentTLogDensity(residual e: Double, scale Q: Double, df n: Double) -> Double {
        lgamma((n + 1) / 2) - lgamma(n / 2)
            - 0.5 * log(n * Double.pi * Q)
            - (n + 1) / 2 * log(1 + e * e / (n * Q))
    }

    // MARK: - 私有

    private static func clamp(_ x: Double, to limit: Double) -> Double {
        min(max(x, -limit), limit)
    }

    /// 缺失或 none：m = a，C = R，n、S 不变；输出只有预测量，权重 1。
    private static func applyPrior(
        _ state: inout DLMState,
        a: [Double],
        R: Matrix,
        forecastMean: Double,
        forecastScale: Double,
        forecastDF: Double
    ) -> DLMStep {
        state.mean = a
        state.covariance = R.storage
        return DLMStep(forecastMean: forecastMean, forecastScale: forecastScale, forecastDF: forecastDF,
                       innovation: nil, standardizedInnovation: nil, robustWeight: 1,
                       logPredictiveDensity: nil,
                       level: a[0], levelVariance: R[0, 0],
                       deviationFromLevel: nil)
    }
}
