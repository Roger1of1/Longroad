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
    /// 一件事的**旧文字**（阶段 5 copy-en 之前的记录存的是渲染好的中文周动作）。新记录恒为 nil：一件事由 `actionID` +
    /// `actionVariant` 在渲染时按语言给出（`weeklyActionText(_:)`，裁定 R-P5-A5）。
    public let action: String?
    /// 一件事是哪条动作（`ActionID.rawValue`，周动作为 "W"；阶段 4b Task 16）：W 的周冷却与措辞轮换只数送出的周报里带它的那些，
    /// 只有 W 的周报的反馈据它改落 `actionFeedback`（裁定 R-A18）。没有周动作为 nil；这一版之前落的记录没有这个键，解出 nil
    ///（合成的解码对可选属性走 `decodeIfPresent`）。
    public let actionID: String?
    /// 一件事的措辞序号（周动作 W 的 variant；阶段 5 copy-en，裁定 R-P5-A5）。没有周动作、或这一版之前的记录为 nil
    ///（旧记录按文字对回，`weeklyActionVariant`）。
    public let actionVariant: Int?
    /// What changed, acute only: the secondary channel the confirmation layer's gate saw (`FeatureKey.rawValue`,
    /// `respiratoryRate` or `skinTemp`; spec 7.1, decision 12 F4), which the push names after sleeping heart rate. nil when the
    /// nights at hand show none, for the weekly summary, and in every record from before 1 November 2026: nil is not encoded
    /// (`encodeIfPresent`), so such records keep their bytes, and they decode with nil (`decodeIfPresent`).
    public let secondaryChannel: String?

    /// `actionID`、`actionVariant` 放在最后且缺省 nil：急性与没有周动作的周报不必改调用点；写它们的只有 `WeeklyDigestPolicy.select`。
    /// `secondaryChannel` follows them, also nil by default; only `AcutePushPolicy.decide` writes it.
    public init(
        layer: NotificationLayer, featureKey: String?, worsening: Bool?, consecutiveNights: Int?, windowWeeks: Int?,
        cause: CauseHint?, action: String?, actionID: String? = nil, actionVariant: Int? = nil, secondaryChannel: String? = nil
    ) {
        self.layer = layer
        self.featureKey = featureKey
        self.worsening = worsening
        self.consecutiveNights = consecutiveNights
        self.windowWeeks = windowWeeks
        self.cause = cause
        self.action = action
        self.actionID = actionID
        self.actionVariant = actionVariant
        self.secondaryChannel = secondaryChannel
    }
}
