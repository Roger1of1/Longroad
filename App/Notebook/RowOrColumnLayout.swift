import SwiftUI

/// Pieces side by side when they all fit on the line at their natural widths, otherwise under one another (or in rows of
/// `wrappedColumns`): what `ViewThatFits(in: .horizontal) { HStack { … } VStack { … } }` drew, with one set of views.
///
/// Why (Mac close-out of 23 October 2026): the accessibility audit steps the text size while it checks for clipped text, and
/// `ViewThatFits` holds each arrangement as views of its own and switches between them as the text grows. Every text the
/// audit flagged on the slope page ("Your usual range", "Sleeping heart rate", "Last 28 nights") and the "Delete everything"
/// button sat in a `ViewThatFits` that the pseudo-language had already pushed to its second arrangement, and only there: in
/// English, with the first arrangement drawn, the same texts passed. The lock card's unnamed finding sits among two such
/// `ViewThatFits`, and the slope page's unnamed hit-area finding is the only one on a page whose `ViewThatFits` holds a second
/// copy of cells that carry a value (the tier scale). Other projects report audit findings from views that a size step
/// replaced, gone once the same views lasted through the sweep. A layout keeps one set of views whatever it arranges. This is
/// the best-supported reading, not a measured one: the audit lab's round 2 (`AuditLabScreen`, variants Q and R) measures it.
///
/// - The fit test is `ViewThatFits`'s: the sum of the pieces' ideal widths plus the spacings against the offered width.
/// - On one line each piece gets its ideal width (`.natural`), or the line's spare width is shared out between the pieces
///   (`.spread`, the `HStack` with a `Spacer` between two pieces); the pieces line up on `rowAlignment`.
/// - Wrapped, each piece is offered the whole line (`wrappedColumns` 1, the `VStack(alignment: .leading)`) or its column of a
///   grid (`wrappedColumns` 2: the `Grid` with two columns, each as wide as its widest piece, top-leading), `columnSpacing` apart.
///   A grid whose columns, at their widest pieces, would be wider than the line is laid out one piece a line instead (30 November
///   2026): the slope page's four tier cells grow with the text (each at least its 40-pt glyph scaled as footnote and 12 pt), and
///   two of them side by side took 233 pt at AX3 and 301 pt at AX5 of a 216-pt column on a 320-pt layout, past the screen's edge.
struct RowOrColumnLayout: Layout {
    /// How a line of pieces uses spare width.
    enum Distribution: Sendable {
        /// Pieces at their ideal widths, `rowSpacing` apart, from the leading edge.
        case natural
        /// The spare width shared out between the pieces (two pieces: the second at the trailing edge). A piece alone is offered the whole
        /// line: one that fills its width takes it, any other keeps its own.
        case spread
    }

    /// Space between pieces on one line, and between the columns of the wrapped grid.
    let rowSpacing: CGFloat
    /// Space between wrapped lines.
    let columnSpacing: CGFloat
    /// How the pieces on one line line up.
    var rowAlignment: VerticalAlignment = .center
    var distribution: Distribution = .natural
    /// Pieces per wrapped line (1: one under the other).
    var wrappedColumns: Int = 1

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let offered: CGFloat? = proposal.width.flatMap { width in width.isFinite ? width : nil }
        let arrangement: RowOrColumnArrangement = arrange(subviews, width: offered ?? bounds.width)
        for index in subviews.indices {
            let origin: CGPoint = arrangement.origins[index]
            let point = CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y)
            subviews[index].place(at: point, anchor: .topLeading, proposal: arrangement.offers[index])
        }
    }

    private func arrange(_ subviews: Subviews, width offered: CGFloat?) -> RowOrColumnArrangement {
        let ideals: [CGFloat] = subviews.map { subview in subview.sizeThatFits(.unspecified).width }
        let spacing: CGFloat = rowSpacing * CGFloat(max(subviews.count - 1, 0))
        let natural: CGFloat = ideals.reduce(0, +) + spacing
        guard let width = offered.flatMap({ value in value.isFinite ? value : nil }) else {
            return line(subviews, ideals: ideals, width: natural)
        }
        if natural <= width {
            return line(subviews, ideals: ideals, width: width)
        }
        return wrapped(subviews, width: width)
    }

    /// All pieces on one line, `width` wide.
    private func line(_ subviews: Subviews, ideals: [CGFloat], width: CGFloat) -> RowOrColumnArrangement {
        var arrangement = RowOrColumnArrangement()
        let natural: CGFloat = ideals.reduce(0, +) + rowSpacing * CGFloat(max(subviews.count - 1, 0))
        let spare: CGFloat = max(width - natural, 0)
        let gaps: CGFloat = CGFloat(max(subviews.count - 1, 1))
        let extra: CGFloat = distribution == .spread && subviews.count > 1 ? spare / gaps : 0
        var dimensions: [ViewDimensions] = []
        let isAlone: Bool = distribution == .spread && subviews.count == 1
        for index in subviews.indices {
            let offer = ProposedViewSize(width: isAlone ? max(width, ideals[index]) : ideals[index], height: nil)
            arrangement.offers.append(offer)
            dimensions.append(subviews[index].dimensions(in: offer))
        }
        let reference: CGFloat = dimensions.map { size in size[rowAlignment] }.max() ?? 0
        var x: CGFloat = 0
        var height: CGFloat = 0
        for index in subviews.indices {
            let y: CGFloat = reference - dimensions[index][rowAlignment]
            arrangement.origins.append(CGPoint(x: x, y: y))
            height = max(height, y + dimensions[index].height)
            x += dimensions[index].width + rowSpacing + extra
        }
        let used: CGFloat = distribution == .spread ? max(width, natural) : natural
        arrangement.size = CGSize(width: used, height: height)
        return arrangement
    }

    /// A grid of `wrappedColumns` columns while it fits the line, else one piece per line.
    private func wrapped(_ subviews: Subviews, width: CGFloat) -> RowOrColumnArrangement {
        let preferred: Int = max(wrappedColumns, 1)
        let grid: RowOrColumnArrangement = wrapped(subviews, width: width, columns: preferred)
        guard preferred > 1, grid.size.width > width + 0.5 else { return grid }
        return wrapped(subviews, width: width, columns: 1)
    }

    /// One piece per line (`columns` 1) or a grid of `columns` columns, top-leading.
    private func wrapped(_ subviews: Subviews, width: CGFloat, columns requested: Int) -> RowOrColumnArrangement {
        var arrangement = RowOrColumnArrangement()
        let columns: Int = max(requested, 1)
        let columnWidth: CGFloat = columns == 1 ? width : max((width - rowSpacing * CGFloat(columns - 1)) / CGFloat(columns), 0)
        let offer = ProposedViewSize(width: columnWidth, height: nil)
        let sizes: [CGSize] = subviews.map { subview in subview.sizeThatFits(offer) }
        var widths = [CGFloat](repeating: 0, count: columns)
        for index in subviews.indices {
            widths[index % columns] = max(widths[index % columns], sizes[index].width)
        }
        var columnX: [CGFloat] = []
        var x: CGFloat = 0
        for column in 0..<columns {
            columnX.append(x)
            x += widths[column] + rowSpacing
        }
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0
        for index in subviews.indices {
            let column: Int = index % columns
            if column == 0, index > 0 {
                y += lineHeight + columnSpacing
                lineHeight = 0
            }
            arrangement.offers.append(offer)
            arrangement.origins.append(CGPoint(x: columnX[column], y: y))
            lineHeight = max(lineHeight, sizes[index].height)
        }
        let usedWidth: CGFloat = widths.reduce(0, +) + rowSpacing * CGFloat(columns - 1)
        arrangement.size = CGSize(width: usedWidth, height: subviews.isEmpty ? 0 : y + lineHeight)
        return arrangement
    }
}

/// `RowOrColumnLayout` worked out for one width.
private struct RowOrColumnArrangement {
    var offers: [ProposedViewSize] = []
    var origins: [CGPoint] = []
    var size: CGSize = .zero
}
