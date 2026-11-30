import AppPresentation
import SwiftUI

// Layouts that arrange their pieces by whether they fit the width they are given (30 November 2026; the rules are pure and
// tested, `NotebookLayoutFit` in AppPresentation). Roger, on Beta 2233.2: the Notebook's "Last 7 days" tab and the "You, today"
// page ran off the right edge of his phone. One set of views whatever the arrangement (see `RowOrColumnLayout` for why not
// `ViewThatFits`), so VoiceOver reads the same elements in the same order in each.

/// Reports the width its parent offers it, never its content's: a view that chooses its arrangement by the width it has measures
/// it here (`.onGeometryChange` on this layout's frame). Measured on the content itself, a first arrangement too wide for the
/// width would widen what is measured and keep itself. The content is offered the same width and drawn as wide as it is.
struct OfferedWidthLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let content: CGSize = subviews.first?.sizeThatFits(proposal) ?? .zero
        let offered: CGFloat? = proposal.width.flatMap { width in width.isFinite ? width : nil }
        return CGSize(width: offered ?? content.width, height: content.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(
            at: CGPoint(x: bounds.minX, y: bounds.minY), anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width, height: proposal.height)
        )
    }
}

/// Days in equal columns (`DayStripFit`): all in one row while every column keeps `minimumColumn` and each day's narrowest
/// drawing (its letter, measured at no width: a head gives way to any width), else the fewest even rows (four over three).
/// Each day is offered its column's width and drawn centred in it; rows are `rowSpacing` apart, each as tall as its tallest day,
/// the last row starting under the first column. The days stay in their order, so VoiceOver reads them alike in one row or two.
struct DayStripLayout: Layout {
    /// The least column: the smallest head the strip draws and its ring's room.
    let minimumColumn: CGFloat
    var rowSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let strip: DayStripArrangement = arrange(subviews, width: bounds.width)
        for index in subviews.indices where index < strip.frames.count {
            let frame: CGRect = strip.frames[index]
            subviews[index].place(
                at: CGPoint(x: bounds.minX + frame.midX, y: bounds.minY + frame.minY), anchor: .top,
                proposal: ProposedViewSize(width: frame.width, height: nil)
            )
        }
    }

    private func arrange(_ subviews: Subviews, width offered: CGFloat?) -> DayStripArrangement {
        var strip = DayStripArrangement()
        let count: Int = subviews.count
        guard count > 0 else { return strip }
        let narrowest: [CGFloat] = subviews.map { subview in subview.sizeThatFits(ProposedViewSize(width: 0, height: nil)).width }
        let least: CGFloat = max(minimumColumn, narrowest.max() ?? 0)
        let width: CGFloat = offered.flatMap { value in value.isFinite ? value : nil } ?? least * CGFloat(count)
        let columns: Int = DayStripFit.columns(count: count, width: Double(width), minimumColumn: Double(least))
        let column: CGFloat = width / CGFloat(columns)
        var y: CGFloat = 0
        var start: Int = 0
        while start < count {
            let end: Int = min(start + columns, count)
            var height: CGFloat = 0
            for index in start..<end {
                height = max(height, subviews[index].sizeThatFits(ProposedViewSize(width: column, height: nil)).height)
            }
            for index in start..<end {
                strip.frames.append(CGRect(x: CGFloat(index - start) * column, y: y, width: column, height: height))
            }
            y += height
            start = end
            if start < count { y += rowSpacing }
        }
        strip.size = CGSize(width: width, height: y)
        return strip
    }
}

/// `DayStripLayout` worked out for one width: each day's column and row, and the strip's size.
private struct DayStripArrangement {
    var frames: [CGRect] = []
    var size: CGSize = .zero
}

/// A text that wraps and a piece of its own width, side by side while the text keeps its one-line width or at least half the
/// line (`BesideOrUnderFit`), else one under the other, each offered the whole line. Two subviews: the text, then the piece.
///
/// - `pieceLeads`: the piece comes first, before the text on the line (the body-age veil before its words) and over it when they
///   stack; the row is as wide as its content. Otherwise the piece ends the line, as an `HStack` with a `Spacer` before it put
///   it (a calibration check's count), and goes under the text when they stack; the row takes the whole line.
/// - Beside, the piece is offered its ideal width (at most the line) and the text the rest; they line up on `alignment`.
/// - Unlike an `HStack`, the text is never squeezed into a sliver beside a wide piece, and a piece is never offered more than
///   the line (the veil, a flexible frame up to its size, then takes the line; a count wraps).
struct BesideOrUnderLayout: Layout {
    var pieceLeads: Bool = false
    let gap: CGFloat
    var lineGap: CGFloat = 4
    var alignment: VerticalAlignment = .top

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let offered: CGFloat? = proposal.width.flatMap { width in width.isFinite ? width : nil }
        let arrangement: BesideOrUnderArrangement = arrange(subviews, width: offered ?? bounds.width)
        for index in subviews.indices where index < arrangement.origins.count {
            let origin: CGPoint = arrangement.origins[index]
            subviews[index].place(
                at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y), anchor: .topLeading,
                proposal: arrangement.offers[index]
            )
        }
    }

    private func arrange(_ subviews: Subviews, width offered: CGFloat?) -> BesideOrUnderArrangement {
        guard let text = subviews.first else { return BesideOrUnderArrangement() }
        guard subviews.count > 1 else {
            let offer = ProposedViewSize(width: offered, height: nil)
            let size: CGSize = text.sizeThatFits(offer)
            return BesideOrUnderArrangement(offers: [offer], origins: [.zero], size: size)
        }
        let piece: LayoutSubview = subviews[1]
        let pieceIdeal: CGFloat = piece.sizeThatFits(.unspecified).width
        guard let width = offered.flatMap({ value in value.isFinite ? value : nil }) else {
            return beside(text, piece, pieceWidth: pieceIdeal, textWidth: nil, lineWidth: nil)
        }
        let textIdeal: CGFloat = text.sizeThatFits(.unspecified).width
        if BesideOrUnderFit.fitsBeside(width: Double(width), piece: Double(pieceIdeal), gap: Double(gap), text: Double(textIdeal)) {
            let pieceWidth: CGFloat = min(pieceIdeal, width)
            return beside(text, piece, pieceWidth: pieceWidth, textWidth: max(width - pieceWidth - gap, 0), lineWidth: width)
        }
        return stacked(text, piece, width: width)
    }

    /// The piece and the text on one line: the text offered `textWidth` (nil: its ideal width), lined up on `alignment`.
    private func beside(
        _ text: LayoutSubview, _ piece: LayoutSubview, pieceWidth: CGFloat, textWidth: CGFloat?, lineWidth: CGFloat?
    ) -> BesideOrUnderArrangement {
        var arrangement = BesideOrUnderArrangement()
        let textOffer = ProposedViewSize(width: textWidth, height: nil)
        let pieceOffer = ProposedViewSize(width: pieceWidth, height: nil)
        let textSize: ViewDimensions = text.dimensions(in: textOffer)
        let pieceSize: ViewDimensions = piece.dimensions(in: pieceOffer)
        let reference: CGFloat = max(textSize[alignment], pieceSize[alignment])
        let textY: CGFloat = reference - textSize[alignment]
        let pieceY: CGFloat = reference - pieceSize[alignment]
        let textX: CGFloat
        let pieceX: CGFloat
        let width: CGFloat
        if pieceLeads {
            pieceX = 0
            textX = pieceSize.width + gap
            width = textX + textSize.width
        } else {
            textX = 0
            let natural: CGFloat = textSize.width + gap + pieceSize.width
            width = max(lineWidth ?? natural, natural)
            pieceX = width - pieceSize.width
        }
        arrangement.offers = [textOffer, pieceOffer]
        arrangement.origins = [CGPoint(x: textX, y: textY), CGPoint(x: pieceX, y: pieceY)]
        let height: CGFloat = max(textY + textSize.height, pieceY + pieceSize.height)
        arrangement.size = CGSize(width: width, height: height)
        return arrangement
    }

    /// The piece over the text (`pieceLeads`) or under it, each offered the whole line.
    private func stacked(_ text: LayoutSubview, _ piece: LayoutSubview, width: CGFloat) -> BesideOrUnderArrangement {
        var arrangement = BesideOrUnderArrangement()
        let offer = ProposedViewSize(width: width, height: nil)
        let textSize: CGSize = text.sizeThatFits(offer)
        let pieceSize: CGSize = piece.sizeThatFits(offer)
        let first: CGFloat = pieceLeads ? pieceSize.height : textSize.height
        let textY: CGFloat = pieceLeads ? first + lineGap : 0
        let pieceY: CGFloat = pieceLeads ? 0 : first + lineGap
        arrangement.offers = [offer, offer]
        arrangement.origins = [CGPoint(x: 0, y: textY), CGPoint(x: 0, y: pieceY)]
        let contentWidth: CGFloat = max(textSize.width, pieceSize.width)
        arrangement.size = CGSize(
            width: pieceLeads ? contentWidth : width, height: textSize.height + lineGap + pieceSize.height
        )
        return arrangement
    }
}

/// `BesideOrUnderLayout` worked out for one width: what the text and the piece are offered, where they go, and the size.
private struct BesideOrUnderArrangement {
    var offers: [ProposedViewSize] = []
    var origins: [CGPoint] = []
    var size: CGSize = .zero
}
