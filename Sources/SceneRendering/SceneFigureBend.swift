import Foundation

/// How a drawing of him made on level ground stands on a hill in the widget in which he lives (28 December 2026, D-UI-33; Roger, on the
/// person who waves uphill and downhill: "他脸是扁的 … 整个脸是歪着的"): **the whole slope at his soles, less and less of it the higher up,
/// and none at `upright` over the ground**, so that his soles lie on the road and his face keeps its shape.
///
/// Until then the whole drawing was sheared: on the steepest road what is level in a face stood 18 degrees askew, and a round head was
/// pressed into an egg. A picture cannot be bent by parts there (its pictures are timers in fonts, and one transform holds for all of
/// them), so the bend is the one transform that lays the ground on the road and leaves a line higher up level: that of a picture seen in
/// perspective. What is upright stays upright, what is straight stays straight. He grows a little narrower up the road and wider down
/// it: on the steepest by less than a twentieth across his head, by a tenth or so at the ends of his longest stride and by a quarter at the
/// one thing that reaches further, the seated child's hand behind him.
///
/// Foundation only, so it is checked off the Mac (`SceneFigureBendTests`).
struct SceneFigureBend: Sendable, Equatable {
    /// How far up the slope has gone out of him, a share of his height from the ground to his hair: under his eyes where he stands (0.86 to
    /// 0.94 of it) and over them where he sits (0.53 to 0.61), one transform for both. On the steepest road a standing face leans one to
    /// three and a half degrees into the hill and a seated one stands at most six and a half askew, 18 before.
    static let share: Double = 0.8

    /// The road's gradient under him (`PlaceholderLayout.figureShear`: y down, below 0 where it climbs to the right).
    let gradient: CGFloat
    /// How far over the point he stands on the slope has gone out of him (points); nil: nowhere, the plain shear.
    let upright: CGFloat?

    /// `tall`: how high he stands, in points; nil or not a positive number: the plain shear.
    init(gradient: CGFloat, tall: CGFloat?) {
        self.gradient = gradient
        self.upright = tall.flatMap { $0.isFinite && $0 > 0 ? $0 * CGFloat(Self.share) : nil }
    }

    /// Level ground: his drawing as it is.
    var isLevel: Bool { gradient == 0 }

    /// What the bend takes from the scale for every point to the right.
    private var narrowing: CGFloat { upright.map { gradient / $0 } ?? 0 }

    /// Where a point of the level drawing comes to lie, both measured from the point he stands on, y down.
    func place(_ point: CGPoint) -> CGPoint {
        let depth: CGFloat = 1 - narrowing * point.x
        return CGPoint(x: point.x / depth, y: (point.y + gradient * point.x) / depth)
    }

    /// The bounds of a rectangle of the level drawing on the hill: a rectangle's corners stay the corners of its picture.
    func bounds(of rect: CGRect) -> CGRect {
        let corners: [CGPoint] = [
            CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
            CGPoint(x: rect.minX, y: rect.maxY), CGPoint(x: rect.maxX, y: rect.maxY),
        ].map(place)
        let left: CGFloat = corners.map(\.x).min() ?? rect.minX
        let right: CGFloat = corners.map(\.x).max() ?? rect.maxX
        let top: CGFloat = corners.map(\.y).min() ?? rect.minY
        let bottom: CGFloat = corners.map(\.y).max() ?? rect.maxY
        return CGRect(x: left, y: top, width: right - left, height: bottom - top)
    }

    /// The bend as the nine numbers of a projection, for a view in which he stands on `foot`: a point's row (x, y, 1) times the three rows,
    /// its x and y then divided by its third number (SwiftUI's `ProjectionTransform`).
    func rows(about foot: CGPoint) -> [[CGFloat]] {
        let k: CGFloat = narrowing
        let fall: CGFloat = gradient - k * foot.y
        return [
            [1 - k * foot.x, fall, -k],
            [0, 1, 0],
            [k * foot.x * foot.x, -fall * foot.x, 1 + k * foot.x],
        ]
    }
}
