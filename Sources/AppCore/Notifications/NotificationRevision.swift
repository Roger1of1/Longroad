import Foundation

/// 已推送的急性通知被改写为「更新：短暂的变化，已回稳」（decision 12, F5；规格 7.1 R3：R2 推送后第 3–4 夜全部通道回到带内，该簇改标 TRANSIENT_IMMUNE，
/// 通知历史改写）。`notificationRevised` 事件的 detail（`CanonicalJSON`）。不推送；点开那条通知时落点卡片显示改写后的一版
///（`NotificationLandingResolver`，文案 `NotificationCopy.renderRevision`）。
public struct NotificationRevision: Sendable, Equatable, Codable {
    /// 被改写的那条急性通知（`NotificationRecord.id`）。
    public let notificationID: String
    /// 那条通知的红夜行下标。
    public let dayIndex: Int
    /// 改标（`ContextLabel.rawValue`，目前只有 `"TRANSIENT_IMMUNE"`）。
    public let label: String
    public let revisedAt: Date

    public init(notificationID: String, dayIndex: Int, label: String, revisedAt: Date) {
        self.notificationID = notificationID
        self.dayIndex = dayIndex
        self.label = label
        self.revisedAt = revisedAt
    }
}
