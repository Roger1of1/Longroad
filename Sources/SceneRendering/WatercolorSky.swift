import Foundation
import SceneEngine

/// One painted piece of the sky and where it is drawn.
struct SkyPiece: Sendable, Equatable {

    /// The piece's art (`watercolor-<name>.png`, written by tools/watercolor-art/build_scene_art.py until the illustrator
    /// paints it).
    enum Art: String, Sendable, CaseIterable {
        case sun, moon, cloud, rain

        /// The art's sheet (px): only its proportions are used here, and `SceneRenderingTests` checks them against the files.
        var sheet: (width: CGFloat, height: CGFloat) {
            switch self {
            case .sun, .moon: (360, 360)
            case .cloud: (420, 260)
            case .rain: (360, 220)
            }
        }

        /// The part of the sheet that holds all of the art's paint, as shares of its width and height (x, y, width, height): the
        /// cloud and the rain leave a margin round theirs, on the left and the top a tenth of the sheet. The sun's and the moon's
        /// paint is a disc about the sheet's middle (`WatercolorSky.lightReach`), so theirs is the whole sheet.
        var paint: (x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) {
            switch self {
            case .sun, .moon: (0, 0, 1, 1)
            case .cloud: (0.10, 0.10, 0.83, 0.84)
            case .rain: (0.10, 0.10, 0.74, 0.63)
            }
        }
    }

    let art: Art
    /// Where the art's sheet is drawn (points).
    let rect: CGRect

    /// Where the art's paint lies (points): `Art.paint` of the sheet's rect.
    var paintRect: CGRect {
        let paint = art.paint
        return CGRect(
            x: rect.minX + paint.x * rect.width, y: rect.minY + paint.y * rect.height,
            width: paint.width * rect.width, height: paint.height * rect.height
        )
    }

    /// The art `width` points wide, its height by the sheet's proportions, centred at `center`.
    init(_ art: Art, width: CGFloat, center: CGPoint) {
        let height: CGFloat = width * art.sheet.height / max(art.sheet.width, 1)
        self.art = art
        rect = CGRect(x: center.x - width / 2, y: center.y - height / 2, width: width, height: height)
    }
}

/// The watercolor sky's pieces: which are painted for a weather and where (the sizes are multiples of the layout's weather
/// size, the places follow the layout's weather place for where the figure stands, `PlaceholderLayout.weatherPlace`). Pure, so
/// the same rects are drawn by `WatercolorBackdrop` and checked against the figure off the Mac
/// (`tools/figure-rig/app-probe/run.sh check`); `tools/watercolor-art/scene_picture.py` copies them.
enum WatercolorSky {
    static let sunWidth: CGFloat = 1.9
    /// The cloud of a cloudy sky comes in from the picture's edge and covers half the sun (spec 10.1): beside the weather place,
    /// on the edge's side.
    static let cloudyCloudWidth: CGFloat = 1.5
    static let cloudyCloudOffset: (dx: CGFloat, dy: CGFloat) = (0.42, 0.18)
    /// The rain falls from under its cloud; its strokes slant to the left as painted, on either side of the picture.
    static let rainCloudWidth: CGFloat = 1.8
    static let rainWidth: CGFloat = 1.3
    static let rainOffset: (dx: CGFloat, dy: CGFloat) = (-0.05, 0.62)
    /// How far the paint of the sun or the moon reaches from the middle of its sheet, as a share of the sheet's width: the
    /// longest ray ends at 0.46 (tools/watercolor-art/build_scene_art.py), the moon's stars lie inside that.
    static let lightReach: CGFloat = 0.47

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
        let light: [SkyPiece] = [
            SkyPiece(.sun, width: size * sunWidth, center: place.center),
            SkyPiece(.moon, width: size * sunWidth, center: place.center),
        ]
        switch weather {
        case .clear:
            return light
        case .cloudy:
            let beside = CGPoint(
                x: place.center.x + place.side * cloudyCloudOffset.dx * size, y: place.center.y + cloudyCloudOffset.dy * size
            )
            return light + [SkyPiece(.cloud, width: size * cloudyCloudWidth, center: beside)]
        case .rain:
            let under = CGPoint(x: place.center.x + rainOffset.dx * size, y: place.center.y + rainOffset.dy * size)
            return [
                SkyPiece(.rain, width: size * rainWidth, center: under),
                SkyPiece(.cloud, width: size * rainCloudWidth, center: place.center),
            ]
        }
    }
}
