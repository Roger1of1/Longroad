import CoreGraphics

/// Whether the moving part of a picture lies in sight in the scroll view that holds it (pure; `SceneAnimationClock`). Plain
/// comparisons rather than `CGRect.intersects`, so that rectangles which only touch give the same answer everywhere.
enum SceneViewport {

    /// Where a scroll view shows its content, in a view's coordinates: the scroll view's bounds (`GeometryProxy.bounds(of:
    /// .scrollView)`, nil outside a scroll view), stretched up to the window's top edge (`windowTop`) when that lies above them.
    /// A scroll view's content shows through the bar above it (Home's picture under the status bar), and whether its bounds take
    /// that strip in or stop at the safe area, counting the strip keeps a figure seen there walking. Below, the bounds hold: Home's
    /// footer stands under its scroll view, and nothing scrolls behind it.
    static func viewport(scrollBounds: CGRect?, windowTop: CGFloat) -> CGRect? {
        guard let scrollBounds, scrollBounds.width > 0, scrollBounds.height > 0, windowTop < scrollBounds.minY else {
            return scrollBounds
        }
        return CGRect(x: scrollBounds.minX, y: windowTop, width: scrollBounds.width, height: scrollBounds.maxY - windowTop)
    }

    /// `reach` (where the figure can draw) and `viewport` (where the scroll view shows its content, `viewport(scrollBounds:
    /// windowTop:)`, in the same coordinates) overlap by some area: a sliver is in sight, an edge shared is not. Outside a scroll
    /// view (`viewport` nil) there is nothing to scroll away from, and an empty `reach` (nothing laid out yet) gives nothing to judge
    /// by: both count as in sight. An empty viewport shows nothing.
    static func shows(_ reach: CGRect, in viewport: CGRect?) -> Bool {
        guard let viewport, reach.width > 0, reach.height > 0 else { return true }
        guard viewport.width > 0, viewport.height > 0 else { return false }
        return reach.minX < viewport.maxX && viewport.minX < reach.maxX
            && reach.minY < viewport.maxY && viewport.minY < reach.maxY
    }

    /// The smallest rectangle that holds every one of `rects`; `.zero` for none. A single rectangle comes back as it is: rebuilt
    /// from its edges, `(x + width) − x` can miss `width` by an ulp (the standing figure's reach, `SceneViewportTests.figureReach`).
    static func enclosing(_ rects: [CGRect]) -> CGRect {
        guard let first = rects.first else { return .zero }
        guard rects.count > 1 else { return first }
        var minX: CGFloat = first.minX
        var minY: CGFloat = first.minY
        var maxX: CGFloat = first.maxX
        var maxY: CGFloat = first.maxY
        for rect in rects.dropFirst() {
            minX = min(minX, rect.minX)
            minY = min(minY, rect.minY)
            maxX = max(maxX, rect.maxX)
            maxY = max(maxY, rect.maxY)
        }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }
}
