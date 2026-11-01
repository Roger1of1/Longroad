import Foundation

/// An adaptive strip tolerance for poses that bend far more than the walk (the figure-animation handoff, backlog item 4,
/// "Cost"). Cut at the app's 3 px, a seated pose needs 350–630 strips against the walk's 150–220, most of them in the far
/// thigh and the shins folded at the knee; at 6 px it needs 210–350. So a pose is cut at `coarse` while it needs too many
/// strips at `fine`, and a pose cut at `coarse` strays at most `coarse` PSD px from the lab's bend (0.6 pt on Home at 6 px),
/// only where the limbs fold.
///
/// **One measure, real hysteresis** (the smooth-player research, item 3 step A, 1 November 2026). The decision reads one
/// number on one scale, the pose's strips at `fine`: it goes coarse above `high` and back to fine below `low`, and it stays at
/// least `dwell` seconds in a state. Until then the rule compared the strips at `fine` with `high` and the strips at `coarse`
/// with `low`; for the poses where the first is more than 1.73 times the second (a seated figure folding, `pick_up`), both
/// held at once and the tolerance flipped on consecutive frames (7 switches in 25 ms at 240 Hz as the figure sat down), each
/// flip moving the far thigh by 5–7.5 px.
///
/// **A function of time.** The decisions are taken on a grid of `every` seconds from the stage's start, each from the stage's
/// pose at that grid time (`advance(_:to:)`), not from the frames that happened to be asked for: the same stage and the same
/// time give the same tolerance whatever the frame rate (as the stage itself, a gap longer than
/// `FigureActionPlayer.maxCatchUp` is skipped, the state kept). A decision costs one layout at `fine`, every `every` seconds.
public struct FigureStripBudget: Sendable, Equatable {
    /// The tolerance for most poses (PSD px).
    public var fine: Double
    /// The tolerance for poses over budget (PSD px).
    public var coarse: Double
    /// Strips at `fine` above which a pose is cut at `coarse`.
    public var high: Int
    /// Strips at `fine` below which poses go back to `fine`.
    public var low: Int
    /// The least time (s) the budget stays in a state before it leaves it.
    public var dwell: Double
    /// The decisions' grid (s).
    public var every: Double
    /// Whether poses are cut at `coarse` now.
    public private(set) var isCoarse = false
    /// When the state last changed (s on the stage's clock); never, at first.
    public private(set) var since = -Double.infinity
    /// The next decision's index on the grid from the stage's start.
    private var next = 0

    public init(fine: Double, coarse: Double, high: Int, low: Int, dwell: Double, every: Double) {
        self.fine = fine
        self.coarse = coarse
        self.high = high
        self.low = max(0, min(low, high))
        self.dwell = max(0, dwell)
        self.every = max(1.0 / 240, every)
    }

    /// The tolerance in force (PSD px).
    public var tolerance: Double { isCoarse ? coarse : fine }

    /// One decision at `time` from a pose's strips at `fine`: switches when the strips say so and the state has lasted `dwell`.
    /// Returns whether it switched.
    @discardableResult
    public mutating func decide(stripsAtFine strips: Int, at time: Double) -> Bool {
        // A microsecond's slack: grid times far from the clock's origin (some 8 × 10⁸ s) carry rounding of about 10⁻⁷ s.
        guard time - since >= dwell - 1e-6 else { return false }
        if isCoarse ? strips < low : strips > high {
            isCoarse.toggle()
            since = time
            return true
        }
        return false
    }

    /// Takes the decisions due on the grid up to `time` (each at its grid time, the stage advanced there; none past the stage's
    /// `freezeAt`), then advances `stage` to `time`. Draw the frame with `stage.pose(stripTolerance: tolerance)`.
    public mutating func advance(_ stage: inout FigureActionStage, to time: Double) {
        guard time.isFinite else { return }
        let last = stage.freezeAt.map { min(time, stage.startTime + $0) } ?? time
        let due = Int(((last - stage.startTime) / every + 1e-9).rounded(.down))
        if due >= next {
            // As the stage skips a long gap, so do the decisions: the state is kept, the last stretch decided.
            let catchUp = Int((FigureActionPlayer.maxCatchUp / every).rounded(.up))
            if due - next > catchUp { next = due - catchUp }
            while next <= due {
                let at = stage.startTime + Double(next) * every
                stage.advance(to: at)
                decide(stripsAtFine: stage.pose(stripTolerance: fine).stripCount, at: at)
                next += 1
            }
        }
        stage.advance(to: time)
    }
}

extension FigurePose {
    /// The strips drawn: every part's, except a hidden part's.
    public var stripCount: Int {
        parts.reduce(0) { $0 + ($1.isHidden ? 0 : $1.strips.count) }
    }
}
