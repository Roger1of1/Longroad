import AppCore
import AppPresentation
import SwiftUI

/// 引导的「About you」一页（Field Notebook 样稿 first-launch 第 6 页；阶段 6 第 3.2 节第四步、裁定 R-P6-16）：性别、出生年份（读自健康 app、
/// 只读，名字后面一个「From Health」小注；`ProfileFactRows`，与设置的「You」页同一个组件，这里每行挂页边记号）、地区（寿命表与公共假日；
/// 缺省跟随这台 iPhone 并写明解析结果；整行是一个按钮，点开选地区的半高弹层 `RegionSheet`，与设置同一个）。没填时有「Add details in Health ›」。
/// 一句小字说要改去健康 app 改、地区管什么。页脚 Continue。VO2 校准不放引导（在设置）。
///
/// 模型是设置「You」页同一个（`ProfileSettingsModel`：地区每改一次经 `updateProfileSettings` 写一次，读档案只在还没读过时读）。
struct OnboardingProfileStep: View {
    @State private var profile: ProfileSettingsModel
    @State private var showsRegion = false
    let model: OnboardingModel
    let context: OnboardingPageContext

    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL

    init(profile: ProfileSettingsModel, model: OnboardingModel, context: OnboardingPageContext) {
        _profile = State(initialValue: profile)
        self.model = model
        self.context = context
    }

    var body: some View {
        OnboardingPage(context: context, label: Text("onboarding.profile.title"), identifier: AccessibilityID.Onboarding.step("profile")) {
            OnboardingTitle(title: Text("onboarding.profile.title"), lead: Text("onboarding.profile.lead"), focus: context.titleFocus)
            NotebookRule()
                .padding(.top, 12)
            ProfileFactRows(facts: profile.healthFacts, showsMarks: true)
            regionRow
            if profile.facts.needsHealthDetails, let health = URL(string: AppCoreConstants.Links.health) {
                Button {
                    openURL(health)
                } label: {
                    Text("settings.profile.openHealth")
                }
                .buttonStyle(.notebookLink(.regular, showsChevron: true))
                .padding(.top, 8)
                .padding(.leading, NotebookMetrics.textLeading - 6)
            }
            Text("onboarding.profile.footer")
                .notebookText(.fine)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14)
                .padding(.leading, NotebookMetrics.textLeading)
                .padding(.trailing, 24)
        } foot: {
            OnboardingActionRow {
                OnboardingPrimaryButton(model: model, title: "common.continue")
            }
        }
        .task {
            await profile.loadFactsIfNeeded()
        }
        .sheet(isPresented: $showsRegion) {
            RegionSheet(selection: $profile.region)
        }
    }

    /// 地区一行：名字「Region」+ 小注「life tables & holidays」，值是钢笔蓝的地区名（能点），右箭头；点开选地区的弹层。
    private var regionRow: some View {
        RuledRow(
            mark: .globe,
            title: Text("settings.region.title"),
            note: Text("settings.region.stamp"),
            showsChevron: true,
            action: { showsRegion = true }
        ) {
            RegionLabel.text(for: profile.region, locale: locale)
                .notebookText(.secondary, color: .pen)
        }
        .accessibilityIdentifier(AccessibilityID.Settings.regionPicker)
    }
}
