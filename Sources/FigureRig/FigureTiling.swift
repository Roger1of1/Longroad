import Foundation

/// A frame's tiles: how each bending part of a pose was cut (`StripLayout`'s quadtree leaves, with how far each reaches past its
/// tile). The same tiles placed on another frame's skeleton (`pose(tiling:)`) draw that frame with this frame's cut, so the two
/// drawings differ by the tessellation alone: what the app probe's `shimmer` measures as the jump a re-cut makes between two
/// frames (the smooth-player research, items 3 and 11). Rigid parts are one strip at any tolerance and have no tiles.
public struct FigureTiling: Sendable, Equatable {
    struct Entry: Sendable, Equatable {
        let part: FigurePart
        let leaves: [StripLayout.Leaf]
    }

    /// The bending parts' tiles, in draw order.
    let entries: [Entry]
    /// The lattice the tiles index (`StripLayout.levels`).
    let levels: Int

    /// The tiles of `part` on a lattice of `levels`, or nil (a rigid part, a part not cut here, another lattice).
    func leaves(_ part: FigurePart, levels: Int) -> [StripLayout.Leaf]? {
        guard levels == self.levels else { return nil }
        return entries.first { $0.part == part }?.leaves
    }

    /// The bending parts' tiles, in all.
    public var tileCount: Int { entries.reduce(0) { $0 + $1.leaves.count } }

    /// The parts whose tiles (or how far they reach) differ from `other`'s.
    public func changedParts(from other: FigureTiling) -> [FigurePart] {
        entries.compactMap { entry in
            other.entries.first { $0.part == entry.part }?.leaves == entry.leaves ? nil : entry.part
        }
    }
}

extension FigureRig {
    /// The tiles `pose()` cuts the current frame into.
    public func tiling() -> FigureTiling {
        layout.tiling(FigureSkin(joints: skeleton(), flex: parameters.flex, skeleton: body.skeleton))
    }

    /// The current frame drawn with `tiling`'s tiles (another frame's cut) instead of its own.
    public func pose(tiling: FigureTiling) -> FigurePose {
        layout.placing(tiling).pose(FigureSkin(joints: skeleton(), flex: parameters.flex, skeleton: body.skeleton))
    }
}

extension FigureActionPlayer {
    /// The tiles `pose()` (or, with a tolerance, a layout at that tolerance) cuts the current frame into.
    public func tiling(stripTolerance: Double? = nil) -> FigureTiling {
        let frame = interpolated()
        // The skin `FigureActionPlayer.pose(_:flex:layout:)` builds.
        let skin = FigureSkin(joints: frame.joints, flex: parameters.flex, hairRotation: frame.hairRotation, tuftRotation: frame.tuftRotation,
                              skeleton: skeleton)
        return layout(stripTolerance).tiling(skin)
    }

    /// `pose()` drawn with `tiling`'s tiles (another frame's cut) instead of its own.
    public func pose(tiling: FigureTiling) -> FigurePose {
        pose(layout: layout.placing(tiling))
    }

    /// The player's own layout, or one at `stripTolerance` (as `FigureActionStage.pose(stripTolerance:)` makes it).
    func layout(_ stripTolerance: Double?) -> StripLayout {
        guard let stripTolerance else { return layout }
        let tolerance = max(0.25, stripTolerance)
        return tolerance == self.stripTolerance ? layout : StripLayout(tolerance: tolerance, hairBends: true)
    }
}

extension FigureActionStage {
    /// The tiles `pose(stripTolerance:)` cuts the latest frame into.
    public func tiling(stripTolerance: Double) -> FigureTiling {
        withEngineNow { (p: FigureActionPlayer) -> FigureTiling in p.tiling(stripTolerance: stripTolerance) }
    }

    /// `pose()` drawn with `tiling`'s tiles (another frame's cut) instead of its own, placed on the ground as `pose()` places it.
    public func pose(tiling: FigureTiling) -> FigurePose {
        withEngineNow { (p: FigureActionPlayer) -> FigurePose in
            let at: (x: Double, y: Double) = FigureGround.point(along: offset(of: p), slopeDegrees: p.slopeDegrees)
            return p.pose(tiling: tiling).moved(x: at.x, y: at.y)
        }
    }
}

extension FigurePart {
    /// The centres of the 4 px cells of the part's image that hold paint (PSD px from the image's top-left): where the part's
    /// drawing can be seen, for measuring how far it moves.
    public var paintedPoints: [(x: Double, y: Double)] {
        let mask = FigureRigArt.paint(self)
        let cell = FigureRigArt.paintCell
        var points: [(x: Double, y: Double)] = []
        for row in 0..<mask.rows {
            for column in 0..<mask.columns where mask.isPainted(column: column, row: row) {
                points.append(((Double(column) + 0.5) * cell, (Double(row) + 0.5) * cell))
            }
        }
        return points
    }
}
