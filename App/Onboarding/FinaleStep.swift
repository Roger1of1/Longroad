import SwiftUI

/// 引导的最后一屏（阶段 6 第 3.2 节第八步；规格 14 冷启动的定性说法、10.6 免责）：前几周小人是线稿、约一个月后坡度按你自己的常态画、
/// 数据攒够之后点小人才有年龄行……不给天数与门槛数字（细节在方法页）。来源中立（R-P6-36）：第一张画等的是「明早的数据」，不是某块表的打分。
/// 「Get Started」在底部操作栏（`OnboardingModel.finish`，只调一次）。
struct FinaleStep: View {

    var body: some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.sectionSpacing) {
            OnboardingHeader(title: "onboarding.finale.title", lead: "onboarding.finale.lead")
            VStack(alignment: .leading, spacing: ChromeMetrics.sectionSpacing) {
                milestone("onboarding.finale.tomorrow.title", detail: "onboarding.finale.tomorrow.body")
                milestone("onboarding.finale.weeks.title", detail: "onboarding.finale.weeks.body")
                milestone("onboarding.finale.month.title", detail: "onboarding.finale.month.body")
                milestone("onboarding.finale.later.title", detail: "onboarding.finale.later.body")
            }
            Disclaimer()
        }
    }

    /// 时间线上的一段：什么时候（小标题）+ 那时会看到什么。
    private func milestone(_ title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing / 3) {
            Text(title)
                .font(.subheadline)
                .bold()
                .accessibilityAddTraits(.isHeader)
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(ChromeColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
