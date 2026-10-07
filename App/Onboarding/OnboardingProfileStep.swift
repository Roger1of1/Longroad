import AppCore
import AppPresentation
import SwiftUI

/// 引导的档案一步（阶段 6 第 3.2 节第四步、裁定 R-P6-16）：性别、出生年份（读自健康 app、只读；没填给去健康 app 填写的入口）与地区
///（寿命表与公共假日；缺省跟随这台 iPhone 并写明解析结果）。VO2 校准不放引导（在设置）。
///
/// 嵌设置「You」页同一套件（`ProfileFactsView`、`RegionPicker`，车道 B 填实）与同一个模型（`ProfileSettingsModel`：地区每改一次经
/// `updateProfileSettings` 写一次，读档案只在还没读过时读）。
struct OnboardingProfileStep: View {
    @State private var model: ProfileSettingsModel

    init(model: ProfileSettingsModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.sectionSpacing) {
            OnboardingHeader(title: "onboarding.profile.title", lead: "onboarding.profile.lead")
            VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing) {
                ProfileFactsView(facts: model.healthFacts)
                if model.facts.needsHealthDetails, let health = URL(string: AppCoreConstants.Links.health) {
                    Link("settings.profile.openHealth", destination: health)
                }
            }
            VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing) {
                RegionPicker(selection: $model.region)
                FootnoteText("settings.region.footer")
            }
        }
        .task {
            await model.loadFactsIfNeeded()
        }
    }
}
