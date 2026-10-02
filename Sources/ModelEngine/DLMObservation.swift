import Foundation

/// 一天送进 DLM 的观测。
public struct DLMObservation: Sendable, Equatable {
    /// 观测值；nil = 缺失（规格 4.4 不插值）。
    public let value: Double?
    /// 回归量，长度必须等于回归块的 count；没有回归块时传空数组。
    public let regressors: [Double]
    /// 工作日 1 / 非工作日 0；没有指示块时无效。
    public let indicator: Double
    /// 月经周期相位（弧度）。目前只透传不使用：Fourier 块的相位由 G 的旋转承担，调用方传 nil 也无妨。
    /// 阶段 3 Task 2 起 `EngineRunner` 传的是锚点相位（无锚点时 dayIndex 占位）；块改回归形式的 F 是后续裁定
    ///（见 `StateBlock.fourier` 注释）。
    public let phase: Double?
    /// 观测噪声方差倍数（规格 5.6/5.7：慢波不足 ×4、校准中 ×4，可叠加为 ×16），默认 1。
    public let noiseMultiplier: Double
    /// 被边缘化的回归量的方差（阶段 7 Task 14，裁定 R-P7-23）：与 `regressors` 逐列对应，缺列 j 为该列的经验方差 σ_j²、已知列为 0；
    /// 空 = 没有缺列（默认，与 2.11.0 逐位相同）。非空时 `DiscountDLM.step` 在观测方差上加 Σ_j σ_j²·(a_j² + R_jj)，
    /// a、R 为该步折扣后的先验（缺列的 `regressors` 分量此时是该列的经验均值）。
    public let regressorVariances: [Double]
    /// 回归块里当夜**不折扣**的列（车道 I T33b，裁定 R-P7-I24；`Regressors.frozenColumns`）：这些列的 β 在折扣先验里取因子 1。
    /// 空 = 全部按块折扣（默认，与之前逐位相同）。
    public let undiscountedRegressors: [Int]

    /// R-3-5 采纳的公开初始化器，后六个参数有默认值。
    public init(value: Double?,
                regressors: [Double] = [],
                indicator: Double = 0,
                phase: Double? = nil,
                noiseMultiplier: Double = 1,
                regressorVariances: [Double] = [],
                undiscountedRegressors: [Int] = []) {
        self.value = value
        self.regressors = regressors
        self.indicator = indicator
        self.phase = phase
        self.noiseMultiplier = noiseMultiplier
        self.regressorVariances = regressorVariances
        self.undiscountedRegressors = undiscountedRegressors
    }
}
