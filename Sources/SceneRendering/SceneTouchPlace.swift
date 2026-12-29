import Foundation
import SceneEngine

/// Where a finger finds him on the Home Screen widget in which he lives, and the three short pencil strokes over his head that show at once
/// that it was felt (26 December 2026; docs/plans/2026-12-26-picture-alone-and-living-widget.md, 4.1 and 4.4).
///
/// Worked out from the layout the picture is drawn from and from the drawing he is shown in, so both follow him on every slope, at every
/// place on the road, on every size of widget, on his feet, in his seat and asleep.
///
/// Foundation only, so it is checked off the Mac (`SceneTouchPlaceTests`).
public struct SceneTouchPlace: Sendable, Equatable {

    /// How high one drawing of him reaches between `left` and `right` of the point he stands on, in the units of the drawn people
    /// (`childUnits`).
    public struct Column: Sendable, Equatable {
        public let left: Double
        public let right: Double
        public let top: Double

        public init(left: Double, right: Double, top: Double) {
            self.left = left
            self.right = right
            self.top = top
        }
    }

    /// The room his drawings take round the point he stands on, in the same units: to its left and right (`left` is below 0), over it and
    /// under it.
    public struct Room: Sendable, Equatable {
        public let left: Double
        public let right: Double
        public let over: Double
        public let under: Double

        public init(left: Double, right: Double, over: Double, under: Double) {
            self.left = left
            self.right = right
            self.over = over
            self.under = under
        }
    }

    public struct Stroke: Sendable, Equatable {
        public let start: CGPoint
        public let end: CGPoint
    }

    /// The column he stands in, from the picture's top to a little under his feet: a touch in it is meant for him, one beside it for the
    /// picture.
    public let column: CGRect
    /// From left to right, each from its end near his hair outward.
    public let strokes: [Stroke]
    /// How wide the pencil draws them (points).
    public let strokeWidth: CGFloat

    /// The child's height in the units of the drawn people (`FigurePartArt.figureHeight`, a file of the Mac's build;
    /// `SceneDrawnFigureTests` holds the two together).
    static let childUnits: Double = 1168

    /// On a picture 170 pt high, in points; in proportion on every other.
    private enum Measure {
        static let picture: CGFloat = 170
        /// The least width of the column, and how far it runs on under his feet.
        static let width: CGFloat = 64
        static let underFoot: CGFloat = 8
        /// The strokes run out from one point this far under the top of his hair, so that the middle one begins 5 pt over it.
        static let middle: CGFloat = 6
        static let from: CGFloat = 11
        static let to: CGFloat = 18.5
        static let angles: [Double] = [-28, 0, 28]
        static let pencil: CGFloat = 1.8
        /// What of him counts as his hair: all that comes this near to his highest point, a share of his height on the picture.
        static let hair: CGFloat = 0.08
    }

    /// `body`: the drawing he is shown in, column by column; nil for one without ink. `tall`: how high he stands, in the same units, as the
    /// picture is given it (`SceneDrawnFigure.Motion.tall`).
    public init?(parameters: SceneParameters, canvas: SceneCanvas, size: CGSize, body: [Column], tall: Double?) {
        let layout = PlaceholderLayout(size: size, canvas: canvas, slope: parameters.slopeTier, composition: .living)
        let foot: CGPoint = layout.groundPoint(at: parameters.position)
        let unit: CGFloat = layout.figureHeight / CGFloat(Self.childUnits)
        let scale: CGFloat = size.height / Measure.picture

        // His picture is bent to the slope about the point he stands on (`SceneFigureBend`), and his hair with it: on a hill its highest
        // point is not over its middle.
        let bend = SceneFigureBend(gradient: layout.figureShear, tall: tall.map { CGFloat($0) * unit })
        let tops: [CGPoint] = body.filter { $0.top > 0 }.map { column in
            let middle: CGFloat = CGFloat(column.left + column.right) / 2 * unit
            let top: CGPoint = bend.place(CGPoint(x: middle, y: -CGFloat(column.top) * unit))
            return CGPoint(x: foot.x + top.x, y: foot.y + top.y)
        }
        guard let highest = tops.map(\.y).min() else { return nil }
        let hair: [CGFloat] = tops.filter { $0.y <= highest + Measure.hair * (foot.y - highest) }.map(\.x)
        let across: CGFloat = ((hair.min() ?? foot.x) + (hair.max() ?? foot.x)) / 2

        let half: CGFloat = Measure.width * scale / 2
        let reach: (left: Double, right: Double) = (body.map(\.left).min() ?? 0, body.map(\.right).max() ?? 0)
        let back: CGFloat = bend.place(CGPoint(x: CGFloat(reach.left) * unit, y: 0)).x
        let ahead: CGFloat = bend.place(CGPoint(x: CGFloat(reach.right) * unit, y: 0)).x
        let left: CGFloat = max(foot.x + min(back, -half), 0)
        let right: CGFloat = min(foot.x + max(ahead, half), size.width)
        let bottom: CGFloat = min(foot.y + Measure.underFoot * scale, size.height)
        column = CGRect(x: left, y: 0, width: max(right - left, 0), height: max(bottom, 0))

        let middle = CGPoint(x: across, y: highest + Measure.middle * scale)
        strokes = Measure.angles.map { degrees in
            let angle: CGFloat = CGFloat(degrees * .pi / 180)
            let over = CGPoint(x: sin(angle) * scale, y: -cos(angle) * scale)
            return Stroke(
                start: CGPoint(x: middle.x + over.x * Measure.from, y: middle.y + over.y * Measure.from),
                end: CGPoint(x: middle.x + over.x * Measure.to, y: middle.y + over.y * Measure.to)
            )
        }
        strokeWidth = Measure.pencil * scale
    }

    /// The upright part of the picture that holds `room` where he stands, bent to the slope as his drawings are (`tall`: how high he stands, in
    /// the same units): what a piece of the backdrop has to cover so that nothing of him is seen beside it. Its edges are whole pixels of a
    /// screen of `displayScale`, so that the piece's pixels fall on the picture's, and it is a pixel larger on every side than it has to be:
    /// his drawings begin on a whole pixel too (`SceneDrawnLightView.box`), up to half a one from here, and the bend makes that three quarters
    /// of one at the most. Never wider than high, because the square of the piece's shutters is not: it reaches higher up where it would be.
    public static func frame(
        of room: Room, tall: Double?, parameters: SceneParameters, canvas: SceneCanvas, size: CGSize, displayScale: Double
    ) -> CGRect {
        let layout = PlaceholderLayout(size: size, canvas: canvas, slope: parameters.slopeTier, composition: .living)
        let foot: CGPoint = layout.groundPoint(at: parameters.position)
        let unit: CGFloat = layout.figureHeight / CGFloat(childUnits)
        let scale: CGFloat = displayScale.isFinite && displayScale > 0 ? CGFloat(displayScale) : 1
        let bend = SceneFigureBend(gradient: layout.figureShear, tall: tall.map { CGFloat($0) * unit })
        let drawn = CGRect(
            x: CGFloat(room.left) * unit, y: -CGFloat(room.over) * unit, width: CGFloat(room.right - room.left) * unit,
            height: CGFloat(room.over + room.under) * unit
        )
        let him: CGRect = bend.bounds(of: drawn).offsetBy(dx: foot.x, dy: foot.y)
        func before(_ value: CGFloat) -> CGFloat { ((value * scale).rounded(.down) - 1) / scale }
        func after(_ value: CGFloat) -> CGFloat { ((value * scale).rounded(.up) + 1) / scale }
        let start: CGFloat = before(him.minX)
        let width: CGFloat = after(him.maxX) - start
        let end: CGFloat = after(him.maxY)
        let height: CGFloat = max(end - before(him.minY), width)
        return CGRect(x: start, y: end - height, width: width, height: height)
    }
}
