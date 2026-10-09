import Foundation

/// 单个特征当日的 DLM 输出（契约「引擎快照与每日输出」）。由 `EngineRunner` 从 `DLMStep` 与更新后的状态汇总；
/// 五个数都保证有限（R-2-2：非有限的日子该特征没有输出）。
public struct FeatureDailyOutput: Sendable, Equatable, Codable {
    /// 更新后的水平（`DLMStep.level`）。冻结日（`regressionOnly`）是折扣先验的水平，与前一日相同。
    public let level: Double
    /// 水平的 90% 可信区间：level ± t_{0.95, n_t} · √levelVariance（`EngineParameters.Runner.levelIntervalCredibleLevel`）。
    /// 冻结日的 `levelVariance` 是折扣先验 R[0,0]（不收缩），区间比前一日略宽——画区间时不是异常。
    public let levelInterval: ClosedRange<Double>
    /// d_t = y − 先验水平；缺失 nil。
    public let deviationFromLevel: Double?
    /// e_t / √Q，已裁剪 ±3；缺失 nil。
    public let standardizedInnovation: Double?
    /// 一步预测对数似然（Student-t）；缺失 nil。
    public let logPredictiveDensity: Double?

    public init(
        level: Double,
        levelInterval: ClosedRange<Double>,
        deviationFromLevel: Double?,
        standardizedInnovation: Double?,
        logPredictiveDensity: Double?
    ) {
        self.level = level
        self.levelInterval = levelInterval
        self.deviationFromLevel = deviationFromLevel
        self.standardizedInnovation = standardizedInnovation
        self.logPredictiveDensity = logPredictiveDensity
    }
}
