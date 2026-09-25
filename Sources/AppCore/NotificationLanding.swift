import Foundation

/// 点开急性或周报通知进 app 时，场景上浮的一次性落点卡片的内容（阶段 6 裁定 R-P6-12）：通知的原标题与正文（与预约时同一个
/// `NotificationCopy.render`）+ 有用 / 无关。不存、不成列表（规格 7.4「变化收件箱没有界面」）。
///
/// Task 1 只给最小形状（跨车道契约）；解析（`NotificationLandingResolver`）与呈现在 Task 9 补全。
public struct NotificationLanding: Sendable, Equatable {
    /// 通知 id（`acute.<周期号>`、`weekly.<周序号>`）：「有用 / 无关」的反馈按它记。
    public let notificationID: String
    public let kind: NotificationKind
    public let title: String
    public let body: String

    public init(notificationID: String, kind: NotificationKind, title: String, body: String) {
        self.notificationID = notificationID
        self.kind = kind
        self.title = title
        self.body = body
    }
}
