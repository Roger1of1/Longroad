import AppCore
import AppPresentation
import SwiftUI

/// 引导的通知一页（Field Notebook 样稿 first-launch 第 8 页；阶段 6 第 3.2 节第六步）：「Longroad sends only three kinds.」，三条条目——
/// 负荷提醒（少见、随时）、每周小结（送达的星期与钟点按 `AppCoreConstants.Weekly` 印出来，不写死）、专注时的起身提醒
///（时间敏感）。页脚「Allow notifications」与「Not now」（`OnboardingModel.allowNotifications` / `deferNotifications`），一句「随时可以在
/// 设置里改」。Each kind is a card of its own (D-UI-15 v3, like Home's Notes entries), 12 pt apart under the title.
struct NotificationsStep: View {
    let model: OnboardingModel
    let context: OnboardingPageContext

    var body: some View {
        OnboardingPage(
            context: context,
            label: Text("onboarding.notifications.title"),
            identifier: AccessibilityID.Onboarding.step("notifications")
        ) {
            OnboardingTitle(
                title: Text("onboarding.notifications.title"),
                lead: Text("onboarding.notifications.lead"),
                focus: context.titleFocus
            )
            VStack(alignment: .leading, spacing: NotebookMetrics.pieceSpacing) {
                NotebookCard(seed: 2, top: 4, bottom: 4) {
                    OnboardingEntryRow(
                        mark: .pulse,
                        label: Text("onboarding.notifications.strain.label"),
                        stamp: Text("onboarding.notifications.strain.stamp"),
                        sentence: Text("onboarding.notifications.strain.detail")
                    )
                }
                NotebookCard(seed: 5, top: 4, bottom: 4) {
                    OnboardingEntryRow(
                        mark: .calendar,
                        label: Text("onboarding.notifications.weekly.label"),
                        stamp: weeklyStamp,
                        sentence: Text("onboarding.notifications.weekly.detail")
                    )
                }
                NotebookCard(seed: 11, top: 4, bottom: 4) {
                    OnboardingEntryRow(
                        mark: .walk,
                        label: Text("onboarding.notifications.focus.label"),
                        stamp: Text("onboarding.notifications.focus.stamp"),
                        sentence: Text("onboarding.notifications.focus.detail")
                    )
                }
            }
            .padding(.top, NotebookMetrics.onboardingCardLead)
        } foot: {
            Text("onboarding.laterInSettings")
                .notebookText(.fine)
                .fixedSize(horizontal: false, vertical: true)
            OnboardingActionRow {
                OnboardingPrimaryButton(model: model, title: "onboarding.notifications.allow")
                OnboardingNotNowButton(model: model)
            }
        }
    }

    /// 每周小结的送达时刻（样稿「Sun 8:00 PM」）：下一个送达星期的送达钟点，按界面语言的缩写星期与时刻印。算不出时不印。
    private var weeklyStamp: Text? {
        var components = DateComponents()
        components.weekday = AppCoreConstants.Weekly.deliveryWeekday
        components.hour = AppCoreConstants.Weekly.deliveryHour
        components.minute = 0
        let next: Date? = Calendar.current.nextDate(after: AppClock.now(), matching: components, matchingPolicy: .nextTime)
        guard let next else { return nil }
        return Text(next, format: .dateTime.weekday(.abbreviated).hour().minute())
    }
}
