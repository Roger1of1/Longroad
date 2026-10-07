import Foundation

/// 点开急性或周报通知进 app 时，场景上浮的一次性落点卡片的内容（阶段 6 裁定 R-P6-12）：通知的原标题与正文（与预约时同一个
/// `NotificationCopy.render`，按点开那一刻的 app 语言重新渲染）+ 有用 / 无关。不存、不成列表（规格 7.4「变化收件箱没有界面」）。
///
/// 由 `NotificationLandingResolver` 从送出时记下的 `NotificationRecord` 解析；组合根点开通知时留一份（`ScenePort.pendingLanding`），
/// 场景屏读到即取走（`consumeLanding()`）。锁定时场景屏直接丢弃，不留到解锁之后。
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
