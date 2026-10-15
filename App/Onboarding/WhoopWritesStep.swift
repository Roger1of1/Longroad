import AppCore
import AppPresentation
import SwiftUI

/// 引导的「重复的步数」一页（Field Notebook 样稿 first-launch 第 7 页；规格 4.4、10.7；只在检测到 WHOOP 往健康写步数时出现）：
/// 标题与导语（Longroad 只认 Apple Watch 与 iPhone 的步数，健康 app 的总数会重复计数），「Which steps Longroad counts」——
/// Apple Watch、iPhone 认，WHOOP（也写锻炼）不认——与「To turn it off」的三步。页脚 Continue 与「Open Health」。没有警告三角：
/// 这是一页说明，不是报错。
struct WhoopWritesStep: View {
    let model: OnboardingModel
    let context: OnboardingPageContext

    @Environment(\.openURL) private var openURL

    var body: some View {
        OnboardingPage(
            context: context,
            label: Text("onboarding.whoopWrites.label"),
            identifier: AccessibilityID.Onboarding.step("whoopWrites")
        ) {
            OnboardingTitle(title: Text("onboarding.whoopWrites.title"), lead: Text("onboarding.whoopWrites.lead"), focus: context.titleFocus)
            OnboardingSectionHead(title: Text("onboarding.whoopWrites.countedTitle"))
            countedList
            OnboardingSectionHead(title: Text("onboarding.whoopWrites.howTitle"))
            OnboardingNumberedSteps(steps: [
                Text("onboarding.whoopWrites.how1"),
                Text("onboarding.whoopWrites.how2"),
                Text("onboarding.whoopWrites.how3"),
            ])
        } foot: {
            OnboardingActionRow {
                OnboardingPrimaryButton(model: model, title: "common.continue")
                if let health = URL(string: AppCoreConstants.Links.health) {
                    Button {
                        openURL(health)
                    } label: {
                        Text("onboarding.whoopWrites.openHealth")
                    }
                    .buttonStyle(.notebookSecondary)
                }
            }
        }
    }

    private var countedList: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rectangle()
                .fill(NotebookColor.rule.color)
                .frame(height: NotebookMetrics.hairline)
                .padding(.leading, NotebookMetrics.textLeading)
                .padding(.trailing, 22)
                .accessibilityHidden(true)
            OnboardingCountedRow(
                name: Text("onboarding.whoopWrites.appleWatch"),
                note: nil,
                verdict: Text("onboarding.whoopWrites.counted"),
                isCounted: true
            )
            OnboardingCountedRow(name: Text("onboarding.whoopWrites.iphone"), note: nil, verdict: Text("onboarding.whoopWrites.counted"), isCounted: true)
            OnboardingCountedRow(
                name: Text("onboarding.whoopWrites.whoop"),
                note: Text("onboarding.whoopWrites.alsoWorkouts"),
                verdict: Text("onboarding.whoopWrites.notCounted"),
                isCounted: false
            )
        }
    }
}
