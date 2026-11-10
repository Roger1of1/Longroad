import Foundation

/// Whether a card is far enough in view for its ink to start (docs/specs/notebook-motion.md, "Ink writes": a chart's line draws
/// when its card first comes into view). Pure; the view gives the card's frame and the scroll view's bounds in one coordinate
/// space (`GeometryProxy.bounds(of: .scrollView)`, as the picture's own clock reads them).
public enum MotionViewport {

    /// True when at least `share` of `frame`'s height lies inside `viewport`, or `points` of it for a frame too tall to show
    /// that share. Outside a scroll view (`viewport` nil) a laid-out frame is in view. A frame with no size is not laid out yet
    /// and is not in view.
    public static func isInView(
        frame: CGRect, viewport: CGRect?, share: Double = NotebookMotion.Ink.inViewShare,
        points: Double = NotebookMotion.Ink.inViewPoints
    ) -> Bool {
        guard frame.height > 0, frame.width > 0 else { return false }
        guard let viewport else { return true }
        guard viewport.height > 0, viewport.width > 0 else { return false }
        let top: Double = max(Double(frame.minY), Double(viewport.minY))
        let bottom: Double = min(Double(frame.maxY), Double(viewport.maxY))
        let needed: Double = min(Double(frame.height) * share, points, Double(viewport.height))
        return bottom - top >= needed - 0.01
    }
}
