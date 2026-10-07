import SwiftUI

/// 引导的通知一步（阶段 6 第 3.2 节第六步）：说清三类通知——负荷提醒（随时、少见）、每周日晚一条小结、专注时的起身提醒（时间敏感）。
/// 「Allow Notifications」/「Not Now」在底部操作栏（`OnboardingModel.allowNotifications` / `deferNotifications`）；Not Now 之后设置里可开。
struct NotificationsStep: View {

    var body: some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.sectionSpacing) {
            OnboardingHeader(title: "onboarding.notifications.title", lead: "onboarding.notifications.lead")
            VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing) {
                kind("onboarding.notifications.strain", systemImage: "bolt.heart")
                kind("onboarding.notifications.weekly", systemImage: "calendar")
                kind("onboarding.notifications.focus", systemImage: "figure.stand")
            }
            FootnoteText("onboarding.laterInSettings")
        }
    }

    /// 一类通知：符号只作点缀（读屏只读字）。
    private func kind(_ key: LocalizedStringKey, systemImage: String) -> some View {
        Label {
            Text(key)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(ChromeColors.secondaryText)
                .accessibilityHidden(true)
        }
    }
}
