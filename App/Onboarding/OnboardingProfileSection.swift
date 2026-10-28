import AppCore
import AppPresentation
import SwiftUI

/// 引导的「About you」（Field Notebook 样稿 first-launch 第 6 页；阶段 6 第 3.2 节第四步、裁定 R-P6-16）：性别、出生年份（读自健康 app、
/// 只读，名字后面一个「From Health」小注；`ProfileFactRows`，与设置的「You」页同一个组件，这里每行挂页边记号）、地区（寿命表与公共假日；
/// 缺省跟随这台 iPhone 并写明解析结果；整行是一个按钮，点开选地区的半高弹层 `RegionSheet`，与设置同一个）。没填时有「Add details in Health ›」。
/// VO2 校准不放引导（在设置）。
///
/// A section of the Apple Health page since 23 October 2026 (it was a page of its own; Roger: onboarding cut to 5–6 pages): a
/// small-caps head 「About you」, then the rows. The page's lead and footnote are gone: each fact row already says 「From Health」
/// and the region row says what the region is for. The facts are read from Health only after that page's request
/// (`showsFacts`); until then they say 「Not read yet」, which is true, rather than 「Not set in Health」 for a sex and birth year
/// the app may simply not be allowed to read yet. The container carries `onboarding.step.profile`, the identifier of the old
/// page, so `-DVStep profile`, the audit and the screenshot tour still find it.
///
/// 模型是设置「You」页同一个（`ProfileSettingsModel`：地区每改一次经 `updateProfileSettings` 写一次，读档案只在还没读过时读）。
///
/// On a card of its own (D-UI-15 v3; 28 October 2026), opened by the head; the rows are ruled between them, and the card hides
/// the rule at its foot (under the region row, or the last point of 「Add details in Health ›」, which has room to spare). Pressed,
/// the region row washes inside the card.
struct OnboardingProfileSection: View {
    let profile: ProfileSettingsModel
    /// Health's read access has been requested on this device (HealthKit never says whether it was granted): show what Health
    /// gave and read it if it was not read yet.
    let showsFacts: Bool
    @Binding var showsRegion: Bool

    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL

    var body: some View {
        NotebookCard(seed: 5, top: 14, bottom: 4, endsWithRuledRow: true) {
            OnboardingSectionHead(title: Text("onboarding.profile.title"))
            NotebookRule()
            ProfileFactRows(facts: showsFacts ? profile.healthFacts : nil, showsMarks: true)
            regionRow
            if let healthLink {
                Button {
                    openURL(healthLink)
                } label: {
                    Text("settings.profile.openHealth")
                }
                .buttonStyle(.notebookLink(.regular, showsChevron: true))
                .padding(.top, 8)
                .padding(.leading, NotebookMetrics.textLeading - 6)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Onboarding.step("profile"))
        .task(id: showsFacts) {
            guard showsFacts else { return }
            await profile.loadFactsIfNeeded()
        }
    }

    /// 「Add details in Health ›」: only once the facts are shown and Health lacks some of them.
    private var healthLink: URL? {
        guard showsFacts, profile.facts.needsHealthDetails else { return nil }
        return URL(string: AppCoreConstants.Links.health)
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
