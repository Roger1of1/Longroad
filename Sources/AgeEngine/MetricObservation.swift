import Foundation

/// 一个指标进入年龄引擎时的观测摘要（值 + 后验不确定性 + 样本数 + 是否过期）。
///
/// 由调用方（Task 4 周更器 / Task 11 结算）从卡尔曼后验或窗口统计构建；引擎不看原始序列。
public struct MetricObservation: Sendable, Equatable, Codable {
    /// 指标单位：VO2 max mL/kg/min、睡眠 RHR bpm、SRI 分、步速 m/s、SBP mmHg。
    public let value: Double
    /// 与 `value` 同单位的后验 SD；SRI 传周间样本 SD/√n，SBP 传 30 日样本 SD/√n（Task 4 区间传播用）。
    public let posteriorSD: Double
    /// 进入摘要的样本数（冷启动门控与 SD/√n 的 n）。
    public let sampleCount: Int
    /// 规格 6.4：VO2 max ≥4 周（`AgeParameters.Metric.VO2Max.staleAfterDays`）无合格样本 → 贡献标灰、years = 0。
    public let isStale: Bool

    /// 非有限值是调用方编程错误（与 `UserProfile` 同一原则）。
    public init(value: Double, posteriorSD: Double, sampleCount: Int, isStale: Bool = false) {
        precondition(value.isFinite, "value 必须是有限数")
        precondition(posteriorSD.isFinite && posteriorSD >= 0, "posteriorSD 必须是有限非负数")
        precondition(sampleCount >= 0, "sampleCount 不能为负")
        self.value = value
        self.posteriorSD = posteriorSD
        self.sampleCount = sampleCount
        self.isStale = isStale
    }
}
