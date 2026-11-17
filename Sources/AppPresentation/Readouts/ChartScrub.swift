import Foundation

/// Reading a chart with a finger (product v3, "A metric's page"): a drag sideways along a chart puts a hairline cursor on the
/// nearest point and a readout beside it. The rules here are pure: where a touch falls on a plot, which point is nearest, whether
/// a drag is a scrub at all (so the page still scrolls), and on which side of the cursor the readout sits so it stays on the card.
/// The views (`NightsChart`, `WeeklyAgeChart`, `StepsChart`) only measure and draw.
public enum ChartScrub {

    /// Where a touch at `x` falls on a plot that starts at `plotMinX` and is `plotWidth` wide, as a fraction of the plot
    /// (0 at its left edge, 1 at its right), kept inside 0...1. A plot with no width reads 0.
    public static func fraction(ofX x: Double, plotMinX: Double, plotWidth: Double) -> Double {
        guard plotWidth > 0, plotWidth.isFinite, x.isFinite else { return 0 }
        return min(max((x - plotMinX) / plotWidth, 0), 1)
    }

    /// The index of the position nearest to `fraction`. `positions` are the points' fractions across the plot, ascending (evenly
    /// spaced nights, or the moments of a day); a tie goes to the earlier point. Nil when there are no points.
    public static func nearestIndex(to fraction: Double, in positions: [Double]) -> Int? {
        guard !positions.isEmpty, fraction.isFinite else { return nil }
        var best: Int = 0
        var bestDistance: Double = abs(positions[0] - fraction)
        for index in positions.indices.dropFirst() {
            let distance: Double = abs(positions[index] - fraction)
            if distance < bestDistance {
                best = index
                bestDistance = distance
            }
        }
        return best
    }

    /// The fractions of `count` evenly spaced points across a plot (a single point sits in the middle), as the nights' and weeks'
    /// charts place them.
    public static func evenPositions(count: Int) -> [Double] {
        guard count > 0 else { return [] }
        guard count > 1 else { return [0.5] }
        return (0..<count).map { index in Double(index) / Double(count - 1) }
    }

    /// Whether a drag of (`dx`, `dy`) points is a scrub: sideways by the same rule that moves a landing card
    /// (`NotebookMotion.Paper.dragsSideways`), so a mostly vertical drag stays the page's scroll.
    public static func isScrub(dx: Double, dy: Double) -> Bool {
        NotebookMotion.Paper.dragsSideways(dx: dx, dy: dy)
    }

    /// Which side of the cursor the readout is drawn on.
    public enum ReadoutSide: Sendable, Equatable {
        /// The readout starts at the cursor and runs right (the cursor is near the plot's left edge).
        case trailing
        /// The readout is centred on the cursor.
        case center
        /// The readout ends at the cursor and runs left (near the right edge).
        case leading
    }

    /// The side a readout takes for a cursor at `fraction`: centred in the middle of the plot, pushed away from an edge within
    /// `edge` of it so the readout stays inside the card.
    public static func readoutSide(at fraction: Double, edge: Double = 0.22) -> ReadoutSide {
        if fraction < edge { return .trailing }
        if fraction > 1 - edge { return .leading }
        return .center
    }
}
