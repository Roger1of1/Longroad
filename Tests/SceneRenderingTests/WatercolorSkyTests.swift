import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The watercolor sky's pieces and where they are painted (picture 2, 10 November 2026; repainted for the coast on 26 December 2026,
/// D-UI-32: a sun that is its light first, a wide cloud before its lower third on either side, and a cloud of its own for the rain).
/// Foundation only: this file also runs on Linux (`tools/linux-check/Package.swift.linux`).
@Suite("The sky's pieces")
struct WatercolorSkyTests {

    private static let homeSize = CGSize(width: 386, height: 428)
    private static let homeInsets = SceneLayoutInsets(top: 22.0 / 428, leading: 16.0 / 386, bottom: 16.0 / 428, trailing: 16.0 / 386)

    private static func home(_ slope: SlopeTier = .steady) -> PlaceholderLayout {
        PlaceholderLayout(size: homeSize, canvas: .appScreen, slope: slope, insets: homeInsets)
    }

    private static func center(_ rect: CGRect) -> CGPoint { CGPoint(x: rect.midX, y: rect.midY) }

    @Test("A clear sky is the sun and the moon in one place; a cloudy one adds the cloud before their lower third; rain is the rain under a cloud of its own")
    func piecesByWeather() {
        let layout = Self.home()
        let place = layout.weatherPlace(figureAt: 0.2)
        let clear = WatercolorSky.pieces(.clear, in: layout, figureAt: 0.2)
        #expect(clear.map(\.art) == [.sun, .moon])
        #expect(clear[0].rect == clear[1].rect)
        #expect(isApproximatelyEqual(Self.center(clear[0].rect), place.center, tolerance: 1e-9))
        #expect(isApproximatelyEqual(Double(clear[0].paintRect.width), Double(layout.weatherSize * WatercolorSky.sunWidth), tolerance: 1e-9))
        #expect(isApproximatelyEqual(Double(clear[0].rect.height), Double(clear[0].rect.width), tolerance: 1e-9), "a square sheet")
        #expect(clear[0].rect.width > clear[0].paintRect.width, "the light runs out into the sky past what counts as the sun")

        let cloudy = WatercolorSky.pieces(.cloudy, in: layout, figureAt: 0.2)
        #expect(cloudy.map(\.art) == [.sun, .moon, .cloud])
        #expect(Array(cloudy.prefix(2)) == clear)
        let cloud: CGRect = cloudy[2].paintRect
        #expect(cloud.minX < place.center.x && cloud.maxX > place.center.x && cloud.midY > place.center.y, "across the sun, low")
        #expect(cloud.midX > place.center.x, "and out toward the picture's edge")
        #expect(cloud.minY > clear[0].paintRect.minY && cloud.maxY < clear[0].paintRect.maxY, "the sun stands out over it")
        #expect(cloud.width > clear[0].paintRect.width, "wider than the sun with its light: it is read at a glance")
        #expect(isApproximatelyEqual(Double(cloudy[2].rect.height / cloudy[2].rect.width), 181.0 / 383, tolerance: 1e-9))

        let rain = WatercolorSky.pieces(.rain, in: layout, figureAt: 0.2)
        #expect(rain.map(\.art) == [.rain, .rainCloud], "the rain is painted first, its cloud over it")
        #expect(rain[0].paintRect.midY > rain[1].paintRect.midY, "the rain falls from under its cloud")
        #expect(rain[0].paintRect.minY < rain[1].paintRect.maxY, "and begins inside it")
        #expect(rain[0].paintRect.minX > rain[1].paintRect.minX && rain[0].paintRect.maxX < rain[1].paintRect.maxX)
    }

    /// Since 26 December 2026 the rain is turned over with its cloud (D-UI-32): until then it slanted the same way in both halves.
    @Test("Once the figure has passed the middle the pieces are painted in the other half, the clouds and the rain turned over: their tall head stays at the picture's edge, and the light is never turned")
    func mirroredWithTheWeatherPlace() {
        for slope in SlopeTier.allCases {
            let layout = Self.home(slope)
            let middle = Double(Self.homeSize.width) / 2
            for weather in [Weather.clear, .cloudy, .rain] {
                let before = WatercolorSky.pieces(weather, in: layout, figureAt: 0.3)
                let after = WatercolorSky.pieces(weather, in: layout, figureAt: 0.8)
                #expect(before.map(\.art) == after.map(\.art))
                for (a, b) in zip(before, after) {
                    #expect(a.rect.size == b.rect.size && a.rect.midY == b.rect.midY, "\(slope) \(weather) \(a.art)")
                    #expect(Double(a.rect.midX) > middle && Double(b.rect.midX) < middle, "\(slope) \(weather) \(a.art)")
                    #expect(isApproximatelyEqual(Double(a.rect.midX + b.rect.midX), 2 * middle, tolerance: 1e-9), "\(slope) \(weather) \(a.art)")
                    #expect(isApproximatelyEqual(Double(a.paintRect.midX + b.paintRect.midX), 2 * middle, tolerance: 1e-9), "\(slope) \(weather) \(a.art)")
                    let isLight: Bool = a.art == .sun || a.art == .moon
                    #expect(!a.isMirrored && b.isMirrored == !isLight, "\(slope) \(weather) \(a.art)")
                }
            }
        }
    }

    @Test("A small still holds its sky whole and centred, by night with the moon in the sun's place, and no piece outgrows the sun's still")
    func stillFitsItsBox() {
        let box = CGSize(width: 46, height: 46)
        let arts: [(Weather, [SkyPiece.Art], [SkyPiece.Art])] = [
            (.clear, [.sun], [.moon]), (.cloudy, [.sun, .cloud], [.moon, .cloud]), (.rain, [.rain, .rainCloud], [.rain, .rainCloud]),
        ]
        for (weather, day, night) in arts {
            #expect(WatercolorSky.still(weather, isNight: false, in: box).map(\.art) == day)
            #expect(WatercolorSky.still(weather, isNight: true, in: box).map(\.art) == night)
            for isNight in [false, true] {
                let pieces = WatercolorSky.still(weather, isNight: isNight, in: box)
                let paint = pieces.reduce(CGRect.null) { whole, piece in whole.union(piece.paintRect) }
                #expect(paint.minX >= -1e-9 && paint.maxX <= box.width + 1e-9 && paint.minY >= -1e-9 && paint.maxY <= box.height + 1e-9, "\(weather)")
                #expect(isApproximatelyEqual(Self.center(paint), CGPoint(x: 23, y: 23), tolerance: 1e-9), "\(weather)")
                #expect(max(paint.width, paint.height) > 0.75 * box.width, "\(weather) fills its still")
            }
        }
        #expect(isApproximatelyEqual(Double(WatercolorSky.still(.clear, isNight: false, in: box)[0].paintRect.width), 46, tolerance: 1e-9))
        // The rain's cloud is wider than the sun with its light, so its still is drawn a little smaller and its cloud fills the width;
        // where there is room beside it the scene's own proportions hold: beside the sun of the clear still, it is as large as in the picture.
        let cloud = WatercolorSky.still(.rain, isNight: false, in: box)[1]
        #expect(isApproximatelyEqual(Double(cloud.paintRect.width), 46, tolerance: 1e-9))
        let roomy = WatercolorSky.still(.rain, isNight: false, in: CGSize(width: 80, height: 46))[1]
        #expect(isApproximatelyEqual(Double(roomy.rect.width / 46), Double(WatercolorSky.rainCloudWidth / WatercolorSky.sunWidth), tolerance: 1e-9))
        // A wide box is as good as a square one: the height decides, and the sky stands in its middle.
        let wide = WatercolorSky.still(.clear, isNight: false, in: CGSize(width: 80, height: 46))[0].paintRect
        #expect(isApproximatelyEqual(Double(wide.width), 46, tolerance: 1e-9) && isApproximatelyEqual(Double(wide.midX), 40, tolerance: 1e-9))
    }

    @Test("Each art's paint lies inside its sheet; the sun's and the moon's light is a disc in the middle of theirs")
    func paintLiesInTheSheet() {
        for art in SkyPiece.Art.allCases {
            let piece = SkyPiece(art, width: 120, center: CGPoint(x: 200, y: 100))
            let paint = piece.paintRect
            #expect(paint.minX >= piece.rect.minX - 1e-9 && paint.maxX <= piece.rect.maxX + 1e-9, "\(art)")
            #expect(paint.minY >= piece.rect.minY - 1e-9 && paint.maxY <= piece.rect.maxY + 1e-9, "\(art)")
            #expect(paint.width > 0 && paint.height > 0)
        }
        #expect(WatercolorSky.lightReach > 0.4 && WatercolorSky.lightReach < 0.5)
        let sun = SkyPiece(.sun, width: 120, center: CGPoint(x: 200, y: 100))
        let reach: CGFloat = 120 * WatercolorSky.sunWidth / WatercolorSky.lightSheet * WatercolorSky.lightReach
        #expect(isApproximatelyEqual(Double(sun.paintCorner), Double(reach), tolerance: 1e-9) && isApproximatelyEqual(Double(sun.paint.width), Double(2 * reach), tolerance: 1e-9))
        #expect(isApproximatelyEqual(Self.center(sun.paint), CGPoint(x: 200, y: 100), tolerance: 1e-9))
    }

    @Test("Toward the figure no piece reaches further than the sun's light, on either side: what keeps him clear of the light keeps him clear of them all")
    func towardHim() {
        for slope in SlopeTier.allCases {
            let layout = Self.home(slope)
            for side in [CGFloat(1), -1] {
                let place = layout.weatherPlace(side: side)
                for weather in Weather.allCases {
                    for piece in WatercolorSky.pieces(weather, in: layout, at: place) {
                        let reach: CGFloat = side > 0 ? place.center.x - piece.paint.minX : piece.paint.maxX - place.center.x
                        #expect(reach <= layout.sunReach + 1e-9, "\(slope) \(side) \(weather) \(piece.art): \(reach / layout.weatherSize)")
                    }
                }
            }
        }
    }

    @Test("On Home the pieces stay inside the frame at their own place and at its mirror image, clear of the ground")
    func piecesFitHome() {
        let frame = CGRect(origin: .zero, size: Self.homeSize)
        for slope in SlopeTier.allCases {
            let layout = Self.home(slope)
            for u in [0.0, 0.5, 0.51, 1.0] {
                let light = WatercolorSky.pieces(.clear, in: layout, figureAt: u)[0]
                let reach = light.paint.width / 2
                #expect(light.rect.midX - reach >= frame.minX && light.rect.midX + reach <= frame.maxX, "\(slope) u = \(u)")
                #expect(light.rect.midY - reach >= frame.minY, "\(slope) u = \(u)")
                // The sun's light ends above the tier's highest ground (the line's high end, at the frame's edge).
                let highest: CGFloat = min(layout.groundY(at: 0), layout.groundY(at: frame.maxX))
                #expect(light.rect.midY + reach < highest, "\(slope) u = \(u)")
            }
        }
    }
}
