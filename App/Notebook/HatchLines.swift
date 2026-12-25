import SwiftUI

/// 斜线阴影：一道道 1 pt 的「/」斜线，垂直间距 5 pt
///（样稿 `repeating-linear-gradient(135deg, var(--hatch) 0 1px, transparent 1px 5px)`）。只是纹样；颜色由调用方填。
/// It fills the two simple rules' bars of the forecast scorecard (`ForecastScorecardSection`). Until 25 December 2026 it also
/// drew body age's likely range and the veil over it (D-UI-9; both left with D-UI-25).
///
/// Every line is cut at the frame's left and right edges, so the path never reaches past the frame (30 November 2026). The
/// lines used to run a whole height past both edges and leave the trimming to the caller's clip: nothing showed, but the views
/// it is drawn in took the path's reach as their frame for VoiceOver and the UI tests. The Body age chart (150 pt high) read
/// 150 pt wider than itself on each side, and `NotebookFitTests` found it past the screen's edges at every text size (the
/// 8b45bab5 Mac round).
struct HatchLines: Shape {
    let spacing: CGFloat
    let lineWidth: CGFloat

    init(spacing: CGFloat = 5, lineWidth: CGFloat = 1) {
        self.spacing = spacing
        self.lineWidth = lineWidth
    }

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        guard spacing > 0, rect.width > 0, rect.height > 0 else { return path }
        // 45° 的线沿横向每隔 spacing·√2 一条，垂直间距才是 spacing；从左下角往外多铺一个高度，盖满整个框，每条再按框的左右边裁齐。
        let step: CGFloat = spacing * 2.0.squareRoot()
        let half: CGFloat = lineWidth * 2.0.squareRoot() / 2
        var x: CGFloat = rect.minX - rect.height
        while x < rect.maxX {
            let line: [CGPoint] = [
                CGPoint(x: x - half, y: rect.maxY),
                CGPoint(x: x + rect.height - half, y: rect.minY),
                CGPoint(x: x + rect.height + half, y: rect.minY),
                CGPoint(x: x + half, y: rect.maxY),
            ]
            let inside: [CGPoint] = cut(cut(line, at: rect.minX, keepsRight: true), at: rect.maxX, keepsRight: false)
            if inside.count >= 3 {
                path.addLines(inside)
                path.closeSubpath()
            }
            x += step
        }
        return path
    }

    /// The part of `polygon` on one side of the vertical line at `x` (right of it with `keepsRight`, else left), the line
    /// included. A line runs the frame's full height, so cutting it at the left and right edges keeps it inside the frame.
    nonisolated private func cut(_ polygon: [CGPoint], at x: CGFloat, keepsRight: Bool) -> [CGPoint] {
        guard let last = polygon.last else { return [] }
        var kept: [CGPoint] = []
        var previous: CGPoint = last
        for point in polygon {
            let pointKept: Bool = keepsRight ? point.x >= x : point.x <= x
            let previousKept: Bool = keepsRight ? previous.x >= x : previous.x <= x
            // One end on each side: the two differ in x, so the edge crosses the line once.
            if pointKept != previousKept {
                let share: CGFloat = (x - previous.x) / (point.x - previous.x)
                kept.append(CGPoint(x: x, y: previous.y + share * (point.y - previous.y)))
            }
            if pointKept { kept.append(point) }
            previous = point
        }
        return kept
    }
}
