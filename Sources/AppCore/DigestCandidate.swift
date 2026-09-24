import Foundation

/// 周报的一条候选发现（`WeeklyDigestPolicy.candidates(findings:)` 从 `finding` 事件得出）。
public struct DigestCandidate: Sendable, Equatable, Codable {
    /// `.longTerm` 或 `.behavior`。
    public let layer: NotificationLayer
    /// `FeatureKey.rawValue`。
    public let featureKey: String
    /// 恶化为 true；行为层恒为 true（只报坏方向，规格 7.3）。
    public let worsening: Bool
    /// 幅度比：长期层 |Δ| / MCID；行为层 |累计变化| / 实际意义阈。排序与长期层收紧都用它。
    public let magnitudeRatio: Double
    /// 行为层的 P(坏方向)（`BehaviorFinding.probabilityDeclining`）；长期层为 nil。
    public let probability: Double?
    /// 发现事件的记录时刻（候选窗与 4 周作废都按它）。
    public let recordedAt: Date

    public init(
        layer: NotificationLayer, featureKey: String, worsening: Bool, magnitudeRatio: Double, probability: Double?,
        recordedAt: Date
    ) {
        self.layer = layer
        self.featureKey = featureKey
        self.worsening = worsening
        self.magnitudeRatio = magnitudeRatio
        self.probability = probability
        self.recordedAt = recordedAt
    }
}
