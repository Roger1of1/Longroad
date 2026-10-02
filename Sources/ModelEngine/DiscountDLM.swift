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
///   1. 折扣先验   a = G m，R = D (G C Gᵀ) D；processNoiseMultiplier k ≠ 1 时只给水平那一格加 (k − 1)·W_level（R4-4-1）
///   2. 一步预测   f = Fᵀa，Q = FᵀRF + V，V = S·k_obs（+ 缺失回归量的边缘化项 Σ σ_j²(a_j² + R_jj)，阶段 7 Task 14），
///                 自由度 n（R-3-6：与掩码无关）
///   3. 缺失       m = a，C = R，n、S 不变
///   4. 残差       e = y − f，z = clip(e/√Q, ±residualClip)，e_c = z·√Q，w，ln p(y)，d_t = y − a[0]
///   5. 更新       .none 同缺失（R-3-6）；.all Joseph 形式全量更新（均值用 e_c，R-3-9）+ 方差更新（R-3-2 用裁剪 z²）；
///                 .regressionOnly 只更新回归块均值（R-3-4，均值同用 e_c），协方差按非回归增益为 0 的全矩阵 Joseph 形式
///                 （R4-5-2：回归子块 + 跨块，非回归块之间不动），n、S 不变（R-3-3）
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
        step(&state, model: DLMModel(spec: spec), observation: observation, mask: mask,
             processNoiseMultiplier: processNoiseMultiplier)
    }

    /// 同上，G、回归下标与折扣因子取自预建的 `DLMModel`（`EngineRunner` 每次运行每个键建一次）。结果与按 spec 现算逐位相同。
    /// 矩阵运算走 `Matrix` 的原地 / 组合版本（夹心乘、I − A Fᵀ 一次建成、原地加外积、缩放与对称化），每个内积的求和顺序
    /// 与逐个算子的写法一致，所以逐位不变，只是每步从约 30 次堆分配降到十来次。
    static func step(
        _ state: inout DLMState,
        model: DLMModel,
        observation: DLMObservation,
        mask: UpdateMask,
        processNoiseMultiplier: Double
    ) -> DLMStep {
        let spec = model.spec
        let dim = model.dimension
        precondition(state.mean.count == dim && state.covariance.count == dim * dim,
                     "DLMState 维度 \(state.mean.count) 与 DLMSpec 维度 \(dim) 不一致")
        precondition(processNoiseMultiplier > 0, "processNoiseMultiplier 必须为正")
        precondition(observation.noiseMultiplier > 0, "noiseMultiplier 必须为正")

        // 1. 折扣先验
        let (a, R) = discountedPrior(
            state, model: model, processNoiseMultiplier: processNoiseMultiplier,
            undiscountedRegressors: observation.undiscountedRegressors
        )

        // 2. 一步预测
        let F = observationVector(spec: spec, observation: observation)
        let f = Matrix.dot(F, a)
        let RF = R.multiplied(by: F)
        let FRF = Matrix.dot(F, RF)
        let n = state.degreesOfFreedom
        let S = state.scale
        // 观测方差 V = S·k_obs；有缺列的回归量时再加边缘化项（阶段 7 Task 14，裁定 R-P7-23），此后 V 一律指加过的 V′：
        // 一步预测、Student-t 稳健权重（V′/w）、Joseph 形式与方差学习都照常用它。没有缺列时不进这一加法，与 2.11.0 逐位相同。
        var V = S * observation.noiseMultiplier
        if !observation.regressorVariances.isEmpty {
            V += marginalizedRegressorVariance(a: a, R: R, model: model, observation: observation)
        }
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
        let robustV = V / w                            // 稳健化后的观测方差 V′/w（V′ = S·k_obs + 边缘化项）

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
            let M = Matrix.identityMinusOuter(A, F)
            var C = Matrix.sandwich(M, R)
            C.addScaledOuter(A, by: robustV)
            // 方差更新（W&H 4.6 + 折扣 δ_v）：n′ = δ_v·n + 1，d′ = δ_v·d + S·z²，d = n·S
            // z 是裁剪后的标准化残差（R-3-2）；|e/√Q| ≤ residualClip 时 S·z² = S·e²/Q
            let nNew = spec.varianceDiscount * n + 1
            let dNew = spec.varianceDiscount * n * S + S * z * z
            let sNew = dNew / nNew
            // C 按 S_new/S_old 缩放（W&H 4.6，得到观测尺度的 C，R-3-8），再对称化（全局约束）
            C.scale(by: sNew / S)
            C.symmetrize()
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
            // 5b. 部分更新：只动回归块的均值（TRAINING / CUSUM 冻结，规格 5.2）。
            // 子模型 y′ = y − Σ_{非回归块} F_bᵀa_b = F_rᵀθ_r + ε，于是 y′ − F_rᵀa_r = y − f = e（R-3-4）。
            // 稳健权重沿用全模型的 z；子块增益用 Q_r = F_rᵀR_rrF_r + V′；均值同样用裁剪残差 e_c（R-3-9）。
            //
            // 协方差（控制者裁定 R4-5-2，ModelEngine 2.8.0）：全矩阵 Joseph 形式、增益的非回归分量强制为 0——
            //   C′ = (I − K F̃ᵀ) R (I − K F̃ᵀ)ᵀ + K V′ Kᵀ，K_r = R_rrF_r/Q_r，K_o = 0，F̃ 只在回归分量上等于 F。
            // I − K F̃ᵀ 按（非回归 o，回归 r）分块是 blockdiag(I, I − K_rF_rᵀ)，行列式 V′/Q_r > 0，R 正定则 C′ 正定（对任意增益成立）。展开：
            //   C′_rr  = (I − K_rF_rᵀ) R_rr (I − K_rF_rᵀ)ᵀ + K_r V′ K_rᵀ   —— 下面的 cR，与 2.7.0 同式同序，逐位不变；
            //   C′_oo′ = R_oo′                                              —— 水平均值与方差不动，冻结语义不变；
            //   C′_oj  = C′_jo = R_oj − (Σ_{l∈回归} R_ol F_l)·K_j           —— 跨块，2.7.0 漏掉的这一项。
            // 2.0.0–2.7.0 只换 C_rr、跨块留在先验值：C_rr 收缩而 C_or 不变不是任何增益下的协方差，矩阵会失去正定性（回放第 11.3 节：
            // 睡眠 RHR 在 35 / 120 个合成用户上某天起非有限、此后停摆）。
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
                // 跨块：(R F̃)_o = Σ_{l∈回归} R_ol F_l 按回归下标升序累加；两侧写同一个数，C 保持逐位对称。
                for o in model.nonRegressionIndices {
                    var rowTimesF = 0.0
                    for l in regression { rowTimesF += R[o, l] * F[l] }
                    for (k, j) in regression.enumerated() {
                        let crossCovariance = R[o, j] - rowTimesF * AR[k]
                        C[o, j] = crossCovariance
                        C[j, o] = crossCovariance
                    }
                }
            }
            // 非回归块之间保持先验值（R 已逐位对称）、跨块两侧相同，对称化只动回归子块内部；n、S 不变（R-3-3）
            C.symmetrize()
            state.mean = m
            state.covariance = C.storage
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
        let (a, R) = discountedPrior(
            state, model: DLMModel(spec: spec), processNoiseMultiplier: 1, undiscountedRegressors: observation.undiscountedRegressors
        )
        let F = observationVector(spec: spec, observation: observation)
        let f = Matrix.dot(F, a)
        let RF = R.multiplied(by: F)
        var V = state.scale * observation.noiseMultiplier
        if !observation.regressorVariances.isEmpty {
            V += marginalizedRegressorVariance(a: a, R: R, model: DLMModel(spec: spec), observation: observation)
        }
        let Q = Matrix.dot(F, RF) + V
        return (mean: f, scale: Q, df: state.degreesOfFreedom)
    }

    // MARK: - 内部构件（@testable 可见）

    /// 缺失回归量的高斯边缘化给观测方差的加项（阶段 7 Task 14，裁定 R-P7-23；West & Harrison 第 17 章缺失回归量的矩匹配）：
    /// Σ_j σ_j²·E[β_j²] = Σ_j σ_j²·(a_j² + R_jj)，j 走回归块的列，σ_j² = `observation.regressorVariances[j]`（已知列为 0，跳过），
    /// a、R 为折扣后的先验（过程噪声倍数已加过）。按列序累加，确定性。列数与回归块不符是编程错误（R-3-7）。
    static func marginalizedRegressorVariance(a: [Double], R: Matrix, model: DLMModel, observation: DLMObservation) -> Double {
        let variances = observation.regressorVariances
        precondition(variances.count == model.regressionIndices.count,
                     "被边缘化的回归量方差个数 \(variances.count) 与回归块维数 \(model.regressionIndices.count) 不符")
        var total = 0.0
        for (column, index) in model.regressionIndices.enumerated() where variances[column] > 0 {
            total += variances[column] * (a[index] * a[index] + R[index, index])
        }
        return total
    }

    /// 折扣先验：a = G m，R = D (G C Gᵀ) D，D = diag(1/√δ)；k = processNoiseMultiplier ≠ 1 时再给水平那一格加 (k − 1)·W_level。
    static func discountedPrior(_ state: DLMState, spec: DLMSpec, processNoiseMultiplier: Double) -> (a: [Double], R: Matrix) {
        discountedPrior(state, model: DLMModel(spec: spec), processNoiseMultiplier: processNoiseMultiplier)
    }

    /// 同上，G 与折扣因子取自 `model`。P = G C Gᵀ 走 `Matrix.sandwich`（与 `G * C * G.transposed()` 同一求和顺序），
    /// R 在 P 的存储上原地按行列缩放、原地对称化。
    ///
    /// 过程噪声倍数（规格 5.7「水平项过程噪声临时 ×10」；控制者裁定 R4-4-1，2026-09-24，修订阶段 2 的 R-3-1）：
    /// 块折扣定义的过程噪声是 W = R − P（W&H 6.3）。k ≠ 1 时只把**水平那一格**的过程噪声放大 k 倍：
    /// R₀₀ ← R₀₀ + (k − 1)·W_level，W_level = R₀₀ − P₀₀；斜率、跨块项与其余各格不动。
    /// - 首块是趋势块（睡眠 RHR、VO2 max、步速）：斜率方差与水平—斜率协方差不放大，斜率不再跟着吸收设备阶跃
    ///  （R-3-1 把整个首块换成等效折扣 δ′ = δ/(δ + k(1 − δ))，斜率一起放大，长期层会把 ±8 bpm 的设备差报成 8 周累计变化）。
    /// - 首块只有水平：R₀₀ 与 R-3-1 的 P₀₀/δ′ 数学上相同（1/δ′ = 1 + k(1/δ − 1)），差别只在水平与其它块的跨项——R-3-1 把它们
    ///   多乘了 √(δ/δ′)，R4-4-1 保持 P₀ⱼ/√(δδⱼ)。只有单个水平块的特征（呼吸率、皮温、SpO2）两者只差舍入。
    /// - k = 1 不进这一段：R 与 2.5.0 逐位相同（2.5.0 的首块因子 1/√δ′ 在 k = 1 时逐位等于 1/√δ，见 `DiscountDLMTests`）。
    /// 加在对角线上的量 (k − 1)·W_level ≥ 0（δ ≤ 1 时 W_level ≥ 0），R 仍对称半正定。
    ///
    /// `undiscountedRegressors`（车道 I T33b，裁定 R-P7-I24）：回归块里这些列的 β 当夜取因子 1（不折扣）；空时与之前逐位相同。
    static func discountedPrior(
        _ state: DLMState, model: DLMModel, processNoiseMultiplier: Double, undiscountedRegressors: [Int] = []
    ) -> (a: [Double], R: Matrix) {
        let dim = model.dimension
        let G = model.evolution
        let C = Matrix(rows: dim, cols: dim, storage: state.covariance)
        let a = G.multiplied(by: state.mean)
        var R = Matrix.sandwich(G, C)
        let levelPrior = R[0, 0]   // P₀₀
        // R[i, j] = P[i, j] · factors[i] · factors[j]
        if undiscountedRegressors.isEmpty {
            R.scaleRowsAndColumns(by: model.discountFactors)
        } else {
            var factors = model.discountFactors
            for column in undiscountedRegressors where model.regressionIndices.indices.contains(column) {
                factors[model.regressionIndices[column]] = 1
            }
            R.scaleRowsAndColumns(by: factors)
        }
        // 对称化：让缺失路径与部分更新路径拿到逐位相同的先验协方差（对角线原样不变）
        R.symmetrize()
        if processNoiseMultiplier != 1 {
            let levelProcessNoise = R[0, 0] - levelPrior   // W_level = R₀₀ − P₀₀
            R[0, 0] += (processNoiseMultiplier - 1) * levelProcessNoise
        }
        return (a, R)
    }

    /// 折扣因子 D = diag(1/√δ)：每个状态分量取所在块的 δ。与过程噪声倍数无关（倍数在 `discountedPrior` 里只加在水平那一格，R4-4-1）。
    static func discountFactors(spec: DLMSpec) -> [Double] {
        var factors: [Double] = []
        factors.reserveCapacity(spec.stateDimension)
        for block in spec.blocks {
            factors.append(contentsOf: repeatElement(1 / block.discount.squareRoot(), count: block.dimension))
        }
        return factors
    }

    /// G = blockdiag(各块的演化块)。
    static func evolutionMatrix(spec: DLMSpec) -> Matrix {
        Matrix.blockDiagonal(spec.blocks.map(\.evolutionBlock))
    }

    /// F = 各块观测分量的拼接（各块直接追加进同一个数组，不建每块的临时数组）。
    static func observationVector(spec: DLMSpec, observation: DLMObservation) -> [Double] {
        var components: [Double] = []
        components.reserveCapacity(spec.stateDimension)
        for block in spec.blocks {
            block.appendObservationComponents(for: observation, to: &components)
        }
        return components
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
