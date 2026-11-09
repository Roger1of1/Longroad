import AppPresentation
import SceneEngine
import SceneRendering
import SwiftUI

/// 价值说明（Field Notebook 样稿 first-launch「The picture」；阶段 6 第 3.2 节第 1 步、裁定 R-P6-21；D-UI-10 第 17 条）。
///
/// One page since 23 October 2026 (it was three; Roger: onboarding cut to 5–6 pages, "too much text and a flat hierarchy"):
/// 一张**示例**场景（`TourExample`，左上角「Example」，两处铅笔旁注）→ 标题与一句导语 → three rows, one per thing the
/// picture shows (`TourPage`): the slope (「The slope is today's resistance」 and the four tiers, the example's tier pencil-circled),
/// the sky (「The sky is the next few hours」 and the three skies) and focus (「Start focus, then take a walk」 and read → walk) →
/// 一句小字「走动节奏会变、app 借此学出什么适合你、可在设置里关」。页脚只有 Continue。The three pages' two-sentence bodies are gone:
/// the cells under each row say the same in a word each.
///
/// On the aged pad (D-UI-15 v3; 28 October 2026): the example is painted into the pad as Home's picture is, and each row is a card
/// of its own (`NotebookCard`, like Home's Notes entries), 12 pt apart; the title and the fine print stay on the pad.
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
            VStack(alignment: .leading, spacing: NotebookMetrics.pieceSpacing) {
                ForEach(TourPage.allCases, id: \.self) { row in
                    TourRow(row: row)
                }
            }
            .padding(.top, NotebookMetrics.onboardingCardLead)
            OnboardingFinePrint(text: Text("onboarding.tour.focus.experiment"))
        } foot: {
            OnboardingActionRow {
                OnboardingPrimaryButton(model: model, title: "common.continue")
            }
        }
    }
}

/// One row of the tour page, on a card of its own: the mark in the card's left column and the sentence (17.5 medium, a heading
/// for VoiceOver), the strip of cells under it.
private struct TourRow: View {
    let row: TourPage

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon

    var body: some View {
        NotebookCard(seed: seed, top: 14, bottom: 8) {
            SurfaceMarginRow(alignment: .center) {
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
            cells
                .accessibilityIdentifier(AccessibilityID.Onboarding.tourPage(name))
        }
    }

    /// The row's card (a constant per row).
    private var seed: Int {
        switch row {
        case .slope: 2
        case .weather: 5
        case .focus: 11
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

/// 示例场景：`SceneSamples` + `SceneView`（静态的中号组件画法，SceneRendering 不动），框里左上角小型大写的「Example」，再加两处
/// 铅笔旁注（`OnboardingPencilNote`，装饰；D-UI-9 每屏至多两处）：左下坡起的地方「Steep today」，右上天上「Next few hours」。
/// 旁注的位置按比例挂在画上，画师的画来了再调（D-UI-3）。
///
/// Painted into the pad as Home's picture is (D-UI-14 P1, D-UI-15 v3; 28 October 2026, Roger found the tape unnatural): no tape
/// and no frame, the wash's own ragged edge and rim, sunk into the pad along that edge (`WashFrame`). The frame spans the page
/// less 8 pt either side, as Home's does, at 386 : 204 with its own masks (`WashMasks.tourExample`): Home's masks are made for
/// 386 : 428, and stretched to this wide frame their ragged sides would be squashed and their top and bottom thinned. The scene
/// is laid out 22 pt from the top and 16 pt from the other sides, which keeps the medium widget's proportions; the label and the
/// notes sit inside the wash.
///
/// An example, not the user's now: it is painted in the day's light in both appearances (`SceneRenderContext.daylight` at its
/// default, `.day`; D-UI-17), so the label and the notes written on it take the light appearance's ink and pen, which read on
/// the day's sky (the dark appearance's chalk and pale pen would not).
///
/// 读屏：整张是一个元素（标识 `onboarding.tourExample`），读「Example」与场景旁白（`SceneView` 自带）。占位美术，无障碍审计的对比度不查它。
struct TourExample: View {
    private static let parameters: SceneParameters = SceneSamples.parameters(
        slope: TourPage.exampleSlope,
        position: TourPage.examplePosition,
        weather: TourPage.exampleWeather,
        posture: TourPage.examplePosture
    )
    private static let masks: WashMasks = .tourExample

    var body: some View {
        WashFrame(masks: Self.masks, isPainted: Self.parameters.paintsWash) {
            SceneView(
                parameters: Self.parameters,
                context: SceneRenderContext(canvas: .systemMedium, animatesLimbs: false, layoutInsets: Self.masks.sceneInsets)
            )
        }
        .overlay(alignment: .topLeading) {
            Text("onboarding.tour.example")
                .notebookFont(NotebookFont.captionLabel)
                .foregroundStyle(NotebookColor.ink2.color)
                .padding(.leading, 26)
                .padding(.top, 24)
                .environment(\.colorScheme, .light)
        }
        .overlay(alignment: .topTrailing) {
            OnboardingPencilNote(text: Text("onboarding.tour.weather.note"))
                .padding(EdgeInsets(top: 20, leading: 0, bottom: 0, trailing: 28))
                .environment(\.colorScheme, .light)
        }
        .overlay(alignment: .bottomLeading) {
            OnboardingPencilNote(text: Text("onboarding.tour.slope.note"))
                .padding(EdgeInsets(top: 0, leading: 30, bottom: 24, trailing: 0))
                .environment(\.colorScheme, .light)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(AccessibilityID.Onboarding.tourExample)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .padding(.horizontal, HomePicture.horizontalInset)
    }
}
