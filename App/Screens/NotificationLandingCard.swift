import AppCore
import SwiftUI

/// 通知落点卡片（阶段 6 裁定 R-P6-12）：点开急性或周报通知进 app 时浮在场景上方——原标题与正文（`NotificationCopy.render` 按此刻的
/// app 语言重新渲染）+ Useful / Not Relevant（记反馈后收起）+ 关闭（不记反馈）。不存、不成列表（规格 7.4「变化收件箱没有界面」）。
/// 锁定时不显示（模型丢弃）。用系统材质，不用自定义玻璃（R-P6-5 的两处之外）。
///
/// 跨车道视图桩（Task 1）：init 签名经地基闸冻结，Task 9 只填 body 与私有成员。`onFeedback` 的参数为 true = 有用。
struct NotificationLandingCard: View {
    let landing: NotificationLanding
    let onFeedback: (Bool) -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: landing.title)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: ChromeMetrics.itemSpacing)
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.footnote.bold())
                        .frame(minWidth: ChromeMetrics.minimumHitTarget, minHeight: ChromeMetrics.minimumHitTarget)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .accessibilityLabel("common.close")
                .accessibilityIdentifier(AccessibilityID.Scene.landingDismiss)
            }
            Text(verbatim: landing.body)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            Text("landing.question")
                .font(.footnote)
                .foregroundStyle(.secondary)
            HStack(spacing: ChromeMetrics.itemSpacing) {
                Button {
                    onFeedback(true)
                } label: {
                    Text("landing.useful")
                        .frame(maxWidth: .infinity)
                }
                .accessibilityIdentifier(AccessibilityID.Scene.landingUseful)
                Button {
                    onFeedback(false)
                } label: {
                    Text("landing.notRelevant")
                        .frame(maxWidth: .infinity)
                }
                .accessibilityIdentifier(AccessibilityID.Scene.landingNotRelevant)
            }
            .buttonStyle(.bordered)
        }
        .padding()
        .background(.regularMaterial, in: .rect(cornerRadius: ChromeMetrics.cornerRadius))
        .privacySensitive()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Scene.landingCard)
    }
}

#if DEBUG
#Preview("落点卡片") {
    NotificationLandingCard(
        landing: NotificationLanding(
            notificationID: "weekly.1", kind: .weekly, title: "Your week",
            body: "Your sleeping resting heart rate has been a little higher over the past few weeks."
        ),
        onFeedback: { _ in }, onDismiss: {}
    )
    .padding()
}
#endif
