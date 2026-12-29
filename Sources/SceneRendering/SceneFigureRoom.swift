import Foundation
import SceneEngine

/// The room he takes on a widget's picture, whoever is drawn: his outline, bent to the slope as the widgets bend him (`SceneFigureBend`).
struct SceneFigureRoom: Sendable, Equatable {
    /// Each column of the outline, from its top down to the ground under it, once for the smallest and once for the tallest of the three.
    private let columns: [CGRect]

    /// How high the child and the grown-up stand, in the outline's shares (`SceneFigureBendTests` holds them to the widget's table).
    static let smallest: CGFloat = 1.07
    static let tallest: CGFloat = 1.25

    /// How high his ink comes over the ground at its highest while he walks, stands or sits, and in a run: in columns across him from
    /// `start` on, his foot at 0, as shares of his height on the picture (`PlaceholderLayout.figureHeight`), rounded up. Measured from the
    /// drawn frames of 25 December 2026. What he does now and then (a stretch, sitting down) reaches further for a few seconds: he may
    /// pass before the lighthouse then, never before the sky's piece (`SceneLivingLayoutTests` holds every clip off that).
    struct Outline {
        let start: CGFloat
        let tops: [CGFloat]

        static let column: CGFloat = 0.04
        /// The three ages walking, standing and seated.
        static let walker = Outline(start: -0.52, tops: [
            0.38, 0.42, 0.42, 0.42, 0.41, 0.64, 0.75, 0.99, 1.05, 1.07, 1.16, 1.23, 1.25, 1.26, 1.26, 1.26, 1.23, 1.04, 1.02, 0.8, 0.71, 0.58, 0.06,
        ])
        /// The child and the grown-up in a run, in the air between two steps, the scarf and the hair flying.
        static let runner = Outline(start: -0.4, tops: [
            0.37, 0.81, 0.82, 1.14, 1.17, 1.18, 1.18, 1.13, 1.13, 1.31, 1.35, 1.36, 1.36, 1.36, 1.35, 1.31, 0.97, 1.01, 1.01, 1.0,
        ])
    }

    /// What the lighthouse keeps from him (pt).
    private static let air: CGFloat = 2
    /// How far ahead of his foot his widest clip reaches where it is nearest to the sky's piece, a share of his height: the child's stretch
    /// at the end of the steepest road.
    static let widestReach: CGFloat = 0.407

    init(in layout: PlaceholderLayout, at position: Double, isRunning: Bool) {
        let foot: CGPoint = layout.groundPoint(at: position)
        let height: CGFloat = layout.figureHeight
        let outline: Outline = isRunning ? .runner : .walker
        let width: CGFloat = Outline.column * height
        let bends: [SceneFigureBend] = [Self.smallest, Self.tallest].map { SceneFigureBend(gradient: layout.figureShear, tall: $0 * height) }
        columns = outline.tops.enumerated().flatMap { index, top -> [CGRect] in
            let left: CGFloat = (outline.start + CGFloat(index) * Outline.column) * height
            let drawn = CGRect(x: left, y: -top * height, width: width, height: top * height)
            return bends.map { $0.bounds(of: drawn).offsetBy(dx: foot.x, dy: foot.y) }
        }
    }

    /// Whether something in `room` would touch him.
    func meets(_ room: CGRect) -> Bool {
        let near: CGRect = room.insetBy(dx: -Self.air, dy: -Self.air)
        return columns.contains { $0.intersects(near) }
    }
}

extension PlaceholderLayout {
    /// The least sky between the grass along the path and the sky's piece (pt).
    private static let gapOverGrass: CGFloat = 3
    /// How high that grass stands over the line he walks on, a share of his height: nine tenths of it ends lower (12.9 pt on a widget
    /// 170 pt high).
    private static let grassHeight: CGFloat = 0.21

    /// Where the sky's piece stands on the light picture: at `weatherPlace(figureAt:)`, but on a hill so much nearer to the middle that the
    /// sun's light keeps `gapOverGrass` from the grass along the path (`grassHeight`), which the painted scene's hill does not have.
    /// The steepest hill has no such place: there it goes as near as it keeps the same gap from him at the road's end, and a tenth of a
    /// point higher, which leaves as much over the grass where it is painted.
    /// The living widget's own place is over the grass already (`weatherPlace(side:)`).
    func weatherPlaceOverGrass(figureAt u: Double) -> WeatherPlace {
        let place: WeatherPlace = weatherPlace(figureAt: u)
        guard composition != .living else { return place }
        let room: CGFloat = sunReach + Self.gapOverGrass
        let under: CGFloat = room / CGFloat(cos(slopeRadians)) + Self.grassHeight * figureHeight
        let byGrass: CGFloat = groundStaysUnder(place.center.y + under)
        let byHim: CGFloat = groundPoint(at: 1).x + SceneFigureRoom.widestReach * figureHeight + room
        let x: CGFloat = max(byGrass, byHim)
        guard x < place.center.x else { return place }
        let lift: CGFloat = 0.1
        return WeatherPlace(center: CGPoint(x: x, y: place.center.y - lift), side: place.side)
    }

    /// How far the sun's light is seen from its middle (points): of all a sky's paint, the furthest toward the ground.
    var sunReach: CGFloat { WatercolorSky.sunWidth * WatercolorSky.lightReach * weatherSize }

    /// How far to the right the ground line stays at the height `y` or lower; without end on a road that does not climb.
    func groundStaysUnder(_ y: CGFloat) -> CGFloat {
        figureShear < 0 ? groundStart.x + (y - groundStart.y) / figureShear : .infinity
    }
}

extension SkyPiece {
    /// The box of the piece's paint (points): the sun's and the moon's disc with its light (`WatercolorSky.lightReach`), and the clouds'
    /// and the rain's own (`paintRect`).
    var paint: CGRect {
        guard art == .sun || art == .moon else { return paintRect }
        let reach: CGFloat = paintRect.width * WatercolorSky.lightReach
        return CGRect(x: rect.midX - reach, y: rect.midY - reach, width: 2 * reach, height: 2 * reach)
    }

    /// How round the corners of that box are (a radius in points): the light is a disc, the fair cloud a low bank with round ends; the
    /// rain and its cloud may fill theirs. `check_scene_picture.py` holds it against the files.
    var paintCorner: CGFloat {
        switch art {
        case .sun, .moon: paint.height / 2
        case .cloud: paint.height * 0.35
        case .rainCloud, .rain: 0
        }
    }
}
