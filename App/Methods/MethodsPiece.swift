import SwiftUI

// The methods page on the aged pad (D-UI-15 v3, 28 October 2026: Roger, of the yellow-pad Home and slope page, "change
// everything to this form"): the page's information sits on round-cornered cards between Home's edges, 12 pt apart. One card
// holds the epigraph and the title, one the contents, one each section (§ n), one the disclaimer. Each section's chapter mark,
// like each chapter's in the contents, sits in its card's left column, as Home's Notes entries hold theirs, never on the pad.
//
// The page builds its own rows here instead of using `IndexSection`, `RuledRow` and `WellnessDisclaimer`: those draw rows that
// span the screen (their pressed wash and margin column run past a card's edge), and settings, onboarding and the privacy page
// lay them out on their own.

/// A card on the methods page: between Home's edges (16 pt inside the screen's, `NotebookMetrics.homePieceOutset`), its text on
/// the 72-pt column (`MethodsMarginRow`) ending 16 pt inside the card, 16 pt of card above the first line and 15 below the
/// last (as on the detail cards). The 12-pt gap goes above the card, so a section the contents jump to lands with that gap under
/// the running head, and the first card sits that far below it. `seed` is a constant per place (`MethodsPieces`).
struct MethodsPiece<Content: View>: View {
    let seed: Int
    let content: Content

    init(seed: Int, @ViewBuilder content: () -> Content) {
        self.seed = seed
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content
        }
        .padding(.trailing, NotebookMetrics.pieceTextTrailing)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 16)
        .padding(.bottom, 15)
        .notebookPiece(seed: seed, outset: NotebookMetrics.homePieceOutset)
        .padding(.top, NotebookMetrics.pieceSpacing)
    }
}

/// The methods page's cards by place: the head, the contents, each section by its § number (neighbours always differ), and the
/// disclaimer after the last section.
enum MethodsPieces {
    static let head: Int = 2
    static let contents: Int = 5

    static func section(_ number: Int) -> Int {
        number
    }

    static func disclaimer(after sections: Int) -> Int {
        sections + 1
    }
}

/// A line on a methods card with a mark in the card's left column (16-60 pt, centred at 38, as on Home's Notes entries) and
/// the content on the 72-pt text column. Without a mark the column stays empty (a 44 × 0 clear block keeps it, as `MarginRow`
/// does). The mark grows with the text but never past the column, so it stays on the card at every size.
struct MethodsMarginRow<Content: View>: View {
    let mark: NotebookMark?
    let alignment: VerticalAlignment
    let content: Content

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon

    init(mark: NotebookMark?, alignment: VerticalAlignment = .top, @ViewBuilder content: () -> Content) {
        self.mark = mark
        self.alignment = alignment
        self.content = content()
    }

    var body: some View {
        HStack(alignment: alignment, spacing: 0) {
            ZStack(alignment: Alignment(horizontal: .center, vertical: alignment)) {
                Color.clear
                    .frame(width: NotebookMetrics.pieceColumnWidth, height: 0)
                if let mark {
                    MarkImage(mark)
                        .frame(width: markSize, height: markSize)
                        .foregroundStyle(NotebookColor.ink.color)
                }
            }
            .frame(width: NotebookMetrics.pieceColumnWidth)
            .padding(.leading, NotebookMetrics.pieceInset)
            content
                .padding(.leading, NotebookMetrics.textGap)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// The mark's side: its scaled size, at most the column less 4 pt either side.
    private var markSize: CGFloat {
        min(iconSize, NotebookMetrics.pieceColumnWidth - 8)
    }
}

/// A printed rule across a methods card's text column (`--rule`, one hairline).
struct MethodsRule: View {
    var body: some View {
        Rectangle()
            .fill(NotebookColor.rule.color)
            .frame(height: NotebookMetrics.hairline)
            .padding(.leading, NotebookMetrics.textLeading)
            .accessibilityHidden(true)
    }
}

#if DEBUG
/// Preview: a head card, a section card with its chapter mark, and a card without a mark; light and dark.
private struct MethodsPiecePreview: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                MethodsPiece(seed: MethodsPieces.head) {
                    Text(verbatim: "Methods & disclaimer")
                        .notebookText(.pageTitle)
                        .padding(.leading, NotebookMetrics.textLeading)
                }
                MethodsPiece(seed: MethodsPieces.section(10)) {
                    MethodsMarginRow(mark: .weatherCloudy) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(verbatim: "Weather  § 10")
                                .notebookText(.sectionCaption)
                            Text(verbatim: "How your forecast has done")
                                .notebookText(.sectionTitle)
                            Text(verbatim: "Over your last 48 energy answers, the weather matched your energy 73% of the time.")
                                .notebookText(.body)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                MethodsPiece(seed: MethodsPieces.disclaimer(after: 23)) {
                    MethodsMarginRow(mark: nil) {
                        Text(verbatim: "No mark: the column stays empty.")
                            .notebookText(.body)
                    }
                }
            }
            .padding(.bottom, 24)
        }
        .notebookPage()
    }
}

#Preview("Methods cards, light") {
    MethodsPiecePreview()
}

#Preview("Methods cards, dark") {
    MethodsPiecePreview()
        .preferredColorScheme(.dark)
}
#endif
