import Foundation
import SceneEngine

/// The ground he walks on as one long strip that goes back under his steps on the Home Screen widget (1 January 2027, D-UI-35;
/// docs/plans/2027-01-01-widget-film.md, 3.4): the path and the grass along it, baked to the scale he is drawn at
/// (tools/widget-film/strip.py), and the colours that run on under them to the picture's foot.
///
/// Foundation only, so it is checked off the Mac (`SceneGroundStripTests`); the light picture draws it (`SceneDrawnGround`).
public struct SceneGroundStrip: Sendable, Equatable {
    /// The colour the ground has at one row of the strip and, after the last one, from there on.
    public struct Below: Sendable, Equatable {
        public let row: Double
        public let colour: UInt32

        public init(row: Double, colour: UInt32) {
            self.row = row
            self.colour = colour
        }
    }

    /// The strip's picture, and how many of its pixels go to a figure unit: as many as his own pictures have, so that a shoe stays where it is
    /// put down.
    let pixelSize: CGSize
    let pixelsPerUnit: Double
    /// The picture's left edge, and the line he walks on.
    let originPixel: CGPoint
    /// From the highest row down; empty: nothing lies under the strip.
    let below: [Below]

    /// nil for a picture without a size, or a scale or an origin that is not a finite number (a scale must be positive).
    public init?(pixelSize: CGSize, pixelsPerUnit: Double, originPixel: CGPoint, below: [Below]) {
        let numbers: [Double] = [
            Double(pixelSize.width), Double(pixelSize.height), pixelsPerUnit, Double(originPixel.x), Double(originPixel.y),
        ]
        guard numbers.allSatisfy(\.isFinite), pixelSize.width > 0, pixelSize.height > 0, pixelsPerUnit > 0 else { return nil }
        self.pixelSize = pixelSize
        self.pixelsPerUnit = pixelsPerUnit
        self.originPixel = originPixel
        self.below = below.sorted { $0.row < $1.row }
    }

    /// The name of the strip that goes with the coast behind him in the picture of `parameters` (`SceneCoastLight.strips`): the weather's by
    /// day, the night's, and the pale ones of a road not known.
    public static func light(of parameters: SceneParameters, daylight: SceneDaylight) -> String {
        let strips: SceneCoastLight.Names = SceneCoastLight(atRest: parameters, daylight: daylight).strips
        return daylight.paintsNight ? strips.night : strips.day
    }
}

extension SceneCoastLight {
    /// The one light a picture at rest stands in: the day's until the middle of dusk, then the night's (`SceneDaylight.paintsNight`).
    init(atRest parameters: SceneParameters, daylight: SceneDaylight) {
        self.init(
            weather: parameters.sketch.contains(.emptySky) ? nil : parameters.weather,
            knowsRoad: !parameters.sketch.contains(.dashedGround), night: daylight.paintsNight ? 1 : 0
        )
    }
}

/// Where a strip of the ground lies on one picture: leaning with the road, the line he walks on under his soles wherever he is.
struct SceneGroundPlace: Sendable, Equatable {
    /// How large a pixel of the strip is on the picture (points).
    let pixel: CGFloat
    /// Where the strip begins on the left, and how high its upper edge lies there.
    let left: CGFloat
    let top: CGFloat
    /// How far it falls for every point to the right: the road's gradient (`PlaceholderLayout.figureShear`).
    let fall: CGFloat
    /// The picture's size, and the strip.
    private let size: CGSize
    private let strip: SceneGroundStrip

    /// The strip in `layout`, where he stands at `position` on the road. Its line lies on a whole pixel of a screen of `displayScale` under him, so
    /// that on level ground the strip is as sharp as it was baked (as his own pictures are, `SceneDrawnLightView.box`).
    init(_ strip: SceneGroundStrip, in layout: PlaceholderLayout, at position: Double, displayScale: Double) {
        let pixel: CGFloat = layout.figureHeight / CGFloat(SceneTouchPlace.childUnits) / CGFloat(strip.pixelsPerUnit)
        let foot: CGPoint = layout.groundPoint(at: position)
        let left: CGFloat = -strip.originPixel.x * pixel
        var over: CGFloat = foot.y - strip.originPixel.y * pixel
        if displayScale.isFinite, displayScale > 0 { over = (over * CGFloat(displayScale)).rounded() / CGFloat(displayScale) }
        self.pixel = pixel
        self.left = left
        self.fall = layout.figureShear
        self.top = over + layout.figureShear * (left - foot.x)
        self.size = layout.size
        self.strip = strip
    }

    /// The strip's picture laid out `growth` times smaller than it is seen (points), and how much of its width the picture shows.
    struct Laid: Sendable, Equatable {
        let tile: CGSize
        let seen: CGFloat
    }

    func laid(growth: CGFloat) -> Laid {
        let drawn: CGFloat = pixel / growth
        let tile = CGSize(width: strip.pixelSize.width * drawn, height: strip.pixelSize.height * drawn)
        return Laid(tile: tile, seen: min(max((size.width - left) / growth, 0), tile.width))
    }

    /// Where a point of the strip laid out `growth` times smaller comes to lie on the picture: what the picture's transform does.
    func place(_ point: CGPoint, growth: CGFloat) -> CGPoint {
        CGPoint(x: left + growth * point.x, y: top + growth * point.y + growth * fall * point.x)
    }

    /// What runs on under the strip: from the line he walks on down to the picture's foot, leaning with it. `top`: how high it begins at the picture's
    /// left edge; `colours`: from its upper edge (0) to its lower one (1).
    struct Under: Sendable, Equatable {
        struct Stop: Sendable, Equatable {
            let at: Double
            let colour: UInt32
        }
        let top: CGFloat
        let height: CGFloat
        let colours: [Stop]
    }

    /// nil where the strip has no colours for it.
    var under: Under? {
        guard let last = strip.below.last else { return nil }
        let line: CGFloat = strip.originPixel.y
        let start: CGFloat = top + line * pixel - fall * left
        // Deep enough at the end where the road is highest, and for the last colour to be reached.
        let highest: CGFloat = min(start, start + fall * size.width)
        let height: CGFloat = max(size.height - highest, (CGFloat(last.row) - line) * pixel, pixel)
        let colours: [Under.Stop] = strip.below.map { below in
            let down: CGFloat = (CGFloat(below.row) - line) * pixel
            return Under.Stop(at: Double(min(max(down / height, 0), 1)), colour: below.colour)
        }
        return Under(top: start, height: height, colours: colours)
    }
}
