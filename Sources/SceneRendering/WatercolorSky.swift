import Foundation
import SceneEngine

/// One painted piece of the sky and where it is drawn.
struct SkyPiece: Sendable, Equatable {

    /// The piece's art (`watercolor-<name>.png`, painted by tools/watercolor-art/build_sky_pieces.py, D-UI-32). The rain has a cloud of
    /// its own: a step darker than its sky, where the fair one is white over the sun.
    enum Art: String, Sendable, CaseIterable {
        case sun, moon, cloud
        case rainCloud = "raincloud"
        case rain

        /// The art's sheet (px): only its proportions are used here, and `SceneRenderingTests` checks them against the files.
        var sheet: (width: CGFloat, height: CGFloat) {
            switch self {
            case .sun, .moon: (404, 404)
            case .cloud: (383, 181)
            case .rainCloud: (397, 196)
            case .rain: (302, 147)
            }
        }

        /// The part of the sheet that holds the paint one sees, as shares of its width and height (x, y, width, height), as the file is
        /// painted: every wash runs out into the sky, and what is thinner than a sixth is not counted. The sun's and the moon's is
        /// `WatercolorSky.sunWidth` of their sheet about its middle. `check_scene_picture.py` holds it against the files.
        var paint: (x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) {
            switch self {
            case .sun, .moon:
                let share: CGFloat = WatercolorSky.sunWidth / WatercolorSky.lightSheet
                return ((1 - share) / 2, (1 - share) / 2, share, share)
            case .cloud: return (0.10, 0.16, 0.80, 0.745)
            case .rainCloud: return (0.118, 0.105, 0.802, 0.785)
            case .rain: return (0.17, 0.10, 0.695, 0.64)
            }
        }
    }

    let art: Art
    /// Where the art's sheet is drawn (points).
    let rect: CGRect
    /// The sheet is drawn turned over, left for right.
    let isMirrored: Bool

    /// Where the paint one sees lies (points): `Art.paint` of the sheet's rect.
    var paintRect: CGRect {
        let paint = art.paint
        let left: CGFloat = isMirrored ? 1 - paint.x - paint.width : paint.x
        return CGRect(
            x: rect.minX + left * rect.width, y: rect.minY + paint.y * rect.height,
            width: paint.width * rect.width, height: paint.height * rect.height
        )
    }

    /// The art `width` points wide, its height by the sheet's proportions, centred at `center`.
    init(_ art: Art, width: CGFloat, center: CGPoint, isMirrored: Bool = false) {
        let height: CGFloat = width * art.sheet.height / max(art.sheet.width, 1)
        self.art = art
        self.isMirrored = isMirrored
        rect = CGRect(x: center.x - width / 2, y: center.y - height / 2, width: width, height: height)
    }
}

/// The watercolor sky's pieces: which are painted for a weather and where (the sizes are multiples of the layout's weather
/// size, the places follow the layout's weather place for where the figure stands, `PlaceholderLayout.weatherPlace`). Pure, so
/// the same rects are drawn by `WatercolorBackdrop` and checked against the figure off the Mac
/// (`tools/figure-rig/app-probe/run.sh check`); `tools/watercolor-art/scene_picture.py` copies them.
enum WatercolorSky {
    /// The sun as the picture counts it: its disc and the light one sees round it.
    static let sunWidth: CGFloat = 1.9
    /// How far that light reaches from the sun's or the moon's middle, as a share of `sunWidth`; the moon's stars lie inside it.
    static let lightReach: CGFloat = 0.47
    /// The sheet the sun and the moon are painted on: past `sunWidth` their light runs out into the sky, thinner than a tenth, behind
    /// whatever stands there.
    static let lightSheet: CGFloat = 2.8
    /// The cloud of a cloudy sky stands before the sun's lower third, never less than a quarter of the disc and never more than half, also
    /// while it sways (`tools/watercolor-art/tests/test_sky_pieces.py` measures it on the paint). It stands out toward the picture's edge
    /// (`dx` is on the place's own side): the figure is on the other side, and toward him no piece reaches further than the sun's light.
    static let cloudyCloudWidth: CGFloat = 2.66
    static let cloudyCloudOffset: (dx: CGFloat, dy: CGFloat) = (0.21, 0.22)
    /// The rain falls from under its cloud, slanting a little toward the figure on its way down. The cloud's foot keeps the room the living
    /// widget gives it over the grass (`SceneLayoutMetrics.LivingSky.rainCloud`).
    static let rainCloudWidth: CGFloat = 2.76
    static let rainCloudOffset: (dx: CGFloat, dy: CGFloat) = (0.162, -0.202)
    static let rainWidth: CGFloat = 2.1
    static let rainOffset: (dx: CGFloat, dy: CGFloat) = (0, 0.57)

    /// The pieces of `weather`'s sky while the figure stands at u, back to front. A clear or cloudy sky lists the sun and the
    /// moon at the same place: the renderer shows each by the time of day's share (`SceneDaylight`), never both.
    static func pieces(_ weather: Weather, in layout: PlaceholderLayout, figureAt u: Double) -> [SkyPiece] {
        pieces(weather, in: layout, at: layout.weatherPlace(figureAt: u))
    }

    /// The pieces of `weather`'s sky at `place`: the weather place or its mirror image (`PlaceholderLayout.weatherPlace(side:)`),
    /// which is all the dissolve between the two (`WeatherPlaceDissolve`) draws.
    static func pieces(_ weather: Weather, in layout: PlaceholderLayout, at place: WeatherPlace) -> [SkyPiece] {
        pieces(weather, size: layout.weatherSize, at: place)
    }

    /// `weather`'s sky fitted into `size` and centred, for a small still of its own (`SceneSkyStill`): the light is the sun, by night the
    /// moon. The pieces keep the picture's proportions, and none is drawn larger than beside a sun that fills the still.
    static func still(_ weather: Weather, isNight: Bool, in size: CGSize) -> [SkyPiece] {
        let hidden: SkyPiece.Art = isNight ? .sun : .moon
        let shown: [SkyPiece] = pieces(weather, size: 1, at: WeatherPlace(center: .zero, side: 1)).filter { piece in piece.art != hidden }
        let paint: CGRect = shown.reduce(CGRect.null) { whole, piece in whole.union(piece.paintRect) }
        let scale: CGFloat = min(size.width / max(paint.width, sunWidth), size.height / max(paint.height, sunWidth))
        return shown.map { piece in
            let center = CGPoint(
                x: size.width / 2 + (piece.rect.midX - paint.midX) * scale, y: size.height / 2 + (piece.rect.midY - paint.midY) * scale
            )
            return SkyPiece(piece.art, width: piece.rect.width * scale, center: center)
        }
    }

    private static func pieces(_ weather: Weather, size: CGFloat, at place: WeatherPlace) -> [SkyPiece] {
        // The clouds and the rain are painted for the right half of the sky and turned over in the left one; the light never is.
        func piece(_ art: SkyPiece.Art, width: CGFloat, by offset: (dx: CGFloat, dy: CGFloat)) -> SkyPiece {
            let center = CGPoint(x: place.center.x + place.side * offset.dx * size, y: place.center.y + offset.dy * size)
            return SkyPiece(art, width: size * width, center: center, isMirrored: place.side < 0)
        }
        let light: [SkyPiece] = [SkyPiece.Art.sun, .moon].map { SkyPiece($0, width: size * lightSheet, center: place.center) }
        switch weather {
        case .clear:
            return light
        case .cloudy:
            return light + [piece(.cloud, width: cloudyCloudWidth, by: cloudyCloudOffset)]
        case .rain:
            return [
                piece(.rain, width: rainWidth, by: rainOffset),
                piece(.rainCloud, width: rainCloudWidth, by: rainCloudOffset),
            ]
        }
    }
}
