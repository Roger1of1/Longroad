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

/// One text in the narrowest width at which it takes no more lines than in the width it is offered (`BalancedTextFit`), so that no last
/// line holds a word alone: the headline, the line and the blue box of the pages behind Home's picture (`PageHead`). Leading, and as wide as
/// its lines are. `isOn` false: the whole width, as any text (the accessibility sizes, whose lines hold a word or two anyway).
struct BalancedLayout: Layout {
    var isOn: Bool = true

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let text = subviews.first else { return .zero }
        return text.sizeThatFits(offer(proposal.width, to: text))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let text = subviews.first else { return }
        text.place(at: CGPoint(x: bounds.minX, y: bounds.minY), anchor: .topLeading, proposal: offer(proposal.width ?? bounds.width, to: text))
    }

    /// Without a width to fit, the text's own.
    private func offer(_ width: CGFloat?, to text: LayoutSubview) -> ProposedViewSize {
        guard let width, width.isFinite else { return .unspecified }
        guard isOn else { return ProposedViewSize(width: width, height: nil) }
        let balanced: Double = BalancedTextFit.width(in: Double(width)) { (tried: Double) -> Double in
            Double(text.sizeThatFits(ProposedViewSize(width: CGFloat(tried), height: nil)).height)
        }
        return ProposedViewSize(width: CGFloat(balanced), height: nil)
    }
}
