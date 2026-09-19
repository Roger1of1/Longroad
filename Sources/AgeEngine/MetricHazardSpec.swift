import Foundation

/// 规格 6.3 HR 表一行的结构化表示（`AgeParameters.Metric` 的伴生类型）：
/// 每单位 HR 与其 95% CI、单位大小、基础权重、三集合保留比、输入截断区间。
///
/// 参照点不在这里：VO2 max 参照来自 HUNT 常模（按年龄性别）、睡眠 RHR 按性别并可被覆盖，
/// 由 `BaselineAgeCalculator.reference(for:profile:)` 统一给出。
public struct MetricHazardSpec: Sendable, Equatable {
    /// 每 +1 个 `unitSize` 的风险比（规格 6.3「每单位 HR」）。
    public let hazardRatioPerUnit: Double
    /// 上述 HR 的 95% CI（Task 4 区间传播用）。
    public let hazardRatioCI: ClosedRange<Double>
    /// HR 单位对应多少个指标单位：RHR 10 bpm、SRI 10 分、步速 0.1 m/s、SBP 20 mmHg；
    /// VO2 max 为 1 MET（deviation 先经 `metPerMLKgMin` 换成 MET 再乘）。
    public let unitSize: Double
    /// 与年龄无关的基础权重 w（步速与 SBP 的年龄修正在 `BaselineAgeCalculator.weight(for:profile:)`）。
    public let baseWeight: Double
    /// 保留比 r 的三集合。
    public let retention: RetentionTriple
    /// 输入值的允许区间；超出即截断（规格 6.3 各行「截断」）。
    public let clampRange: ClosedRange<Double>

    public init(
        hazardRatioPerUnit: Double,
        hazardRatioCI: ClosedRange<Double>,
        unitSize: Double,
        baseWeight: Double,
        retention: RetentionTriple,
        clampRange: ClosedRange<Double>
    ) {
        precondition(hazardRatioPerUnit > 0 && hazardRatioPerUnit.isFinite, "HR 必须是正有限数")
        precondition(hazardRatioCI.contains(hazardRatioPerUnit), "HR 点估计必须落在 CI 内")
        precondition(unitSize > 0, "单位大小必须为正")
        precondition(baseWeight >= 0 && baseWeight <= 1, "权重必须在 [0, 1]")
        self.hazardRatioPerUnit = hazardRatioPerUnit
        self.hazardRatioCI = hazardRatioCI
        self.unitSize = unitSize
        self.baseWeight = baseWeight
        self.retention = retention
        self.clampRange = clampRange
    }
}
