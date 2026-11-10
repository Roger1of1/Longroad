import FigureRig
import Foundation

/// Figure space to a drawing's points (D-UI-13, the parts lab): scaled by `pointsPerUnit` and moved so that the figure's origin,
/// the ground point under it, lands on `origin`.
///
/// Figure space keeps the screen's axes on a slope: the pose source is told the slope and stands the figure upright on the tilted
/// ground through the origin (`FigurePose`). So placing a pose is a uniform scale and a move, never a turn: on a 20° hill the
/// head is still straight above the ground point.
///
/// Pure arithmetic on Foundation and FigureRig, without SwiftUI or CoreGraphics, so it can be checked by reading (and compiled
/// off the Mac); the views turn the maps into `CGAffineTransform`s.
struct FigurePlacement: Sendable, Equatable {
    /// Where the figure's origin lands (points).
    var origin: CGPoint
    /// Points per art unit (PSD pixel).
    var pointsPerUnit: Double

    init(origin: CGPoint, pointsPerUnit: Double) {
        self.origin = origin
        self.pointsPerUnit = pointsPerUnit.isFinite ? max(pointsPerUnit, 0) : 0
    }

    /// A figure drawn `heightPoints` tall, its drawn height in the PSD being `heightUnits`, with its ground point at `ground`.
    init(ground: CGPoint, heightPoints: Double, heightUnits: Double) {
        self.init(origin: ground, pointsPerUnit: heightUnits > 0 ? heightPoints / heightUnits : 0)
    }

    /// Figure space to points as an affine map: x′ = k·x + origin.x, y′ = k·y + origin.y.
    var map: RigAffine {
        RigAffine(a: pointsPerUnit, b: 0, c: 0, d: pointsPerUnit, tx: Double(origin.x), ty: Double(origin.y))
    }

    /// A point of figure space, in points.
    func point(x: Double, y: Double) -> CGPoint {
        CGPoint(x: Double(origin.x) + pointsPerUnit * x, y: Double(origin.y) + pointsPerUnit * y)
    }

    /// A rectangle of figure space, in points (the map has no turn, so it stays a rectangle).
    func rect(_ rect: RigRect) -> CGRect {
        let corner: CGPoint = point(x: rect.x, y: rect.y)
        return CGRect(x: corner.x, y: corner.y, width: rect.width * pointsPerUnit, height: rect.height * pointsPerUnit)
    }

    /// The same placement in a drawing whose top-left corner is at `corner` of this one's coordinates.
    func relative(to corner: CGPoint) -> FigurePlacement {
        FigurePlacement(origin: CGPoint(x: origin.x - corner.x, y: origin.y - corner.y), pointsPerUnit: pointsPerUnit)
    }

    /// A strip's part space to points: the strip's own map into figure space, then this placement.
    func map(_ strip: StripPose) -> RigAffine {
        strip.transform.followed(by: map)
    }

    /// How far (part units) a strip's slice reaches past each of its edges so that it overlaps its neighbours by `points` on
    /// screen under `map` (part space to points): `points` over the map's scale. Zero for a degenerate map.
    static func reach(points: Double, under map: RigAffine) -> Double {
        let scale: Double = map.linearScale
        guard scale > 1e-9, scale.isFinite, points.isFinite else { return 0 }
        return max(points, 0) / scale
    }

    /// The rectangle (points) that holds every drawable strip's slice, grown by `reachPoints`, as `placement` puts it: the
    /// bounds of a part's layer. Nil when no strip can be drawn.
    static func bounds(of strips: [StripPose], under placement: FigurePlacement, reachPoints: Double) -> CGRect? {
        var minX = Double.infinity, minY = Double.infinity, maxX = -Double.infinity, maxY = -Double.infinity
        for strip in strips {
            let map: RigAffine = placement.map(strip)
            guard map.isDrawable else { continue }
            let slice: RigRect = strip.source.expanded(by: reach(points: reachPoints, under: map))
            for (x, y) in [(slice.x, slice.y), (slice.x + slice.width, slice.y), (slice.x, slice.y + slice.height),
                           (slice.x + slice.width, slice.y + slice.height)] {
                let corner = map.apply(x: x, y: y)
                minX = min(minX, corner.x)
                minY = min(minY, corner.y)
                maxX = max(maxX, corner.x)
                maxY = max(maxY, corner.y)
            }
        }
        guard minX <= maxX, minY <= maxY else { return nil }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }
}

extension RigAffine {

    /// This map, then `next`: x ↦ next(self(x)). The `CGAffineTransform` convention's `self.concatenating(next)`.
    func followed(by next: RigAffine) -> RigAffine {
        RigAffine(
            a: next.a * a + next.c * b,
            b: next.b * a + next.d * b,
            c: next.a * c + next.c * d,
            d: next.b * c + next.d * d,
            tx: next.a * tx + next.c * ty + next.tx,
            ty: next.b * tx + next.d * ty + next.ty
        )
    }

    /// The map's linear scale: the square root of the size of its determinant (1 for a turn, k for a uniform scale by k).
    var linearScale: Double {
        (abs(a * d - b * c)).squareRoot()
    }

    /// Whether every coefficient is finite and the map does not collapse the plane: what can be drawn.
    var isDrawable: Bool {
        [a, b, c, d, tx, ty].allSatisfy(\.isFinite) && abs(a * d - b * c) > 1e-12
    }
}

extension RigRect {

    /// The rectangle grown by `distance` on every side.
    func expanded(by distance: Double) -> RigRect {
        RigRect(x: x - distance, y: y - distance, width: width + 2 * distance, height: height + 2 * distance)
    }

    /// Whether the point lies inside or on the edge.
    func contains(x px: Double, y py: Double) -> Bool {
        px >= x && px <= x + width && py >= y && py <= y + height
    }
}

extension FigurePartArt {

    /// Another body's image of `box` (PSD px): its pixels on the canvas's grid scaled by `imageScale`, covering the box with a
    /// transparent pixel all round, as tools/watercolor-art/build_figure_parts.py cuts it (`scaled_grid`): the image file's size.
    static func bodyImagePixels(box: RigRect) -> PixelRect {
        let x0: Int = Int((box.x * imageScale).rounded(.down)) - 1, y0: Int = Int((box.y * imageScale).rounded(.down)) - 1
        let x1: Int = Int(((box.x + box.width) * imageScale).rounded(.up)) + 1
        let y1: Int = Int(((box.y + box.height) * imageScale).rounded(.up)) + 1
        return PixelRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
    }

    /// Where another body's image of `box` lies in its own space (the image's box, which its strips' source rects are in), as
    /// `imageRect(_:)` is for a part.
    static func bodyImageRect(box: RigRect) -> RigRect {
        let pixels: PixelRect = bodyImagePixels(box: box)
        return RigRect(
            x: Double(pixels.x) / imageScale - box.x, y: Double(pixels.y) / imageScale - box.y,
            width: Double(pixels.width) / imageScale, height: Double(pixels.height) / imageScale
        )
    }

    /// Where a part's bundled image lies in its part space (PSD pixels): its cells of the scaled grid, brought back to the
    /// PSD's scale and measured from the part's box. A little larger than the box (the grid's rounding and a transparent
    /// pixel all round), so drawing it in this rect puts every pixel of the art where the PSD has it.
    static func imageRect(_ part: FigurePart) -> RigRect {
        let entry: Entry = entry(part)
        return RigRect(
            x: Double(entry.image.x) / imageScale - entry.box.x,
            y: Double(entry.image.y) / imageScale - entry.box.y,
            width: Double(entry.image.width) / imageScale,
            height: Double(entry.image.height) / imageScale
        )
    }

    /// The attachment a part draws this frame (31 October 2026, the action player's part swaps and blinks): its key
    /// (`PartPose.attachmentKey`) when the table has it and its image is `available`, or nil for the part's own image (also
    /// for a hidden part, which the renderer skips).
    static func drawnAttachment(_ part: PartPose, available: Set<String>) -> String? {
        guard let key = part.attachmentKey, available.contains(key), let attachment = attachment(key), attachment.part == part.part else {
            return nil
        }
        return key
    }

    /// Where the image a part draws lies in the part's space (PSD pixels): its own (`imageRect(_:)`), or an attachment's, whose
    /// box may differ from the part's: its cells of the scaled grid measured from the part's box, so the part's strips carry it.
    static func imageRect(_ part: FigurePart, attachment key: String?) -> RigRect {
        guard let key, let attachment = attachment(key), attachment.part == part else { return imageRect(part) }
        let box: RigRect = entry(part).box
        let image: PixelRect = attachment.entry.image
        return RigRect(
            x: Double(image.x) / imageScale - box.x,
            y: Double(image.y) / imageScale - box.y,
            width: Double(image.width) / imageScale,
            height: Double(image.height) / imageScale
        )
    }

    /// The smallest rectangle holding both.
    static func union(_ a: RigRect, _ b: RigRect) -> RigRect {
        let x0: Double = min(a.x, b.x), y0: Double = min(a.y, b.y)
        let x1: Double = max(a.x + a.width, b.x + b.width), y1: Double = max(a.y + a.height, b.y + b.height)
        return RigRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
    }

    /// The drawn figure's bounds in figure space, as it stands on level ground (`RestPoseProvider`, the origin under its hip):
    /// the union of the parts' boxes.
    static let restBounds: RigRect = {
        let boxes: [RigRect] = layerOrder.map { entry($0).box }
        let minX: Double = boxes.map(\.x).min() ?? 0
        let minY: Double = boxes.map(\.y).min() ?? 0
        let maxX: Double = boxes.map { $0.x + $0.width }.max() ?? 0
        let maxY: Double = boxes.map { $0.y + $0.height }.max() ?? 0
        let map: RigAffine = RestPoseProvider.map(slopeDegrees: 0)
        return RigRect(x: minX + map.tx, y: minY + map.ty, width: maxX - minX, height: maxY - minY)
    }()
}
