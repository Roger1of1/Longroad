import SwiftUI

/// A label followed by what is printed right after it: an eyebrow's time stamp (mock `.lab` + `.stamp`), the page header's
/// "Page N" and tally (`.date` + `.pgno`), a link's chevron. It lays out like `HStack(alignment:spacing:)` with one difference:
/// the label is offered all the width the line can spare (the line minus what the trailing piece needs), not exactly the width
/// its text ends up using, and the trailing piece is still placed right after the text. Whenever the two fit on one line
/// (all onboarding rows in English and Chinese at the default text size) the result looks exactly like the `HStack`.
///
/// Eyebrows and headings give their label a flexible frame of its own (`.frame(maxWidth: .infinity, alignment: .leading)` after
/// `.fixedSize(horizontal: false, vertical: true)`), so the label's own frame spans the width it is offered instead of hugging
/// its glyphs: the round-4 pattern ("Unlocked", 82a0ee5, a flexible frame on the text itself), the only "Text clipped" fix with
/// a pass on record. Offered width alone leaves a hugging text's frame at its glyphs, and the Mac close-out of 22 October 2026
/// flagged such texts although they were offered more than they used (below). The trailing piece still starts right after the
/// text, not after the label's frame: the layout places it at the label's ideal width (at most the width the label takes) plus
/// `gap`, so the label's frame runs on under it, empty. With a flexible label the row takes the line it is offered; every such
/// label sits in a full-width column or row, so nothing moves. Button labels (`RunningHead`, "Tap to show", the night-data link)
/// keep hugging labels: a flexible label would make the button fill the line.
///
/// Why, and how sure: this is an experiment, not a verified fix. The accessibility audit's "Text clipped" check ("may be clipped
/// at larger Dynamic Type sizes") reports texts that none of the screenshots show cut. The hypothesis behind this layout is that
/// the check fires on a text offered exactly its own measured width, which is what an `HStack` does on placement. It goes back
/// to Mac round 4, where "Unlocked" passed after it got a flexible frame, although that change also replaced a system `Label`.
/// A flexible frame on the label inside an `HStack` would push the stamp to the far edge; this layout gives the label the room
/// and keeps the stamp. The Mac close-out of 22 October 2026 contradicts the offered-width hypothesis. "Weather Weather" in the
/// same eyebrow (an `HStack` then) was flagged on Home (y 584) but not on the scene page (y ≈ 619). "Steep Steep" was flagged
/// although its tier column offered it about 14 pt more than it used, while the widest words of their columns, "Flat Flat" and
/// "Gentle Gentle", passed. "Now Now" was flagged with 20 pt to spare in its 50 pt margin frame, and "Today Today" in the same
/// frame was not. The flags seem to follow a text's position and string, and the tracked small-caps styles, more than the width
/// it is offered; hence the flexible labels above, whose own frames the audit may measure instead. `AuditLabTests` measures both
/// with paired variants at controlled sub-point positions. Until it has, every use of this layout is a hypothesis under test,
/// kept because it looks like the `HStack` whenever both pieces fit on one line. If the lab points at font metrics, the fix
/// belongs in the type styles (`Shared/Notebook`), and these rows can go back to plain stacks.
///
/// - At most two subviews: the label, then an optional trailing piece (a third one would not be placed by this layout).
/// - When the two do not fit on one line (long translations, accessibility sizes): a trailing piece that cannot get narrower
///   (the page number and tally, a chevron) stays after the label and the label wraps, as with an `HStack` where the label has
///   the higher layout priority; a trailing text (a stamp) goes on its own line under the label, `lineGap` below it, instead of
///   both being squeezed into narrow columns.
/// - The row reports up to `slack` points more width than its content when the offer has room, so a parent that places it at
///   exactly the width it reported (a button label) still leaves the label that much room. Placement recomputes from the width
///   it is offered and never offers a text less than it took when measured, so the text wraps the same way.
/// - An unbounded offer (a stack probing how wide the row can grow) offers the label its ideal width, so a flexible label does
///   not make the row infinitely wide; the row then reports its natural width plus `slack`, as with a hugging label.
/// - The trailing piece follows the label's ideal width, so a label that takes more width than its text (a flexible frame, or a
///   view that reports slack) does not push it further right. A wrapped label is taken at the width it takes.
struct LabelStampLayout: Layout {
    /// How the label and the trailing piece line up (`.center` for the page header, `.firstTextBaseline` for eyebrows).
    let alignment: VerticalAlignment
    /// Space between the end of the label's text and the trailing piece.
    let gap: CGFloat
    /// Space between the label and a trailing text that moved under it (the index card's eyebrow keeps the mock's 3 pt).
    var lineGap: CGFloat = 2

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
        if natural <= width {
            return inline(label, trailing, labelWidth: width - gapWidth - trailingIdeal, labelIdeal: labelIdeal, width: width)
        }
        guard let trailingPiece = trailing else {
            return inline(label, nil, labelWidth: width, labelIdeal: labelIdeal, width: width)
        }
        let trailingMinimum: CGFloat = trailingPiece.sizeThatFits(ProposedViewSize(width: 0, height: nil)).width
        if trailingMinimum >= trailingIdeal - 0.5 {
            let labelWidth: CGFloat = max(width - gapWidth - trailingMinimum, 0)
            return inline(label, trailingPiece, labelWidth: labelWidth, labelIdeal: labelIdeal, width: width)
        }
        return stacked(label, trailingPiece, width: width)
    }

    /// Label and trailing piece on one line: the label is offered `labelWidth` (its ideal width when that is unbounded), the
    /// trailing piece starts right after the label's text (`labelIdeal`, at most the width the label takes: a flexible label
    /// takes the whole offer, a wrapped one ends at it) and is offered the rest of the line.
    private func inline(
        _ label: LayoutSubview,
        _ trailing: LayoutSubview?,
        labelWidth: CGFloat,
        labelIdeal: CGFloat,
        width: CGFloat
    ) -> LabelStampRow {
        var row = LabelStampRow()
        let labelOfferWidth: CGFloat? = labelWidth.isFinite ? labelWidth : nil
        row.labelOffer = ProposedViewSize(width: labelOfferWidth, height: nil)
        let labelSize: ViewDimensions = label.dimensions(in: row.labelOffer)
        let textWidth: CGFloat = min(labelIdeal, labelSize.width)
        let trailingX: CGFloat = trailing == nil ? labelSize.width : textWidth + gap
        row.trailingOffer = ProposedViewSize(width: max(width - trailingX, 0), height: nil)
        let trailingSize: ViewDimensions? = trailing?.dimensions(in: row.trailingOffer)
        let labelGuide: CGFloat = labelSize[alignment]
        let trailingGuide: CGFloat = trailingSize?[alignment] ?? labelGuide
        let reference: CGFloat = max(labelGuide, trailingGuide)
        row.labelOrigin = CGPoint(x: 0, y: reference - labelGuide)
        row.trailingOrigin = CGPoint(x: trailingX, y: reference - trailingGuide)
        let trailingWidth: CGFloat = trailingSize?.width ?? 0
        let trailingHeight: CGFloat = trailingSize?.height ?? 0
        let height: CGFloat = max(row.labelOrigin.y + labelSize.height, row.trailingOrigin.y + trailingHeight)
        // The label's frame never reaches past the row (a flexible label is as wide as its offer, beyond the trailing piece).
        let contentWidth: CGFloat = max(trailingX + trailingWidth, labelSize.width)
        row.size = CGSize(width: Self.withSlack(contentWidth, offered: width), height: height)
        return row
    }

    /// The trailing text under the label, both offered the whole line.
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

/// `LabelStampLayout` worked out for one width: what each piece is offered, where it goes, and the row's size.
private struct LabelStampRow {
    var labelOffer = ProposedViewSize(width: 0, height: 0)
    var labelOrigin: CGPoint = .zero
    var trailingOffer = ProposedViewSize(width: 0, height: 0)
    var trailingOrigin: CGPoint = .zero
    var size: CGSize = .zero
}
