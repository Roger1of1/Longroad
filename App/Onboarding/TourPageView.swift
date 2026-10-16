import AppPresentation
import SceneRendering
import SwiftUI

/// 价值说明的一页（Field Notebook 样稿 first-launch 第 1–3 页「The picture」；阶段 6 第 3.2 节第 1 步、裁定 R-P6-21；D-UI-10 第 17 条）：
/// 胶带固定的一张**示例**场景（`TourExample`，左上角「Example」，一处铅笔旁注）→ 标题与导语 → 一排小格（坡度四档 / 天空三种 / 读 → 走）；
/// 第三页另有一句「走动节奏会变、app 借此学出什么适合你、可在设置里关」。页脚只有 Continue。
///
/// 示例沿用 `TourPage` 的参数（陡坡、下雨、读书；第 17 条），旁注与铅笔圈跟着示例：坡度一页圈「Steep」、旁注「Steep today」，天空一页
/// 旁注「Next few hours」（`onboarding.tour.*` 不许数字），专注一页不画旁注。第三页按 A1 改成「Start focus, then take a walk」：
/// 只有首页的「Start focus」按钮开始专注，画上不再能点。
struct TourPageView: View {
    let model: OnboardingModel
    /// 造这一页时的那一页（`OnboardingContent` 传 `model.tourPage`）：翻页途中离开的一页仍画它自己的示例、标题与小格，与页眉的「Page N」一致，
    /// 不跟着模型换成新的一页。
    let page: TourPage
    let context: OnboardingPageContext

    var body: some View {
        OnboardingPage(context: context, label: Text("onboarding.tour.label"), identifier: AccessibilityID.Onboarding.step("tour")) {
            TourExample(page: page)
            OnboardingTitle(title: Text(titleKey), lead: Text(leadKey), focus: context.titleFocus)
            cells
                .accessibilityIdentifier(AccessibilityID.Onboarding.tourPage(pageName))
            if page == .focus {
                Text("onboarding.tour.focus.experiment")
                    .notebookText(.fine)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 14)
                    .padding(.leading, NotebookMetrics.textLeading)
                    .padding(.trailing, 24)
            }
        } foot: {
            OnboardingActionRow {
                OnboardingPrimaryButton(model: model, title: "common.continue")
            }
        }
    }

    @ViewBuilder
    private var cells: some View {
        switch page {
        case .slope: TourSlopeTiers(example: page.sampleSlope)
        case .weather: TourWeatherCells()
        case .focus: TourFocusCells()
        }
    }

    /// 那排小格的标识名（`AccessibilityID.Onboarding.tourPage`）：每页一个，巡览与 UI 测试据此认页。
    private var pageName: String {
        switch page {
        case .slope: "slope"
        case .weather: "weather"
        case .focus: "focus"
        }
    }

    private var titleKey: LocalizedStringKey {
        switch page {
        case .slope: "onboarding.tour.slope.title"
        case .weather: "onboarding.tour.weather.title"
        case .focus: "onboarding.tour.focus.title"
        }
    }

    private var leadKey: LocalizedStringKey {
        switch page {
        case .slope: "onboarding.tour.slope.body"
        case .weather: "onboarding.tour.weather.body"
        case .focus: "onboarding.tour.focus.body"
        }
    }
}

/// 胶带固定的示例场景（样稿 `.scene`、`.tape`）：`SceneSamples` + `SceneView`（静态的中号组件画法，SceneRendering 不动），框里左上角
/// 小型大写的「Example」，再加一处铅笔旁注（`OnboardingPencilNote`，装饰）。旁注的位置按比例挂在画上，画师的画来了再调（D-UI-3）。
///
/// 读屏：整张是一个元素（标识 `onboarding.tourExample`），读「Example」与场景旁白（`SceneView` 自带）。占位美术，无障碍审计的对比度不查它。
struct TourExample: View {
    let page: TourPage

    var body: some View {
        TapedFrame {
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
        }
        .overlay(alignment: .topLeading) {
            Text("onboarding.tour.example")
                .font(NotebookFont.captionLabel)
                .foregroundStyle(NotebookColor.ink2.color)
                .padding(.leading, 14)
                .padding(.top, 14)
        }
        .overlay(alignment: noteAlignment) {
            if let noteKey {
                OnboardingPencilNote(text: Text(noteKey))
                    .padding(notePadding)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(AccessibilityID.Onboarding.tourExample)
        .padding(.top, 26)
        .padding(.bottom, 18)
        .padding(.leading, 16)
        .padding(.trailing, 16)
    }

    /// 旁注：坡度一页说今天的坡（示例是陡坡），天空一页说「接下来几个小时」；专注一页没有。
    private var noteKey: LocalizedStringKey? {
        switch page {
        case .slope: "onboarding.tour.slope.note"
        case .weather: "onboarding.tour.weather.note"
        case .focus: nil
        }
    }

    /// 坡度的旁注挂在左下（坡起的地方），天空的挂在右上（天上）。
    private var noteAlignment: Alignment {
        page == .weather ? .topTrailing : .bottomLeading
    }

    private var notePadding: EdgeInsets {
        page == .weather
            ? EdgeInsets(top: 10, leading: 0, bottom: 0, trailing: 18)
            : EdgeInsets(top: 0, leading: 22, bottom: 14, trailing: 0)
    }
}
