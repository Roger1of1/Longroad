import SwiftUI

/// A label followed by what is printed after it on the same line: an eyebrow's time stamp (mock `.lab` + `.stamp`), the page
/// header's "Page N" and tally (`.date` + `.pgno`), a section's note at the right edge, a link's chevron. Whenever the two fit on
/// one line it looks exactly like `HStack(alignment:spacing:)` (or, with `placement: .lineEnd`, like the `HStack` with a `Spacer`
/// between them); when they do not, the trailing piece goes on its own line under the label, `lineGap` below it, and the label
/// keeps the whole line.
///
/// Why a layout and not a stack (Mac close-out of 23 October 2026, `AuditLabTests`, `docs/ui-screenshots/audit_lab.txt`): the
/// audit lab drew the same caption beside a time stamp in an `HStack` and in this layout, three times each at controlled
/// sub-point positions. The accessibility audit's "Text clipped" check ("may be clipped at larger Dynamic Type sizes") flagged
/// the `HStack`'s caption 3 of 3 and this layout's 0 of 3, while a flexible frame on the label, the width the label is offered,
/// its sub-point position and the font made no difference. Both draw the same frames at the default size; they differ at a
/// larger size, where the `HStack` narrows the label beside the stamp and this layout moves the stamp under it. The audit steps
/// the text size while it checks, so the reading that fits is that it flags a text a larger size squeezes. Hence the rule: the
/// label is never squeezed beside the trailing piece. When the line is too narrow for both, the trailing piece moves under the
/// label, also a piece that cannot get narrower: the onboarding page mark used to stay beside the page name and wrap it ("First
/// weeks" on the finale page, flagged), and a link's chevron now goes under its words when they need more than one line.
///
/// - At most two subviews: the label, then an optional trailing piece (a third one would not be placed by this layout).
/// - The row reports up to `slack` points more width than its content when the offer has room, so a parent that places it at
///   exactly the width it reported (a button label) still leaves the label that much room (`RunningHead`, "Tap to show", the
///   night-data link). The lab measured no effect of that slack on a button label; the buttons that use it pass and keep it.
///   Placement recomputes from the width it is offered and never offers a text less than it took when measured.
/// - An unbounded offer (a stack probing how wide the row can grow) offers the label its ideal width; the row then reports its
///   natural width (plus `slack` with the trailing piece after the text).
/// - `.afterText`: the trailing piece follows the label's ideal width (at most the width the label takes), so a label that takes
///   more width than its text does not push it further right. A wrapped label is taken at the width it takes.
struct LabelStampLayout: Layout {
    /// Where the trailing piece sits when it shares the label's line.
    enum TrailingPlacement: Sendable {
        /// Right after the label's text, `gap` later (stamps, the page mark, a chevron).
        case afterText
        /// At the end of the line, at least `gap` after the text (a note or mark printed at the right edge).
        case lineEnd
    }

    /// How the label and the trailing piece line up (`.center` for the page header, `.firstTextBaseline` for eyebrows).
    let alignment: VerticalAlignment
    /// The least space between the end of the label's text and the trailing piece.
    let gap: CGFloat
    /// Space between the label and a trailing piece that moved under it (the index card's eyebrow keeps the mock's 3 pt).
    var lineGap: CGFloat = 2
    /// Where the trailing piece goes on the label's line.
    var placement: TrailingPlacement = .afterText

    /// Extra width the row keeps after its content when the offer allows (see the type comment).
    private static let slack: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let row: LabelStampRow = arrange(subviews, width: proposal.width)
        return row.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let label = subviews.first else { return }
        let offered: CGFloat? = proposal.width.flatMap { width in width.isFinite ? width : nil }
        let row: LabelStampRow = arrange(subviews, width: offered ?? bounds.width)
        let labelPoint = CGPoint(x: bounds.minX + row.labelOrigin.x, y: bounds.minY + row.labelOrigin.y)
        label.place(at: labelPoint, anchor: .topLeading, proposal: row.labelOffer)
        if subviews.count > 1 {
            let trailingPoint = CGPoint(x: bounds.minX + row.trailingOrigin.x, y: bounds.minY + row.trailingOrigin.y)
            subviews[1].place(at: trailingPoint, anchor: .topLeading, proposal: row.trailingOffer)
        }
    }

    /// The row for one offered width (`nil`: the ideal size, i.e. the natural width of both pieces on one line).
    private func arrange(_ subviews: Subviews, width offered: CGFloat?) -> LabelStampRow {
        guard let label = subviews.first else { return LabelStampRow() }
        let trailing: LayoutSubview? = subviews.count > 1 ? subviews[1] : nil
        let gapWidth: CGFloat = trailing == nil ? 0 : gap
        let labelIdeal: CGFloat = label.sizeThatFits(.unspecified).width
        let trailingIdeal: CGFloat = trailing?.sizeThatFits(.unspecified).width ?? 0
        let natural: CGFloat = labelIdeal + gapWidth + trailingIdeal
        let width: CGFloat = offered ?? natural
        let pieces = LabelStampPieces(label: label, trailing: trailing, labelIdeal: labelIdeal, trailingIdeal: trailingIdeal)
        if natural <= width {
            return inline(pieces, labelWidth: width - gapWidth - trailingIdeal, width: width)
        }
        guard let trailingPiece = trailing else {
            return inline(pieces, labelWidth: width, width: width)
        }
        return stacked(label, trailingPiece, width: width)
    }

    /// Label and trailing piece on one line: the label is offered `labelWidth` (its ideal width when that is unbounded); the
    /// trailing piece starts right after the label's text (`labelIdeal`, at most the width the label takes) or at the end of the
    /// line (`.lineEnd`, never closer than `gap` to the text), and is offered the rest of the line.
    private func inline(_ pieces: LabelStampPieces, labelWidth: CGFloat, width: CGFloat) -> LabelStampRow {
        var row = LabelStampRow()
        let labelOfferWidth: CGFloat? = labelWidth.isFinite ? labelWidth : nil
        row.labelOffer = ProposedViewSize(width: labelOfferWidth, height: nil)
        let labelSize: ViewDimensions = pieces.label.dimensions(in: row.labelOffer)
        let afterText: CGFloat = min(pieces.labelIdeal, labelSize.width) + gap
        let trailingX: CGFloat
        if pieces.trailing == nil {
            trailingX = labelSize.width
        } else if placement == .lineEnd, width.isFinite {
            trailingX = max(afterText, width - pieces.trailingIdeal)
        } else {
            trailingX = afterText
        }
        row.trailingOffer = ProposedViewSize(width: max(width - trailingX, 0), height: nil)
        let trailingSize: ViewDimensions? = pieces.trailing?.dimensions(in: row.trailingOffer)
        let labelGuide: CGFloat = labelSize[alignment]
        let trailingGuide: CGFloat = trailingSize?[alignment] ?? labelGuide
        let reference: CGFloat = max(labelGuide, trailingGuide)
        row.labelOrigin = CGPoint(x: 0, y: reference - labelGuide)
        row.trailingOrigin = CGPoint(x: trailingX, y: reference - trailingGuide)
        let trailingWidth: CGFloat = trailingSize?.width ?? 0
        let trailingHeight: CGFloat = trailingSize?.height ?? 0
        let height: CGFloat = max(row.labelOrigin.y + labelSize.height, row.trailingOrigin.y + trailingHeight)
        let contentWidth: CGFloat = max(trailingX + trailingWidth, labelSize.width)
        let reportsSlack: Bool = placement == .afterText || pieces.trailing == nil
        row.size = CGSize(width: reportsSlack ? Self.withSlack(contentWidth, offered: width) : contentWidth, height: height)
        return row
    }

    /// The trailing piece under the label, both offered the whole line.
    private func stacked(_ label: LayoutSubview, _ trailing: LayoutSubview, width: CGFloat) -> LabelStampRow {
        var row = LabelStampRow()
        row.labelOffer = ProposedViewSize(width: width, height: nil)
        row.trailingOffer = row.labelOffer
        let labelSize: CGSize = label.sizeThatFits(row.labelOffer)
        let trailingSize: CGSize = trailing.sizeThatFits(row.trailingOffer)
        row.trailingOrigin = CGPoint(x: 0, y: labelSize.height + lineGap)
        let contentWidth: CGFloat = max(labelSize.width, trailingSize.width)
        row.size = CGSize(width: Self.withSlack(contentWidth, offered: width), height: row.trailingOrigin.y + trailingSize.height)
        return row
    }

    /// The content width plus up to `slack` of the room the offer leaves (all of it when the offer is unbounded).
    private static func withSlack(_ content: CGFloat, offered: CGFloat) -> CGFloat {
        guard content.isFinite else { return content }
        let room: CGFloat = offered.isFinite ? max(offered - content, 0) : slack
        return content + min(slack, room)
    }
}

/// The two pieces of a `LabelStampLayout` row with their ideal widths.
private struct LabelStampPieces {
    let label: LayoutSubview
    let trailing: LayoutSubview?
    let labelIdeal: CGFloat
    let trailingIdeal: CGFloat
}

/// `LabelStampLayout` worked out for one width: what each piece is offered, where it goes, and the row's size.
private struct LabelStampRow {
    var labelOffer = ProposedViewSize(width: 0, height: 0)
    var labelOrigin: CGPoint = .zero
    var trailingOffer = ProposedViewSize(width: 0, height: 0)
    var trailingOrigin: CGPoint = .zero
    var size: CGSize = .zero
}
