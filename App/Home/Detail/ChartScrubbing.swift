import AppPresentation
import SwiftUI

// Charts you can read with a finger (product v3, "A metric's page"): a drag sideways along a chart puts a hairline cursor on the
// nearest point, with a small readout (the value with its unit, and the day), and gives one selection tick for each point passed;
// lifting the finger takes it away. The page still scrolls: a drag only counts as a scrub when it is clearly sideways
// (`ChartScrub.isScrub`, the rule that moves a landing card), decided once at the start of the drag. The rules of where a touch
// lands and which point is nearest are `ChartScrub` (AppPresentation, tested); this file measures and draws.
//
// VoiceOver: the chart stays the one element it was (its label), and is adjustable: swipe up or down steps from point to point,
// and the value then is that point's readout. Not an `AXChartDescriptor`: its titles and categories are plain `String`s, and
// the app's language is the SwiftUI environment's, not the system's, so a descriptor would speak the system language.

/// One point a chart offers the scrubber: where it is drawn (fractions of the plot, as the chart's shapes take them) and what the
/// readout says about it.
struct ChartScrubPoint {
    let marker: ChartPoint
    let readout: Text
}

extension View {
    /// Lets a finger read the chart: the cursor, the readout and the tick, and adjustable VoiceOver. `insets` are the chart's own
    /// (the plot inside the frame this is applied to), `summary` is what VoiceOver says for the chart before a point is chosen.
    func chartScrubbing(points: [ChartScrubPoint], insets: ChartInsets, summary: Text) -> some View {
        modifier(ChartScrubbing(points: points, insets: insets, summary: summary))
    }
}

private struct ChartScrubbing: ViewModifier {
    let points: [ChartScrubPoint]
    let insets: ChartInsets
    let summary: Text

    /// The point the cursor is on (nil: no cursor).
    @State private var selected: Int?
    /// This drag has been counted as a scrub.
    @State private var scrubbing: Bool = false
    @State private var size: CGSize = .zero

    @ScaledMetric(relativeTo: .caption) private var dotRadius: CGFloat = 5

    func body(content: Content) -> some View {
        content
            .overlay {
                cursor
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .onGeometryChange(for: CGSize.self) { proxy in
                proxy.size
            } action: { newSize in
                size = newSize
            }
            .simultaneousGesture(drag)
            .choiceFeedback(selected)
            .accessibilityValue(selected.flatMap(readout) ?? summary)
            .accessibilityHint(Text("detail.scrub.hint"))
            .accessibilityAdjustableAction { direction in
                step(direction)
            }
    }

    // MARK: - Touch

    private var drag: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { (value: DragGesture.Value) in
                if !scrubbing {
                    let sideways: Bool = ChartScrub.isScrub(dx: Double(value.translation.width), dy: Double(value.translation.height))
                    guard sideways else { return }
                    scrubbing = true
                }
                select(atX: value.location.x)
            }
            .onEnded { (_: DragGesture.Value) in
                scrubbing = false
                selected = nil
            }
    }

    private func select(atX x: CGFloat) {
        let plot: CGRect = insets.plot(in: CGRect(origin: .zero, size: size))
        let fraction: Double = ChartScrub.fraction(ofX: Double(x), plotMinX: Double(plot.minX), plotWidth: Double(plot.width))
        let positions: [Double] = points.map { point in point.marker.x }
        let nearest: Int? = ChartScrub.nearestIndex(to: fraction, in: positions)
        if nearest != selected {
            selected = nearest
        }
    }

    // MARK: - VoiceOver

    private func step(_ direction: AccessibilityAdjustmentDirection) {
        guard !points.isEmpty else { return }
        let last: Int = points.count - 1
        if direction == .increment {
            selected = min((selected ?? -1) + 1, last)
        } else {
            selected = max((selected ?? points.count) - 1, 0)
        }
    }

    private func readout(_ index: Int) -> Text? {
        points.indices.contains(index) ? points[index].readout : nil
    }

    // MARK: - Drawing

    @ViewBuilder
    private var cursor: some View {
        if let index = selected, points.indices.contains(index) {
            let rect = CGRect(origin: .zero, size: size)
            let plot: CGRect = insets.plot(in: rect)
            let at: CGPoint = insets.point(points[index].marker, in: rect)
            let fraction: Double = ChartScrub.fraction(ofX: Double(at.x), plotMinX: Double(plot.minX), plotWidth: Double(plot.width))
            ZStack(alignment: .topLeading) {
                Rectangle()
                    .fill(NotebookColor.ink.color)
                    .frame(width: NotebookMetrics.hairline, height: plot.height)
                    .position(x: at.x, y: plot.midY)
                Circle()
                    .fill(NotebookColor.pen.color)
                    .overlay { Circle().stroke(NotebookColor.piece.color, lineWidth: 1.5) }
                    .frame(width: dotRadius * 2, height: dotRadius * 2)
                    .position(x: at.x, y: at.y)
                ScrubReadoutLayout(anchorX: at.x, side: ChartScrub.readoutSide(at: fraction)) {
                    points[index].readout
                        .notebookText(.fine, color: NotebookColor.ink)
                        .lineLimit(1)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background {
                            RoundedRectangle(cornerRadius: 5)
                                .fill(NotebookColor.piece.color)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 5)
                                        .stroke(NotebookColor.rule.color, lineWidth: NotebookMetrics.hairline)
                                }
                        }
                }
                .frame(width: size.width, alignment: .topLeading)
            }
        }
    }
}

/// Places its one subview at the cursor, on the side `ChartScrub.readoutSide` gives, kept inside its own edges, along the top.
private struct ScrubReadoutLayout: Layout {
    let anchorX: CGFloat
    let side: ChartScrub.ReadoutSide

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size: CGSize = subviews.first?.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil)) ?? .zero
        return CGSize(width: proposal.width ?? size.width, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let subview = subviews.first else { return }
        let size: CGSize = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
        var x: CGFloat
        switch side {
        case .trailing: x = anchorX + 6
        case .center: x = anchorX - size.width / 2
        case .leading: x = anchorX - size.width - 6
        }
        x = min(max(x, 0), max(bounds.width - size.width, 0))
        subview.place(at: CGPoint(x: bounds.minX + x, y: bounds.minY), anchor: .topLeading, proposal: ProposedViewSize(size))
    }
}
