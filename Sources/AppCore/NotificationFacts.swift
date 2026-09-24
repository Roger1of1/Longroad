import Foundation

/// 一条通知的四要素（规格 7.4：变了什么、有多确定、最可能的原因、一件事），结构化给出；文案由 `NotificationCopy` 渲染。
public struct NotificationFacts: Sendable, Equatable, Codable {
    /// 变了什么：哪一层。
    public let layer: NotificationLayer
    /// 变了什么：哪个特征（`FeatureKey.rawValue`）；只有周动作的周报为 nil。
    public let featureKey: String?
    /// 变了什么：方向。急性恒为 true（只看恶化）；只有周动作的周报为 nil。
    public let worsening: Bool?
    /// 有多确定：急性「连续 N 晚」越过当夜阈值（至少 2，规格 7.1 的确认要连续两夜）。周报为 nil。
    public let consecutiveNights: Int?
    /// 有多确定：周报「N 周累计」（8）。急性为 nil。
    public let windowWeeks: Int?
    /// 最可能的原因；长期 / 行为发现找不到方向相符的协变量时为 nil。
    public let cause: CauseHint?
    /// 一件事（周动作的文本，ActionEngine 以后给；现在恒 nil）。
    public let action: String?

    public init(
        layer: NotificationLayer, featureKey: String?, worsening: Bool?, consecutiveNights: Int?, windowWeeks: Int?,
        cause: CauseHint?, action: String?
    ) {
        self.layer = layer
        self.featureKey = featureKey
        self.worsening = worsening
        self.consecutiveNights = consecutiveNights
        self.windowWeeks = windowWeeks
        self.cause = cause
        self.action = action
    }
}
