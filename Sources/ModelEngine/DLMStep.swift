import Foundation

/// 一步更新的输出。R-3-6：预测量（forecast*）与掩码无关；level / levelVariance 反映掩码后的状态。
public struct DLMStep: Sendable, Equatable {
    /// f = Fᵀa。
    public let forecastMean: Double
    /// Q = FᵀRF + S·noiseMultiplier。
    public let forecastScale: Double
    /// Student-t 预测分布的自由度 n（更新前）。
    public let forecastDF: Double
    /// e = y − f，不裁剪（诊断量；均值更新用的是裁剪后的 z·√Q，R-3-9）；缺失或 none 掩码时 nil。
    public let innovation: Double?
    /// e/√Q，已裁剪到 ±residualClip（规格 5.1：±3）；缺失或 none 掩码时 nil。
    public let standardizedInnovation: Double?
    /// w = (ν+1)/(ν+z²)；缺失、none 掩码或 ν = ∞ 时 1。
    public let robustWeight: Double
    /// ln p(y | f, Q, n)，Student-t，用未裁剪的 e 与原始 Q（规格 5.1：δ_level 重选用它）；缺失或 none 掩码时 nil。
    public let logPredictiveDensity: Double?
    /// 更新后的水平（第一块的第一个分量）。
    public let level: Double
    /// 更新后水平的方差 C[0, 0]（观测尺度，R-3-8）。
    public let levelVariance: Double
    /// d_t = y − a[0]，用更新前的先验水平（规格 5.4）；缺失或 none 掩码时 nil。
    public let deviationFromLevel: Double?

    /// R-3-5 采纳的 memberwise 初始化器。
    public init(forecastMean: Double,
                forecastScale: Double,
                forecastDF: Double,
                innovation: Double?,
                standardizedInnovation: Double?,
                robustWeight: Double,
                logPredictiveDensity: Double?,
                level: Double,
                levelVariance: Double,
                deviationFromLevel: Double?) {
        self.forecastMean = forecastMean
        self.forecastScale = forecastScale
        self.forecastDF = forecastDF
        self.innovation = innovation
        self.standardizedInnovation = standardizedInnovation
        self.robustWeight = robustWeight
        self.logPredictiveDensity = logPredictiveDensity
        self.level = level
        self.levelVariance = levelVariance
        self.deviationFromLevel = deviationFromLevel
    }
}
