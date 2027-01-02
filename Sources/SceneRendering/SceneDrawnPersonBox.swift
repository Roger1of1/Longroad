import Foundation

/// Where somebody's picture and the pool of shadow under it lie in the one view that holds them both (`SceneDrawnPerson`), on level ground. The
/// widget's shutters are texts laid over that view, so it has room for all of the pool, which reaches over the picture's edges.
///
/// Foundation only, so it is checked off the Mac (`SceneDrawnPersonBoxTests`).
struct SceneDrawnPersonBox: Equatable {
    /// How many times smaller than it is seen the view is laid out.
    let growth: CGFloat
    /// The view's corner in the scene, and the point they stand on, from that corner: both as large as they are seen.
    let corner: CGPoint
    let foot: CGPoint
    /// The view, the picture in it and the pool, as they are laid out; nil: there is none.
    let size: CGSize
    let tile: CGRect?
    let pool: CGRect?

    /// `tile`, `pool` and `stand`: where the picture, the pool and the point they stand on are seen in the scene. nil: there is nothing to see.
    ///
    /// The picture's corner lies on a whole pixel of a screen of `displayScale` and stays there: the view begins an even number of its own pixels
    /// before it, which at once and a half is a whole number of the screen's too.
    init?(tile: CGRect?, pool: CGRect?, stand: CGPoint, growth: Double, displayScale: Double) {
        guard let drawn: CGRect = tile ?? pool else { return nil }
        let all: CGRect = pool.map(drawn.union) ?? drawn
        let scale: CGFloat = growth.isFinite && growth > 0 ? CGFloat(growth) : 1
        let step: CGFloat = displayScale.isFinite && displayScale > 0 ? 2 * scale / CGFloat(displayScale) : 2 * scale
        func before(_ need: CGFloat) -> CGFloat { (need / step).rounded(.up) * step }
        let corner = CGPoint(x: drawn.minX - before(drawn.minX - all.minX), y: drawn.minY - before(drawn.minY - all.minY))
        func laid(_ rect: CGRect) -> CGRect {
            CGRect(x: (rect.minX - corner.x) / scale, y: (rect.minY - corner.y) / scale, width: rect.width / scale, height: rect.height / scale)
        }
        self.growth = scale
        self.corner = corner
        self.foot = CGPoint(x: stand.x - corner.x, y: stand.y - corner.y)
        self.size = CGSize(width: (all.maxX - corner.x) / scale, height: (all.maxY - corner.y) / scale)
        self.tile = tile.map(laid)
        self.pool = pool.map(laid)
    }
}

extension FigureGroundShadow {
    /// Where a pool on a path (`onPath`) lies under somebody who stands at `stand` on level ground, at `scale` points a unit: on either side of the line
    /// they walk on, by half.
    func laid(under stand: CGPoint, scale: Double) -> CGRect {
        let middle: Double = Double(stand.x) + center * scale
        return CGRect(x: middle - length * scale / 2, y: Double(stand.y) - depth * scale / 2, width: length * scale, height: depth * scale)
    }
}
