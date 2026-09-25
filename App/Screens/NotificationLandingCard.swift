import AppCore
import SwiftUI

/// 通知落点卡片（阶段 6 裁定 R-P6-12）：原标题与正文 + Useful / Not Relevant（记反馈后收起）+ 关闭（不记反馈）。
///
/// 跨车道视图桩（Task 1）：init 签名经地基闸冻结，Task 9 只改 body 与私有成员。`onFeedback` 的参数为 true = 有用。
struct NotificationLandingCard: View {
    let landing: NotificationLanding
    let onFeedback: (Bool) -> Void
    let onDismiss: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label {
                Text(verbatim: "Notification")
            } icon: {
                Image(systemName: "bell.badge")
            }
        }
        .accessibilityIdentifier(AccessibilityID.Scene.landingCard)
    }
}
