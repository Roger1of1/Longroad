import AppPresentation
import SceneRendering
import SwiftUI

/// 价值说明的一页（阶段 6 第 3.2 节第 1 步、裁定 R-P6-21）：一张**示例**场景（`SceneSamples` + `SceneView`，静态的中号组件画法，
/// 左上角标「Example」）+ 标题 + 一句说明；第三页另有一句「走动节奏会变、app 借此学出什么适合你、可在设置里关」。
/// 字都是 `onboarding.tour.*`（无数字，第 4 节第 6 条）；示例的语义参数在 `TourPage`。
struct TourPageView: View {
    let page: TourPage

    var body: some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.sectionSpacing) {
            example
            OnboardingHeader(title: titleKey, lead: bodyKey)
            if page == .focus {
                FootnoteText("onboarding.tour.focus.experiment")
            }
        }
    }

    /// 示例场景：读屏读「Example」与场景旁白（`SceneView` 自带）。
    private var example: some View {
        SceneView(
            parameters: SceneSamples.parameters(
                slope: page.sampleSlope,
                position: page.samplePosition,
                weather: page.sampleWeather,
                posture: page.samplePosture
            ),
            context: .widget(.systemMedium)
        )
        .aspectRatio(SceneCanvas.systemMedium.referenceSize, contentMode: .fit)
        .clipShape(.rect(cornerRadius: ChromeMetrics.cornerRadius))
        .overlay(alignment: .topLeading) {
            Text("onboarding.tour.example")
                .font(.caption)
                .bold()
                .padding(.horizontal, ChromeMetrics.itemSpacing / 2)
                .padding(.vertical, ChromeMetrics.itemSpacing / 4)
                .background(.regularMaterial, in: .capsule)
                .padding(ChromeMetrics.itemSpacing / 2)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(AccessibilityID.Onboarding.tourExample)
    }

    private var titleKey: LocalizedStringKey {
        switch page {
        case .slope: "onboarding.tour.slope.title"
        case .weather: "onboarding.tour.weather.title"
        case .focus: "onboarding.tour.focus.title"
        }
    }

    private var bodyKey: LocalizedStringKey {
        switch page {
        case .slope: "onboarding.tour.slope.body"
        case .weather: "onboarding.tour.weather.body"
        case .focus: "onboarding.tour.focus.body"
        }
    }
}
