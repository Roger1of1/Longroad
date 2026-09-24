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
    /// 发现事件的记录时刻（写库时刻）。「上次周报之后」按它：之后才记下的发现没进过任何一期周报。
    public let recordedAt: Date
    /// 发现所在周期的开始时刻（`EngineFindingEvent.cycleStart`）——「4 周作废」按它判龄（阶段 4 收口）：首次回填的全量重放
    /// 此刻才写下 90 天历史里的发现，按记录时刻判龄会把 5–12 周前的发现当成新的推出去。不知道时（旧事件、周期号查不到）等于 `recordedAt`。
    public let occurredAt: Date

    /// `occurredAt` 缺省 = `recordedAt`（与阶段 4 收口之前的判龄相同）。
    public init(
        layer: NotificationLayer, featureKey: String, worsening: Bool, magnitudeRatio: Double, probability: Double?,
        recordedAt: Date, occurredAt: Date? = nil
    ) {
        self.layer = layer
        self.featureKey = featureKey
        self.worsening = worsening
        self.magnitudeRatio = magnitudeRatio
        self.probability = probability
        self.recordedAt = recordedAt
        self.occurredAt = occurredAt ?? recordedAt
    }
}
