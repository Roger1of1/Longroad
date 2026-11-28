import AppPresentation
import SceneEngine
import SceneRendering
import SwiftUI

/// 价值说明（Field Notebook 样稿 first-launch「The picture」；阶段 6 第 3.2 节第 1 步、裁定 R-P6-21；D-UI-10 第 17 条）。
///
/// One page since 23 October 2026 (it was three; Roger: onboarding cut to 5–6 pages, "too much text and a flat hierarchy"):
/// 一张**示例**场景（`TourExample`）→ 标题与一句导语 → the rows, one per thing the picture shows (`TourPage`): the slope (「The
/// slope is today's resistance」 and the four tiers, the example's tier pencil-circled) and the sky (its three skies; the title
/// 「The sky is the next few hours」 is gone since 28 November 2026, Roger, the UI text audit's L12: the example's Energy note
/// names the sky already). 页脚只有 Continue.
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
/// 坡度说 resistance（A9）。每排那一串小格带 `onboarding.tourPage.<slope|weather>`（三页时代的标识，巡览与 UI 测试照旧认得）。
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
/// laid out 22 pt from its top and 16 pt from the other sides. "Example" in the top leading corner, and two notes in the scene
/// Home's note style (`SceneAnnotationView`): a quiet name and its value, tied to what it names by a thin leader with a dot
/// (`TourLeader`, as `SceneLeaderView`). Since 28 November 2026 (Roger, the UI text audit's L12) they are Home's own notes for
/// the example's state, in Home's names and words (`SceneHomeText`): "Energy · Clear until 2:40 PM" beside the sun,
/// "Recovery · Strained" under the slope (they were "Sky · Next few hours" and "Slope · Steep today", words the first screen
/// does not use). Where they stand comes from the scene's own geometry (`SceneGeometry`), not from guessed paddings.
///
/// An example, not the user's now: it is painted in the day's light in both appearances (`SceneRenderContext.daylight` at its
/// default, `.day`; D-UI-17), so its words take the day's scene inks (`SceneInk`), which read on the day's sky.
///
/// 读屏：整张是一个元素（标识 `onboarding.tourExample`），读「Example」、两处旁注与场景旁白（`SceneView` 自带）。
struct TourExample: View {
    let height: CGFloat

    private static let parameters: SceneParameters = SceneSamples.parameters(
        slope: TourPage.exampleSlope,
        position: TourPage.examplePosition,
        weather: TourPage.exampleWeather,
        posture: TourPage.examplePosture
    )
    private static let cornerRadius: CGFloat = 18

    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        GeometryReader { proxy in
            let size: CGSize = proxy.size
            let context: SceneRenderContext = Self.context(for: size)
            ZStack(alignment: .topLeading) {
                SceneView(parameters: Self.parameters, context: context)
                TourExampleNotes(
                    geometry: SceneGeometry(size: size, parameters: Self.parameters, context: context),
                    ink: SceneInk(daylight: .day, contrast: contrast, reduceTransparency: reduceTransparency)
                )
            }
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

/// The example's two notes (U-10), in the scene Home's style and words: Energy beside the sky's piece, on the side away from the
/// figure; Recovery under the slope, past the figure. Each note's leader is 16 pt, its dot touching the thing, the words 6 pt past
/// the leader's end, kept 6 pt inside the piece. The values are what Home's notes say for the example's sky and slope. The sky's
/// is Home's usual form, clear until a time (`TourPage.exampleClearUntil`, the example's own; a time is not a measured number);
/// Home's other form, "Clear for the rest of the day", is about 50 pt longer in English and would reach the sun on a 320-pt
/// screen at one text size above the default.
private struct TourExampleNotes: View {
    let geometry: SceneGeometry
    let ink: SceneInk

    /// `SceneAnnotationLayout.leaderLength` and `.margin` (16 and 6), as plain constants the alignment closures may read.
    nonisolated private static let leader: CGFloat = 16
    nonisolated private static let gap: CGFloat = 6
    nonisolated private static let margin: CGFloat = 6

    var body: some View {
        let sky: SceneInk.Words = ink.words(in: .skyMiddle)
        let ground: SceneInk.Words = ink.words(in: .ground)
        let skyTouch: CGPoint = skyTouchPoint
        let slopeTouch: CGPoint = slopeTouchPoint
        let frameWidth: CGFloat = geometry.size.width
        let skyIsTrailing: Bool = geometry.skyIsTrailing
        let skyTail: CGPoint = CGPoint(x: skyTouch.x + (skyIsTrailing ? -Self.leader : Self.leader), y: skyTouch.y)
        let slopeTop: CGFloat = slopeTouch.y + Self.leader + Self.gap
        ZStack(alignment: .topLeading) {
            TourLeader(touch: skyTouch, tail: skyTail, ink: sky.primary)
            TourLeader(touch: slopeTouch, tail: CGPoint(x: slopeTouch.x, y: slopeTouch.y + Self.leader), ink: ground.primary)
            TourExampleNote(name: Text(SceneHomeText.name(.energy)), value: Self.energyValue, words: sky)
                .fixedSize()
                .alignmentGuide(.leading) { dimensions in
                    Self.skyLeading(touch: skyTouch, trailing: skyIsTrailing, width: dimensions.width, frameWidth: frameWidth)
                }
                .alignmentGuide(.top) { dimensions in -(skyTouch.y - dimensions.height / 2) }
            TourExampleNote(name: Text(SceneHomeText.name(.recovery)), value: Self.recoveryValue, words: ground)
                .fixedSize()
                .alignmentGuide(.leading) { dimensions in
                    -Self.clamped(slopeTouch.x - 12, width: dimensions.width, frameWidth: frameWidth)
                }
                .alignmentGuide(.top) { _ in -slopeTop }
        }
        .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
        .allowsHitTesting(false)
    }

    /// Home's Energy note for the example's sky ("Clear until 2:40 PM", in the person's own clock format).
    private static var energyValue: Text {
        let until: Date = Calendar.autoupdatingCurrent.date(
            bySettingHour: TourPage.exampleClearUntil.hour, minute: TourPage.exampleClearUntil.minute, second: 0,
            of: Date(timeIntervalSinceReferenceDate: 0)
        ) ?? Date(timeIntervalSinceReferenceDate: 0)
        return SceneHomeText.value(.weather(.until(TourPage.exampleWeather, until)))
    }

    /// Home's Recovery note for the example's slope ("Strained" on the steep one).
    private static var recoveryValue: Text {
        SceneHomeText.value(.recovery(SceneHomeWords.Recovery(TourPage.exampleSlope)))
    }

    /// The sky's piece's edge that faces the middle of the picture, at its centre's height.
    private var skyTouchPoint: CGPoint {
        let rect: CGRect = geometry.skyRect
        let x: CGFloat = geometry.skyIsTrailing ? rect.minX : rect.maxX
        return CGPoint(x: x, y: geometry.skyCenter.y)
    }

    /// Seven tenths of the way up the slope, past the figure (at three tenths of its range).
    private var slopeTouchPoint: CGPoint {
        let start: CGPoint = geometry.groundStart
        let end: CGPoint = geometry.groundEnd
        return CGPoint(x: start.x + (end.x - start.x) * 0.7, y: start.y + (end.y - start.y) * 0.7)
    }

    /// The sky note's leading edge as an alignment value (negative: the distance from the frame's leading edge): beyond the
    /// leader, on the side away from the sky's piece, kept inside the piece.
    nonisolated private static func skyLeading(touch: CGPoint, trailing: Bool, width: CGFloat, frameWidth: CGFloat) -> CGFloat {
        let x: CGFloat = trailing ? touch.x - leader - gap - width : touch.x + leader + gap
        return -clamped(x, width: width, frameWidth: frameWidth)
    }

    /// `x` kept `margin` inside the piece for a note `width` wide.
    nonisolated private static func clamped(_ x: CGFloat, width: CGFloat, frameWidth: CGFloat) -> CGFloat {
        let highest: CGFloat = max(frameWidth - margin - width, margin)
        return min(max(x, margin), highest)
    }
}

/// A note's leader, as the scene Home draws it (`SceneLeaderView`): a 1 pt line in the note's ink at half opacity, round caps, a
/// dot of 2.2 pt radius (0.72 opacity) where it touches the thing. Decoration: no hit test, hidden from VoiceOver.
private struct TourLeader: View {
    let touch: CGPoint
    let tail: CGPoint
    let ink: Color

    var body: some View {
        ZStack(alignment: .topLeading) {
            Path { path in
                path.move(to: touch)
                path.addLine(to: tail)
            }
            .stroke(ink.opacity(0.5), style: StrokeStyle(lineWidth: 1, lineCap: .round))
            Circle()
                .fill(ink.opacity(0.72))
                .frame(width: 4.4, height: 4.4)
                .position(x: touch.x, y: touch.y)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// One of the example's notes: the quiet name, the separator and the value on one line (`SceneAnnotationView`'s `oneLine`).
private struct TourExampleNote: View {
    let name: Text
    let value: Text
    let words: SceneInk.Words

    var body: some View {
        HStack(spacing: 0) {
            name
                .notebookText(.sceneNoteName, ink: words.secondary)
            Text("scene.annotation.separator")
                .notebookText(.sceneNoteName, ink: words.secondary)
            value
                .notebookText(.sceneNoteValue, ink: words.primary)
        }
        .lineLimit(1)
    }
}
