import Foundation

/// An adaptive strip tolerance for poses that bend far more than the walk (the figure-animation handoff, backlog item 4,
/// "Cost"). Cut at the app's 3 px, a seated pose needs 350–630 strips against the walk's 150–220, most of them in the far
/// thigh and the shins folded at the knee; at 6 px it needs 210–350. So a pose with more than `high` strips at `fine` is cut
/// at `coarse` instead, until a pose at `coarse` has fewer than `low` strips; the gap between the two keeps a pose near the
/// threshold from switching to and fro, and a pose cut at `coarse` strays at most `coarse` PSD px from the lab's bend (0.6 pt on
/// Home at 6 px), only where the limbs fold. Pure: the same poses give the same choices.
public struct FigureStripBudget: Sendable, Equatable {
    /// The tolerance for most poses (PSD px).
    public var fine: Double
    /// The tolerance for poses over budget (PSD px).
    public var coarse: Double
    /// Strips at `fine` above which a pose is cut at `coarse`.
    public var high: Int
    /// Strips at `coarse` below which poses go back to `fine`.
    public var low: Int
    /// Whether poses are cut at `coarse` now.
    public private(set) var isCoarse = false

    public init(fine: Double, coarse: Double, high: Int, low: Int) {
        self.fine = fine
        self.coarse = coarse
        self.high = high
        self.low = low
    }

    /// The pose `layout` cuts (given a tolerance) at the tolerance in force, switching when its strips say so: one layout a
    /// frame, two on the frame that switches.
    public mutating func pose(_ layout: (Double) -> FigurePose) -> FigurePose {
        if isCoarse {
            let pose = layout(coarse)
            guard pose.stripCount < low else { return pose }
            isCoarse = false
            return layout(fine)
        }
        let pose = layout(fine)
        guard pose.stripCount > high else { return pose }
        isCoarse = true
        return layout(coarse)
    }
}

extension FigurePose {
    /// The strips drawn: every part's, except a hidden part's.
    public var stripCount: Int {
        parts.reduce(0) { $0 + ($1.isHidden ? 0 : $1.strips.count) }
    }
}
