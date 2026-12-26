import SwiftUI

/// One reading's card in Details (Today tab), the same for every reading (D-UI-28, 25 December 2026;
/// `docs/plans/2026-12-25-coast-and-pages.md`, 4.5): its piece of the picture; its name with the time it covers ("Recovery, last 7 nights"),
/// its state in words and one plain line; a chevron. No milliseconds, no per cent, no strip of the day's weather, no chart: they are behind "See
/// the numbers" on the page. The whole card is one button that opens the page, and VoiceOver reads its lines in one go (`spoken`).
///
/// The card lies on the notebook's pad like Home's Notes entries (`NotebookPieceRowButtonStyle`), right of the margin rule as the pages' cards
/// do. Nothing here is a fixed height: every line wraps, and at the accessibility sizes the words take the card's whole width under the
/// mark (`NotebookHubCardLayout`).
struct NotebookHubCard<Mark: View>: View {
    let face: NotebookHubCardFace
    let spoken: Text
    let identifier: String
    let seed: Int
    /// False while the readouts are not admitted: the card is "Not yet" and does not open.
    var isEnabled: Bool = true
    let action: () -> Void
    @ViewBuilder let mark: () -> Mark

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .footnote) private var chevronSize: CGFloat = NotebookMetrics.chevron

    var body: some View {
        Button(action: action) {
            NotebookHubCardLayout(isStacked: dynamicTypeSize.isAccessibilitySize) {
                ZStack {
                    mark()
                }
                .frame(width: NotebookHubMark.side, height: NotebookHubMark.side)
                words
                MarkImage(.chevron)
                    .frame(width: chevronSize, height: chevronSize)
                    .foregroundStyle(NotebookColor.ink3.color)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(NotebookPieceRowButtonStyle(seed: seed, outset: EdgeInsets()))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityIdentifier(identifier)
        .disabled(!isEnabled)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 1) {
            face.name
                .notebookText(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            // "37", and "Early" after it, or under it when the line is short, as on the body-age page (`DetailFigure`).
            LabelStampLayout(alignment: .firstTextBaseline, gap: 10) {
                face.state
                    .notebookText(.cardState, color: face.isPending ? NotebookColor.ink2 : NotebookColor.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let qualifier = face.qualifier {
                    qualifier
                        .notebookText(.marginLabel)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if let line = face.line {
                line
                    .notebookText(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// What a card says: its three lines.
struct NotebookHubCardFace {
    /// The name and the time the reading covers ("Recovery, last 7 nights").
    let name: Text
    let state: Text
    /// A small word after a state that is a number ("Early", body age).
    var qualifier: Text? = nil
    var line: Text? = nil
    /// "Not yet" and the like: the state fades to the second ink.
    var isPending: Bool = false
}

/// The mark before a card's words.
enum NotebookHubMark {
    static let side: CGFloat = 46
}

/// A reading's icon in ink on a pale disc, where the picture has no piece to show for it: steps, body age, and whatever is still missing.
struct NotebookHubIcon: View {
    let mark: NotebookMark
    var isPending: Bool = false

    private static let side: CGFloat = 28

    var body: some View {
        Circle()
            .fill(NotebookColor.rule.color.opacity(0.7))
            .overlay {
                MarkImage(mark)
                    .frame(width: Self.side, height: Self.side)
                    .foregroundStyle(isPending ? NotebookColor.ink3.color : NotebookColor.ink.color)
            }
            .accessibilityHidden(true)
    }
}

/// A card's three pieces, the mark, the words and the chevron: side by side, each in the middle of the card's height; stacked, the mark at the
/// leading and the chevron at the trailing edge with the words under them over the whole width. A layout and not two stacks, so that the same
/// views last through every text size (`RowOrColumnLayout` says why that matters).
private struct NotebookHubCardLayout: Layout {
    let isStacked: Bool

    private static let gap: CGFloat = 14
    private static let lineGap: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames: [CGRect] = arrange(subviews, width: bounds.width).frames
        for (subview, frame) in zip(subviews, frames) {
            let point = CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY)
            subview.place(at: point, anchor: .topLeading, proposal: ProposedViewSize(width: frame.width, height: frame.height))
        }
    }

    private func arrange(_ subviews: Subviews, width offered: CGFloat?) -> (frames: [CGRect], size: CGSize) {
        guard subviews.count == 3 else { return ([], .zero) }
        let mark: CGSize = subviews[0].sizeThatFits(.unspecified)
        let chevron: CGSize = subviews[2].sizeThatFits(.unspecified)
        let beside: CGFloat = mark.width + chevron.width + 2 * Self.gap
        let width: CGFloat = offered.flatMap { value in value.isFinite ? value : nil } ?? beside + subviews[1].sizeThatFits(.unspecified).width
        let column: CGFloat = isStacked ? width : max(width - beside, 0)
        let words: CGFloat = subviews[1].sizeThatFits(ProposedViewSize(width: column, height: nil)).height
        let row: CGFloat = max(mark.height, chevron.height, isStacked ? 0 : words)
        let wordsOrigin: CGPoint = isStacked
            ? CGPoint(x: 0, y: row + Self.lineGap) : CGPoint(x: mark.width + Self.gap, y: (row - words) / 2)
        let frames: [CGRect] = [
            CGRect(origin: CGPoint(x: 0, y: (row - mark.height) / 2), size: mark),
            CGRect(origin: wordsOrigin, size: CGSize(width: column, height: words)),
            CGRect(origin: CGPoint(x: width - chevron.width, y: (row - chevron.height) / 2), size: chevron),
        ]
        return (frames, CGSize(width: width, height: isStacked ? row + Self.lineGap + words : row))
    }
}
