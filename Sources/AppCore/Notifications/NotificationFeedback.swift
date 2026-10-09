import Foundation

/// 一次「有用 / 无关」反馈（规格 7.4：通知自带两个动作，滚动估 PPV）。`notificationFeedback` 事件的 detail（`CanonicalJSON`）。
public struct NotificationFeedback: Sendable, Equatable, Codable {
    /// 被反馈的那条通知（`NotificationRecord.id`）。
    public let notificationID: String
    /// 那条通知的层（收紧按层）。
    public let layer: NotificationLayer
    public let useful: Bool
    /// 反馈时刻（收紧的时间序与 56 天间隔按它）。
    public let at: Date

    public init(notificationID: String, layer: NotificationLayer, useful: Bool, at: Date) {
        self.notificationID = notificationID
        self.layer = layer
        self.useful = useful
        self.at = at
    }
}
