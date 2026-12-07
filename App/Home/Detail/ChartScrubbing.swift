import AppPresentation
import SwiftUI
import UIKit

// Charts you can read with a finger (product v3, "A metric's page"): a drag sideways along a chart puts a hairline cursor on the
// nearest point, with a small readout (the value with its unit, and the day), and gives one selection tick for each point passed;
// lifting the finger takes it away. The rules of where a touch lands and which point is nearest are `ChartScrub` (AppPresentation,
// tested); this file measures and draws.
//
// The page still scrolls from a chart. The finger is read by a UIKit pan over the chart (`ChartScrubTouch`) that is asked, before
// it takes the touch, whether the drag so far is clearly sideways (`ChartScrub.isScrub`, the rule that moves a landing card), and
// declines anything else; the page's scroll view waits for that answer, so a vertical or diagonal drag is the page's and a scrub
// never moves the page. A SwiftUI `DragGesture` (the first version) cannot decline: it takes the touch at its minimum distance
// whichever way the finger goes and only then learns the direction, and whether the scroll view still gets that touch is left
// to the platform. In the Mac round on 477ff45c (17 November 2026) the body-age page did not move for six swipes.
//
// VoiceOver: the chart stays the one element it was (its label), and is adjustable: swipe up or down steps from point to point,
// and the value then is that point's readout. Not an `AXChartDescriptor`: its titles and categories are plain `String`s, and
// the app's language is the SwiftUI environment's, not the system's, so a descriptor would speak the system language.

/// One point a chart offers the scrubber: where it is drawn (fractions of the plot, as the chart's shapes take them) and what the
/// readout says about it.
struct ChartScrubPoint {
    let marker: ChartPoint
    let readout: Text
    /// What VoiceOver says for the point, where it differs from the readout (units spelled out: "milliseconds", "毫秒", not "ms").
    var spoken: Text? = nil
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
    @State private var size: CGSize = .zero

    @ScaledMetric(relativeTo: .caption) private var dotRadius: CGFloat = 5

    func body(content: Content) -> some View {
        content
            .overlay {
                ChartScrubTouch(onMove: { (x: CGFloat) in select(atX: x) }, onEnd: { selected = nil })
                    .accessibilityHidden(true)
            }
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
            .choiceFeedback(selected)
            // A new set of points (another range chosen) takes the old cursor away (outside review A-17).
            .onChange(of: points.count) {
                selected = nil
            }
            .accessibilityValue(selected.flatMap(spoken) ?? summary)
            .accessibilityHint(Text("detail.scrub.hint"))
            .accessibilityAdjustableAction { direction in
                step(direction)
            }
    }

    // MARK: - Touch

    /// The finger at `x`, in the chart's own coordinates (`ChartScrubTouch` lies exactly over the chart): the cursor goes to the
    /// nearest point.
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

    /// What VoiceOver says for the point at `index`: its spoken words, else its readout.
    private func spoken(_ index: Int) -> Text? {
        guard points.indices.contains(index) else { return nil }
        return points[index].spoken ?? points[index].readout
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

/// The finger's part of the scrubber: a clear view exactly over the chart whose pan begins only on a clearly sideways drag
/// (`ChartScrubPan`), and tells where the finger is across the chart while it moves (`onMove`, the chart's own x) and when it
/// lifts (`onEnd`). It is no accessibility element: the chart is one, adjustable.
private struct ChartScrubTouch: UIViewRepresentable {
    let onMove: (CGFloat) -> Void
    let onEnd: () -> Void

    func makeCoordinator() -> ChartScrubPan {
        ChartScrubPan()
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.backgroundColor = .clear
        view.isOpaque = false
        view.isAccessibilityElement = false
        context.coordinator.attach(to: view)
        context.coordinator.onMove = onMove
        context.coordinator.onEnd = onEnd
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.onMove = onMove
        context.coordinator.onEnd = onEnd
    }
}

/// The pan over a chart and its two rules (UIKit's, which the gesture system applies before any touch is taken):
/// - it begins only when the drag so far is clearly sideways (`ChartScrub.isScrub` on its translation), and fails on any other;
/// - a scroll view's pan waits for it to fail, so the page scrolls on every drag the chart declines and stays still under a scrub.
@MainActor
private final class ChartScrubPan: NSObject, UIGestureRecognizerDelegate {
    var onMove: (CGFloat) -> Void = { _ in }
    var onEnd: () -> Void = {}

    /// Puts a one-finger pan on `view`, with this as its target and delegate. The target and action need the Objective-C runtime:
    /// without it (the Linux type-check) the view gets none.
    func attach(to view: UIView) {
        #if _runtime(_ObjC)
        let pan = UIPanGestureRecognizer(target: self, action: #selector(panned(_:)))
        pan.maximumNumberOfTouches = 1
        pan.delegate = self
        view.addGestureRecognizer(pan)
        #endif
    }

    #if _runtime(_ObjC)
    @objc private func panned(_ pan: UIPanGestureRecognizer) {
        switch pan.state {
        case .began, .changed:
            onMove(pan.location(in: pan.view).x)
        default:
            // Ended or cancelled (a failed pan sends no action).
            onEnd()
        }
    }
    #endif

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
        let moved: CGPoint = pan.translation(in: pan.view)
        return ChartScrub.isScrub(dx: Double(moved.x), dy: Double(moved.y))
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer, shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        otherGestureRecognizer is UIPanGestureRecognizer && otherGestureRecognizer.view is UIScrollView
    }
}
