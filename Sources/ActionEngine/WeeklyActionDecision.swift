import Foundation
import VitalsCore

/// 一周至多一条的周动作决定（规格 8.3「周动作每周最多一条」）：交给周报口（`WeeklyDigestPolicy.select(… weeklyAction:)`）。
///
/// 语言中立（阶段 5 copy-en）：只带动作与措辞序号，文字由 `text(_:)` 按语言渲染。旧缓存（App Group 的 `"action.weeklyCache"`）
/// 里的 `"text"` 键解码时忽略。
public struct WeeklyActionDecision: Sendable, Equatable, Codable {
    public let weekIndex: Int
    public let deliverAt: Date
    /// `.weeklyAerobic` 或 nil（本周不给 W）。
    public let action: ActionID?
    /// 措辞序号；不给 W 时为 0。
    public let variant: Int
    /// 本周成立的 W 来源（`aerobicDecline`、`vo2Stale`，按 `TriggerSource.allCases` 序；与冷启动是否开放无关）。
    public let sources: [TriggerSource]
    /// 被挡下的 W（至多一条）：冷启动、急性、周冷却。
    public let blocked: [BlockedCandidate]

    public init(
        weekIndex: Int, deliverAt: Date, action: ActionID?, variant: Int, sources: [TriggerSource],
        blocked: [BlockedCandidate]
    ) {
        self.weekIndex = weekIndex
        self.deliverAt = deliverAt
        self.action = action
        self.variant = variant
        self.sources = sources
        self.blocked = blocked
    }

    /// 周报「一件事」在 `language` 下的文案；不给 W 时为 nil。
    public func text(_ language: CopyLanguage) -> String? {
        action.flatMap { ActionCopy.render($0, parameters: .none, variant: variant, language: language) }
    }
}
