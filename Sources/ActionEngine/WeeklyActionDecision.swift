import Foundation

/// 一周至多一条的周动作决定（规格 8.3「周动作每周最多一条」）：交给周报口（`WeeklyDigestPolicy.select(… weeklyAction:)`）。
public struct WeeklyActionDecision: Sendable, Equatable, Codable {
    public let weekIndex: Int
    public let deliverAt: Date
    /// `.weeklyAerobic` 或 nil（本周不给 W）。
    public let action: ActionID?
    /// 措辞序号；不给 W 时为 0。
    public let variant: Int
    /// 周报「一件事」的文案；不给 W 时为 nil。
    public let text: String?
    /// 本周成立的 W 来源（`aerobicDecline`、`vo2Stale`，按 `TriggerSource.allCases` 序；与冷启动是否开放无关）。
    public let sources: [TriggerSource]
    /// 被挡下的 W（至多一条）：冷启动、急性、周冷却。
    public let blocked: [BlockedCandidate]

    public init(
        weekIndex: Int, deliverAt: Date, action: ActionID?, variant: Int, text: String?, sources: [TriggerSource],
        blocked: [BlockedCandidate]
    ) {
        self.weekIndex = weekIndex
        self.deliverAt = deliverAt
        self.action = action
        self.variant = variant
        self.text = text
        self.sources = sources
        self.blocked = blocked
    }
}
