import Foundation

/// 点开急性或周报通知进 app 时，场景上浮的一次性落点卡片的内容（阶段 6 裁定 R-P6-12）：通知的原标题与正文（与预约时同一个
/// `NotificationCopy.render`，按点开那一刻的 app 语言重新渲染；R3 改写过的急性通知换成改写后的那一版）+ 有用 / 无关。
/// 不存、不成列表（规格 7.4「变化收件箱没有界面」）。
///
/// 由 `NotificationLandingResolver` 从送出时记下的 `NotificationRecord` 解析；组合根点开通知时留一份（`ScenePort.pendingLanding`），
/// 场景屏读到即取走（`consumeLanding()`）。锁定时场景屏直接丢弃，不留到解锁之后。
public struct NotificationLanding: Sendable, Equatable {
    /// 通知 id（`acute.<周期号>`、`weekly.<周序号>`）：「有用 / 无关」的反馈按它记。
    public let notificationID: String
    public let kind: NotificationKind
    public let title: String
    public let body: String
    /// 这条急性通知已被 R3 改写（规格 7.1；「更新：短暂的变化，已回稳」since decision 12, F5）：标题与正文是改写后的那一版，不是送出时的原文。
    public let isRevised: Bool

    public init(notificationID: String, kind: NotificationKind, title: String, body: String, isRevised: Bool = false) {
        self.notificationID = notificationID
        self.kind = kind
        self.title = title
        self.body = body
        self.isRevised = isRevised
    }
}
