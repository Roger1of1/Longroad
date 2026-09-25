import Foundation

/// 一个指标进入年龄引擎时的观测摘要（值 + 后验不确定性 + 是否过期）。
///
/// 由调用方（Task 4 周更器 / Task 11 结算）从卡尔曼后验或窗口统计构建；引擎不看原始序列。
/// 样本数不在这里：冷启动门控走 Ingestion 的 `CalibrationGateInputs`，SD/√n 的 n 由调用方折进 `posteriorSD`。
public struct MetricObservation: Sendable, Equatable, Codable {
    /// 指标单位：VO2 max mL/kg/min、睡眠 RHR bpm、SRI 分、步速 m/s、SBP mmHg。
    public let value: Double
    /// 与 `value` 同单位的后验 SD；SRI 传周间样本 SD/√n，SBP 传 30 日样本 SD/√n（Task 4 区间传播用）。
    public let posteriorSD: Double
    /// 规格 6.4：VO2 max ≥4 周（`AgeParameters.Metric.VO2Max.staleAfterDays`）无合格样本 → 贡献标灰、years = 0、不进区间。
    /// 3.3.0 起（实地核对 1，Ingestion 的 `AgeInputsBuilder`）同样用于观测不够的 DLM 水平：步速近 8 周不足 4 周有样本、睡眠 RHR 近 28 行无观测。
    public let isStale: Bool

    /// 非有限值是调用方编程错误（与 `UserProfile` 同一原则）。
    public init(value: Double, posteriorSD: Double, isStale: Bool = false) {
        precondition(value.isFinite, "value 必须是有限数")
        precondition(posteriorSD.isFinite && posteriorSD >= 0, "posteriorSD 必须是有限非负数")
        self.value = value
        self.posteriorSD = posteriorSD
        self.isStale = isStale
    }
}
