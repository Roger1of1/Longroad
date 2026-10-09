import SwiftUI

/// 引导的通知一步（阶段 6 第 3.2 节第六步）：说清三类通知——负荷提醒（随时、少见）、每周日晚一条小结、专注时的起身提醒（时间敏感）。
/// 「Allow Notifications」/「Not Now」在底部操作栏（`OnboardingModel.allowNotifications` / `deferNotifications`）；Not Now 之后设置里可开。
struct NotificationsStep: View {

    var body: some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.sectionSpacing) {
            OnboardingHeader(title: "onboarding.notifications.title", lead: "onboarding.notifications.lead")
            VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing) {
                PointLabel("onboarding.notifications.strain", systemImage: "bolt.heart")
                PointLabel("onboarding.notifications.weekly", systemImage: "calendar")
                PointLabel("onboarding.notifications.focus", systemImage: "figure.stand")
            }
            FootnoteText("onboarding.laterInSettings")
        }
    }
}
