import AppPresentation
import SceneRendering
import SwiftUI

/// The sheet of a page behind a tap on Home's picture that opens on the picture itself (docs/plans/2026-12-25-coast-and-pages.md, 4.1): Home's
/// scene close up over the sheet's whole width, its name at the top left and the close button at the top right, on the sky, and the page
/// under it, where the picture's foot runs out into the paper. Body age, and Energy without a forecast, have no picture: their name stands on
/// paper (`DetailSheetFrame`).
///
/// - The name and the button (`SheetTopRow`) stay while the page is scrolled; once the picture is on its way out under them they stand on the
///   sheet's paper. Never over the person: a sample day's stamp keeps to the button's end of the line, because next to the name it would lie
///   over his head on the road pages.
/// - Above the text size xLarge the words would reach him, so the row stands on the paper over the picture (`rowStandsOnPicture`). One set
///   of views either way (`AnyLayout`).
/// - The words take the ink of the moment the picture is lit at, as Home's do (`SceneInk`; `check_scene_ink.py` over the painted sky,
///   `tools/coast/ink.py` over the coast); on a pencil sketch, which is drawn on the page's own paper, and on the paper, the notebook's.
struct PageFrame<Picture: View, Content: View>: View {
    let entry: HomeLayout.Entry
    /// The light the picture is lit by; nil: a sketch, on the page's own paper.
    let daylight: SceneDaylight?
    let close: NotebookCloseAction
    let picture: Picture
    let content: Content

    @State private var isScrolled = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.notebookMotion) private var motion
    @Environment(\.notebookMargins) private var margins

    init(
        entry: HomeLayout.Entry, daylight: SceneDaylight?, close: NotebookCloseAction, @ViewBuilder picture: () -> Picture,
        @ViewBuilder content: () -> Content
    ) {
        self.entry = entry
        self.daylight = daylight
        self.close = close
        self.picture = picture()
        self.content = content()
    }

    /// The row is over the picture; else it stands on the paper above it.
    private var rowStandsOnPicture: Bool { dynamicTypeSize <= .xLarge }

    private var arrangement: AnyLayout {
        rowStandsOnPicture ? AnyLayout(ZStackLayout(alignment: .top)) : AnyLayout(VStackLayout(spacing: 0))
    }

    var body: some View {
        let hidesPicture: Bool = rowStandsOnPicture && isScrolled
        let light: SceneDaylight? = rowStandsOnPicture && !isScrolled ? daylight : nil
        arrangement {
            PageTopRow(entry: entry, daylight: light, close: close)
                .background { if hidesPicture { PageTopPaper() } }
                .animation(motion.movement(NotebookMotion.Paper.fold.animation), value: hidesPicture)
                .zIndex(1)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    top
                    page
                }
            }
            .scrollIndicators(.hidden)
        }
        #if DEBUG
        // `-DVLayoutWidth 320`: the sheet laid out as a 320-pt layout lays it out (`DebugSheetLayoutWidth`; the UI tests).
        .modifier(DebugSheetLayoutWidth())
        #endif
        .presentationBackground {
            NotebookPaper(.sheet, margins: margins)
                #if DEBUG
                .modifier(DebugSheetLayoutWidth(isPaper: true))
                #endif
        }
        .presentationCornerRadius(NotebookMetrics.sheetCornerRadius)
        .presentationDragIndicator(.hidden)
        .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Detail.sheet))
    }

    /// The picture, whose foot runs out into the paper.
    private var top: some View {
        picture
            .frame(maxWidth: .infinity)
            .mask { PageTopFade() }
            .onGeometryChange(for: Bool.self) { proxy in
                proxy.frame(in: .scrollView).minY < -8
            } action: { scrolled in
                isScrolled = scrolled
            }
            .padding(.bottom, 14)
    }

    private var page: some View {
        VStack(alignment: .leading, spacing: 0) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, margins.textLeading)
        .padding(.trailing, margins.textTrailing)
        .padding(.bottom, 72)
        // The paper rises as the sheet arrives, and what is written on it waits for it (`Paper.sheetRise`, `Paper.sheetLead`).
        .sheetPaper()
        .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Detail.page(entry.rawValue)))
    }
}

/// The last 30 pt of the picture, running out.
private struct PageTopFade: View {
    /// How much of the picture's foot the fade takes.
    private static let depth: CGFloat = 30

    var body: some View {
        VStack(spacing: 0) {
            Color.black
            LinearGradient(colors: [Color.black, Color.clear], startPoint: .top, endPoint: .bottom)
                .frame(height: Self.depth)
        }
    }
}

/// The sheet's paper behind the row that names the page, once the page is scrolled: laid over what goes away under it with a printed rule
/// at its foot. It starts where the sheet does, so its grid is the sheet's own.
private struct PageTopPaper: View {
    @Environment(\.notebookMargins) private var margins

    var body: some View {
        NotebookPaper(.sheet, margins: margins)
            .overlay(alignment: .bottom) { DetailRuleLine() }
    }
}

/// The page's name and its close button, in the ink of what they stand on.
private struct PageTopRow: View {
    let entry: HomeLayout.Entry
    /// The light of the picture the row stands on; nil: it stands on paper.
    let daylight: SceneDaylight?
    let close: NotebookCloseAction

    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let words: SceneInk.Words? = daylight.map { light in
            SceneInk(daylight: light, contrast: contrast, reduceTransparency: reduceTransparency, on: PageTop.lies).words(in: .skyTop)
        }
        SheetTopRow(name: Text(ReadoutText.pageName(entry)), words: words, close: close)
    }
}
