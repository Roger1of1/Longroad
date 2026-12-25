import SwiftUI

// Cards for the index pages and the sheets (D-UI-15 v3 carried to every screen; Roger, 28 October 2026, pointing at the Home
// and slope screenshots: "全都改成这种形式啊", change everything to this form). The card itself is Home's (`.notebookPiece`,
// NotebookPiece.swift): one 16-pt radius, the soft two-layer shadow, shared edges, 12 pt apart. This file only places it around
// what the settings pages, the paywall and the sheets put on it, and tells the rows on it where its edges are.
//
// - A group is one card: its margin icon and small-caps label at the top, inside the card, then its rows, separated by the
//   printed rules the rows draw under themselves, then its footnotes as fine print. No card inside a card.
// - The rule under a card's last row is hidden: a rule just above the card's own edge would read as a doubled outline. Every row
//   keeps drawing its rule (on the pad the last one stays, as before); a card whose content ends with such a row
//   (`endsWithRuledRow`) masks off the last point of its content. Only those: a mask there could clip a last line's descenders,
//   and it renders the card offscreen.
// - Rows read `notebookCardEdges` to put their margin icon in the card's left column (16-60 pt, centred at 38, as on Home's
//   Notes entries) and to keep a pressed row's wash inside the card. On the pad (no card) they lay out exactly as before.
//
// Seeds are a constant per place, as on Home (`NotebookMetrics` in NotebookPiece.swift): the settings sections 0-6 in
// `SettingsCardSeed`, the other pages and sheets one constant each at the call site.

/// Where a card's edges sit relative to the frame of a row laid on it, in points inward from that frame's leading and trailing
/// edges (negative: the card reaches beyond the frame). `nil` in the environment: the row is on the pad, not on a card.
struct NotebookCardEdges: Equatable, Sendable {
    let leading: CGFloat
    let trailing: CGFloat
}

private struct NotebookCardEdgesKey: EnvironmentKey {
    static let defaultValue: NotebookCardEdges? = nil
}

extension EnvironmentValues {
    /// The card the views here are laid on (`NotebookCard` sets it); nil on the pad.
    var notebookCardEdges: NotebookCardEdges? {
        get { self[NotebookCardEdgesKey.self] }
        set { self[NotebookCardEdgesKey.self] = newValue }
    }
}

/// `MarginRow` that follows the card it is laid on: on the pad the margin column is the page's 60 pt (icon centred at 30); on
/// a card that starts 16 pt into the row, the column is the card's left column, from the card's edge to 60 pt (icon centred at
/// 38). The text column starts at 72 either way.
struct SurfaceMarginRow<Margin: View, Content: View>: View {
    let alignment: VerticalAlignment
    let margin: Margin
    let content: Content

    @Environment(\.notebookCardEdges) private var cardEdges

    init(alignment: VerticalAlignment = .top, @ViewBuilder margin: () -> Margin, @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.margin = margin()
        self.content = content()
    }

    var body: some View {
        let cardLeading: CGFloat = min(max(cardEdges?.leading ?? 0, 0), NotebookMetrics.pieceInset)
        HStack(alignment: alignment, spacing: 0) {
            ZStack(alignment: Alignment(horizontal: .center, vertical: alignment)) {
                // A clear 0-high strip keeps the column's width when there is no icon (see `MarginRow`).
                Color.clear
                    .frame(width: NotebookMetrics.marginColumn - cardLeading, height: 0)
                margin
            }
            .padding(.leading, cardLeading)
            content
                .padding(.leading, NotebookMetrics.textGap)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// How a card sits around its content.
enum NotebookCardPlacement: Sendable {
    /// The content spans the page from the screen's leading edge, the way index rows lay out with their margin column; the card
    /// runs 16 pt inside both screen edges (Home's cards, 16-386 pt on a 402-pt screen) and its text keeps 16 pt of card on its
    /// right.
    case page
    /// The same card in a sheet whose body starts at the text column (`DetailSheetFrame`): the content is moved out to span the
    /// sheet, for rows with margin icons (the paywall).
    case sheetSpan
    /// The content stays in a sheet's text column; the card runs from 56 pt to 16 pt inside the sheet's trailing edge, with 16 pt
    /// of card either side of the text (the detail pages' cards).
    case sheetColumn
}

/// A card around a group (see the file comment). `top` and `bottom` are the card above the first and below the last content: 14
/// above a group's label, 4 under a last ruled row (its own padding does the rest), 15-18 under text. `endsWithRuledRow`: the
/// content ends with a row that draws its printed rule at its foot, which the card hides (keep it a constant per place where it
/// can be: a change re-creates the content). The caller spaces cards `NotebookMetrics.pieceSpacing` apart.
struct NotebookCard<Content: View>: View {
    let seed: Int
    let placement: NotebookCardPlacement
    let top: CGFloat
    let bottom: CGFloat
    let endsWithRuledRow: Bool
    let content: Content

    init(seed: Int, placement: NotebookCardPlacement = .page, top: CGFloat = 14, bottom: CGFloat = 4,
         endsWithRuledRow: Bool = false, @ViewBuilder content: () -> Content) {
        self.seed = seed
        self.placement = placement
        self.top = top
        self.bottom = bottom
        self.endsWithRuledRow = endsWithRuledRow
        self.content = content()
    }

    var body: some View {
        switch placement {
        case .page:
            spanningCard
        case .sheetSpan:
            spanningCard
                .padding(.leading, -NotebookMetrics.textLeading)
                .padding(.trailing, -NotebookMetrics.sheetTextTrailing)
        case .sheetColumn:
            columnCard
        }
    }

    private var stack: some View {
        VStack(alignment: .leading, spacing: 0) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(ClosingRuleMask(isActive: endsWithRuledRow))
        .padding(.top, top)
        .padding(.bottom, bottom)
    }

    /// The content is the page's width less the card's 16 pt on the right; the card reaches 16 pt in from its left.
    private var spanningCard: some View {
        stack
            .environment(\.notebookCardEdges, NotebookCardEdges(leading: NotebookMetrics.pieceInset, trailing: 0))
            .padding(.trailing, NotebookMetrics.pieceInset)
            .notebookPiece(seed: seed, outset: NotebookMetrics.homePieceOutset)
    }

    /// The content is the sheet's text column less the card's extra 10 pt on the right (`DetailPiece`'s geometry): the card
    /// reaches 16 pt beyond it on both sides.
    private var columnCard: some View {
        stack
            .environment(
                \.notebookCardEdges,
                NotebookCardEdges(leading: -Self.columnCardMargin, trailing: -Self.columnCardMargin)
            )
            .padding(.trailing, NotebookMetrics.detailPieceTextTrailing)
            .notebookPiece(seed: seed, outset: NotebookMetrics.detailPieceOutset)
    }

    /// The card either side of a sheet card's text column (72 − 56).
    private static var columnCardMargin: CGFloat { NotebookMetrics.textLeading - NotebookMetrics.detailPieceLeading }
}

/// When active, shows everything but the content's last point: the printed rule a last row draws at its foot. Generous
/// elsewhere, so pencil rings, ticks and pressed washes that reach past the content's frame still show.
private struct ClosingRuleMask: ViewModifier {
    let isActive: Bool

    private static let bleed: CGFloat = 120

    @ViewBuilder
    func body(content: Content) -> some View {
        if isActive {
            content
                .mask(alignment: .top) {
                    Rectangle()
                        .padding(EdgeInsets(top: -Self.bleed, leading: -Self.bleed, bottom: NotebookMetrics.hairline,
                                            trailing: -Self.bleed))
                }
        } else {
            content
        }
    }
}

/// The settings index's cards, one per section, in the order of `SettingsSection` (seeds are a constant per place).
enum SettingsCardSeed {
    static let howItWorks: Int = 8
    static let purchase: Int = 2
    static let connections: Int = 3
    static let you: Int = 5
    static let sceneFocus: Int = 6
    static let notifications: Int = 11
    static let data: Int = 0
    static let about: Int = 1
}

#if DEBUG
/// Preview: a settings group on its card (label, rows, a footnote), a sheet card in the text column; light and dark.
private struct NotebookCardPreview: View {
    @State private var isOn = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                IndexSection(mark: .focus, title: Text(verbatim: "Scene & focus"),
                             footnote: Text(verbatim: "Session ratings feed the personal experiment only."),
                             style: .card(seed: 6)) {
                    TickBoxRow(title: Text(verbatim: "Rate focus sessions"), isOn: $isOn)
                    RuledRow(title: Text(verbatim: "Walk rhythm"), showsChevron: true, action: {}) {
                        Text(verbatim: "40 + 5 min")
                            .notebookText(.settingValue)
                    }
                }
                IndexSection(mark: .info, title: Text(verbatim: "About"), style: .card(seed: 1)) {
                    RuledRow(title: Text(verbatim: "Methods & disclaimer"), action: {})
                    RuledRow(title: Text(verbatim: "Privacy policy"), action: {})
                }
            }
            .padding(.top, 12)
        }
        .notebookPage()
    }
}

#Preview("Cards, light") {
    NotebookCardPreview()
}

#Preview("Cards, dark") {
    NotebookCardPreview()
        .preferredColorScheme(.dark)
}
#endif
