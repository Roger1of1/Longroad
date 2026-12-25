import AppPresentation
import SceneEngine
import SceneRendering
import SwiftUI

/// 价值说明（Field Notebook 样稿 first-launch「The picture」；阶段 6 第 3.2 节第 1 步、裁定 R-P6-21；D-UI-10 第 17 条）。
///
/// One page since 23 October 2026 (it was three; Roger: onboarding cut to 5–6 pages, "too much text and a flat hierarchy"):
/// 一张**示例**场景（`TourExample`）→ 标题与一句导语 → the rows, one per thing the picture shows (`TourPage`): the hill (「The
/// hill is your recovery」 and the four tiers, the example's tier pencil-circled) and the sky (its three skies; the title
/// 「The sky is the next few hours」 is gone since 28 November 2026, Roger, the UI text audit's L12: the example's Energy note
/// named the sky then; the example has no notes since 1 December 2026, D-UI-23, and the three skies keep their words). 页脚只有
/// Continue.
///
/// U-10 (UI plan, 21 November 2026; Roger: "按你建议"; mock `docs/specs/ui-mocks/first-day/`): two rows. The focus row and its fine
/// print left the tour (focus is taught at its first use, `SessionEntry`). The page is one screen: the title, both rows and
/// Continue on it without scrolling on the 402 x 874 and 375 x 667 phones. The picture gives way for that (`TourExampleSize`): it
/// takes what the page leaves it, down to its least height, and below that the lead gives way first. The rows' cards are the
/// mock's, a little tighter than the other pages' entries.
///
/// On the aged pad (D-UI-15 v3; 28 October 2026): each row is a card of its own (`NotebookCard`, like Home's Notes entries), 12 pt
/// apart; the title stays on the pad.
///
/// The words of both rows are Home's since 25 December 2026 (D-UI-25): recovery for the hill, which said resistance (A9) until then,
/// and energy for the sky. 每排那一串小格带 `onboarding.tourPage.<slope|weather>`（三页时代的标识，巡览与 UI 测试照旧认得）。
struct TourPageView: View {
    let model: OnboardingModel
    let context: OnboardingPageContext

    @Environment(\.onboardingVisibleHeight) private var visibleHeight
    /// The page's width (the picture's is 8 pt less either side), the height of everything but the picture, and the lead's.
    @State private var pageWidth: CGFloat = 0
    @State private var restHeight: CGFloat = 0
    @State private var leadHeight: CGFloat = 0

    /// Above and below the picture (`TourExample`'s own padding) and the page's (6 above the content, 26 below it).
    private static let fixedHeight: CGFloat = 4 + 6 + 6 + 26
    /// The lead's distance from the title (`OnboardingTitle`'s spacing).
    private static let leadSpacing: CGFloat = 10

    var body: some View {
        OnboardingPage(context: context, label: Text("onboarding.tour.label"), identifier: AccessibilityID.Onboarding.step("tour")) {
            let layout: TourExampleSize.Layout = self.layout
            TourExample(height: CGFloat(layout.height))
            VStack(alignment: .leading, spacing: 0) {
                OnboardingTitle(title: Text("onboarding.tour.title"), focus: context.titleFocus)
                if layout.showsLead {
                    Text("onboarding.tour.lead")
                        .notebookText(.lead)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, Self.leadSpacing)
                        .padding(.leading, NotebookMetrics.textLeading)
                        .padding(.trailing, 24)
                        .onGeometryChange(for: CGFloat.self) { proxy in
                            proxy.size.height
                        } action: { height in
                            if leadHeight != height { leadHeight = height }
                        }
                }
                VStack(alignment: .leading, spacing: NotebookMetrics.pieceSpacing) {
                    ForEach(TourPage.allCases, id: \.self) { row in
                        TourRow(row: row)
                    }
                }
                .padding(.top, Self.rowsLead)
            }
            .onGeometryChange(for: CGSize.self) { proxy in
                proxy.size
            } action: { size in
                // Measured with the lead or without it; the rest is always counted with it, so hiding it moves nothing back.
                let rest: CGFloat = size.height + (layout.showsLead ? 0 : leadHeight) + Self.fixedHeight
                if restHeight != rest { restHeight = rest }
                if pageWidth != size.width { pageWidth = size.width }
            }
        } foot: {
            OnboardingActionRow {
                OnboardingPrimaryButton(model: model, title: "common.continue")
            }
        }
    }

    /// The picture's height and whether the lead shows (`TourExampleSize`).
    private var layout: TourExampleSize.Layout {
        let width: Double = Double(max(pageWidth - 2 * HomePicture.horizontalInset, 0))
        let lead: Double = Double(leadHeight + Self.leadSpacing)
        return TourExampleSize.layout(width: width, visible: Double(visibleHeight), rest: Double(restHeight), lead: lead)
    }

    /// The space between the title block and the first row (tighter than `onboardingCardLead`, as in the mock).
    private static let rowsLead: CGFloat = 16
}

/// One row of the tour page, on a card of its own: the mark in the card's left column and the sentence (17.5 medium, a heading
/// for VoiceOver), the strip of cells under it. The card's insets are the mock's (12 above, 6 below; U-10). The sky's card has
/// no sentence and no mark since 28 November 2026 (Roger, the UI text audit's L12): its three skies alone, in the same column as
/// the slope's tiers (the sun's mark would only repeat the first sky's).
private struct TourRow: View {
    let row: TourPage

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon

    var body: some View {
        NotebookCard(seed: seed, top: 12, bottom: 6) {
            if let titleKey {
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
        }
    }

    @ViewBuilder
    private var cells: some View {
        switch row {
        case .slope: TourSlopeTiers(example: TourPage.exampleSlope)
        case .weather: TourWeatherCells()
        }
    }

    private var mark: NotebookMark {
        switch row {
        case .slope: .slope
        case .weather: .weatherClear
        }
    }

    /// 那排小格的标识名（`AccessibilityID.Onboarding.tourPage`）。
    private var name: String {
        switch row {
        case .slope: "slope"
        case .weather: "weather"
        }
    }

    /// The row's sentence; none for the sky (L12).
    private var titleKey: LocalizedStringKey? {
        switch row {
        case .slope: "onboarding.tour.slope.title"
        case .weather: nil
        }
    }
}

/// 示例场景：`SceneSamples` + `SceneView`（静态的中号组件画法，SceneRendering 不动）。
///
/// U-10 (UI plan, 21 November 2026; mock `docs/specs/ui-mocks/first-day/`): drawn as the scene Home is. A soft rounded piece the
/// page's width less 8 pt either side (`HomePicture.horizontalInset`), no torn wash edge, its height `TourExampleSize`'s; the scene
/// laid out 22 pt from its top and 16 pt from the other sides, and "Example" in the top leading corner. An example, not the
/// user's now: it is painted in the day's light in both appearances (`SceneRenderContext.daylight` at its default, `.day`;
/// D-UI-17).
///
/// No notes on it since 1 December 2026, so the tour shows what Home shows: Roger removed the notes from the scene Home that day
/// (D-UI-23). From 21 November it carried two in Home's note style, tied to the sun and the slope by thin leaders, and from
/// 28 November (the UI text audit's L12) in Home's own words, "Energy · Clear until 2:40 PM" and "Recovery · Strained".
///
/// VoiceOver: the whole piece is one element (`onboarding.tourExample`) that reads "Example" and the scene's own description
/// (`SceneView`).
struct TourExample: View {
    let height: CGFloat

    private static let parameters: SceneParameters = SceneSamples.parameters(
        slope: TourPage.exampleSlope,
        position: TourPage.examplePosition,
        weather: TourPage.exampleWeather,
        posture: TourPage.examplePosture
    )
    private static let cornerRadius: CGFloat = 18

    var body: some View {
        GeometryReader { proxy in
            SceneView(parameters: Self.parameters, context: Self.context(for: proxy.size))
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
                .strokeBorder(NotebookColor.ink.color.opacity(0.08), lineWidth: 0.5)
        }
        .overlay(alignment: .topLeading) {
            Text("onboarding.tour.example")
                .notebookFont(NotebookFont.captionLabel)
                .foregroundStyle(NotebookColor.ink2.color)
                .padding(.leading, 18)
                .padding(.top, 14)
                .environment(\.colorScheme, .light)
        }
        .shadow(color: NotebookColor.ink.color.opacity(0.12), radius: 6, y: 2)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(AccessibilityID.Onboarding.tourExample)
        .padding(.top, 4)
        .padding(.bottom, 6)
        .padding(.horizontal, HomePicture.horizontalInset)
    }

    /// The medium composition, laid out 22 pt from the top and 16 pt from the other sides of the piece.
    private static func context(for size: CGSize) -> SceneRenderContext {
        let width: Double = max(Double(size.width), 1)
        let height: Double = max(Double(size.height), 1)
        let insets = SceneLayoutInsets(top: 22 / height, leading: 16 / width, bottom: 16 / height, trailing: 16 / width)
        return SceneRenderContext(canvas: .systemMedium, animatesLimbs: false, layoutInsets: insets)
    }
}
