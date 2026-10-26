import AppPresentation
import SceneRendering
import SwiftUI

/// 价值说明（Field Notebook 样稿 first-launch「The picture」；阶段 6 第 3.2 节第 1 步、裁定 R-P6-21；D-UI-10 第 17 条）。
///
/// One page since 23 October 2026 (it was three; Roger: onboarding cut to 5–6 pages, "too much text and a flat hierarchy"):
/// 胶带固定的一张**示例**场景（`TourExample`，左上角「Example」，两处铅笔旁注）→ 标题与一句导语 → three rows, one per thing the
/// picture shows (`TourPage`): the slope (「The slope is today's resistance」 and the four tiers, the example's tier pencil-circled),
/// the sky (「The sky is the next few hours」 and the three skies) and focus (「Start focus, then take a walk」 and read → walk) →
/// 一句小字「走动节奏会变、app 借此学出什么适合你、可在设置里关」。页脚只有 Continue。The three pages' two-sentence bodies are gone:
/// the cells under each row say the same in a word each.
///
/// 坡度说 resistance（A9）、天空说「next few hours」；第三排按 A1 说「Start focus, then take a walk」：只有首页的「Start focus」按钮开始专注，
/// 画上不能点。每排那一串小格带 `onboarding.tourPage.<slope|weather|focus>`（三页时代的标识，巡览与 UI 测试照旧认得）。
struct TourPageView: View {
    let model: OnboardingModel
    let context: OnboardingPageContext

    var body: some View {
        OnboardingPage(context: context, label: Text("onboarding.tour.label"), identifier: AccessibilityID.Onboarding.step("tour")) {
            TourExample()
            OnboardingTitle(title: Text("onboarding.tour.title"), lead: Text("onboarding.tour.lead"), focus: context.titleFocus)
            NotebookRule()
                .padding(.top, 14)
            ForEach(TourPage.allCases, id: \.self) { row in
                TourRow(row: row)
            }
            Text("onboarding.tour.focus.experiment")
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
    }
}

/// One row of the tour page: the margin mark and the sentence (17.5 medium, a heading for VoiceOver), the strip of cells under
/// it, a printed rule below.
private struct TourRow: View {
    let row: TourPage

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            MarginRow(alignment: .center) {
                MarkImage(mark)
                    .frame(width: iconSize, height: iconSize)
                    .foregroundStyle(NotebookColor.ink.color)
            } content: {
                Text(titleKey)
                    .notebookText(.entrySentence)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.trailing, 24)
                    .accessibilityAddTraits(.isHeader)
            }
            .padding(.top, 14)
            cells
                .accessibilityIdentifier(AccessibilityID.Onboarding.tourPage(name))
            NotebookRule()
                .padding(.top, 10)
        }
    }

    @ViewBuilder
    private var cells: some View {
        switch row {
        case .slope: TourSlopeTiers(example: TourPage.exampleSlope)
        case .weather: TourWeatherCells()
        case .focus: TourFocusCells()
        }
    }

    private var mark: NotebookMark {
        switch row {
        case .slope: .slope
        case .weather: .weatherClear
        case .focus: .focus
        }
    }

    /// 那排小格的标识名（`AccessibilityID.Onboarding.tourPage`）。
    private var name: String {
        switch row {
        case .slope: "slope"
        case .weather: "weather"
        case .focus: "focus"
        }
    }

    private var titleKey: LocalizedStringKey {
        switch row {
        case .slope: "onboarding.tour.slope.title"
        case .weather: "onboarding.tour.weather.title"
        case .focus: "onboarding.tour.focus.title"
        }
    }
}

/// 胶带固定的示例场景（样稿 `.scene`、`.tape`）：`SceneSamples` + `SceneView`（静态的中号组件画法，SceneRendering 不动），框里左上角
/// 小型大写的「Example」，再加两处铅笔旁注（`OnboardingPencilNote`，装饰；D-UI-9 每屏至多两处）：左下坡起的地方「Steep today」，
/// 右上天上「Next few hours」。旁注的位置按比例挂在画上，画师的画来了再调（D-UI-3）。
///
/// 读屏：整张是一个元素（标识 `onboarding.tourExample`），读「Example」与场景旁白（`SceneView` 自带）。占位美术，无障碍审计的对比度不查它。
struct TourExample: View {
    var body: some View {
        TapedFrame {
            SceneView(
                parameters: SceneSamples.parameters(
                    slope: TourPage.exampleSlope,
                    position: TourPage.examplePosition,
                    weather: TourPage.exampleWeather,
                    posture: TourPage.examplePosture
                ),
                context: .widget(.systemMedium)
            )
            .aspectRatio(SceneCanvas.systemMedium.referenceSize, contentMode: .fit)
        }
        .overlay(alignment: .topLeading) {
            Text("onboarding.tour.example")
                .font(NotebookFont.captionLabel)
                .foregroundStyle(NotebookColor.ink2.color)
                .padding(.leading, 14)
                .padding(.top, 14)
        }
        .overlay(alignment: .topTrailing) {
            OnboardingPencilNote(text: Text("onboarding.tour.weather.note"))
                .padding(EdgeInsets(top: 10, leading: 0, bottom: 0, trailing: 18))
        }
        .overlay(alignment: .bottomLeading) {
            OnboardingPencilNote(text: Text("onboarding.tour.slope.note"))
                .padding(EdgeInsets(top: 0, leading: 22, bottom: 14, trailing: 0))
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(AccessibilityID.Onboarding.tourExample)
        .padding(.top, 26)
        .padding(.bottom, 18)
        .padding(.leading, 16)
        .padding(.trailing, 16)
    }
}
