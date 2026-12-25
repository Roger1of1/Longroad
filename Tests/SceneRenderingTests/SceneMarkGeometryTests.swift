import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The picture's marks in Home's key row (`SceneMarkGeometry`, 25 December 2026, D-UI-25): what they are made of and that they stay
/// inside their square.
@Suite("Scene marks")
struct SceneMarkGeometryTests {

    static let night = SceneDaylight(minuteOfDay: 0)

    @Test("The sky's mark is made of the picture's own sheets: the sun, the sun behind the cloud, the rain under the cloud")
    func sheets() {
        #expect(SceneMarkGeometry.skyPieces(.clear, daylight: .day, side: 28).map(\.art) == [.sun])
        #expect(SceneMarkGeometry.skyPieces(.cloudy, daylight: .day, side: 28).map(\.art) == [.sun, .cloud])
        #expect(SceneMarkGeometry.skyPieces(.rain, daylight: .day, side: 28).map(\.art) == [.rain, .cloud])
    }

    @Test("At night the moon stands where the sun stood, as in the picture; the rain has neither")
    func night() {
        #expect(SceneMarkGeometry.skyPieces(.clear, daylight: Self.night, side: 28).map(\.art) == [.moon])
        #expect(SceneMarkGeometry.skyPieces(.cloudy, daylight: Self.night, side: 28).map(\.art) == [.moon, .cloud])
        #expect(SceneMarkGeometry.skyPieces(.rain, daylight: Self.night, side: 28).map(\.art) == [.rain, .cloud])
        // Neither is up for a few minutes at dusk: the mark keeps the sun until the moon is there.
        for minute in stride(from: 0, to: 1_440, by: 5) {
            let daylight = SceneDaylight(minuteOfDay: Double(minute))
            let art = SceneMarkGeometry.skyPieces(.clear, daylight: daylight, side: 28).map(\.art)
            #expect(art == (daylight.moon > 0 ? [.moon] : [.sun]), "\(minute) min")
        }
    }

    @Test("The paint of every sky stays inside the square, a ray's end or two points over it at the most, and fills most of it")
    func insideTheSquare() {
        let side: CGFloat = 28
        let square = CGRect(x: 0, y: 0, width: side, height: side)
        for weather in [Weather.clear, .cloudy, .rain] {
            let paint: CGRect = SceneMarkGeometry.skyPieces(weather, daylight: .day, side: side).reduce(CGRect.null) { union, piece in
                // The sun's paint is a disc of `lightReach` about its sheet's middle.
                let isLight: Bool = piece.art == .sun || piece.art == .moon
                let inset: CGFloat = isLight ? (0.5 - WatercolorSky.lightReach) * piece.rect.width : 0
                return union.union(piece.paintRect.insetBy(dx: inset, dy: inset))
            }
            #expect(square.insetBy(dx: -3.5, dy: -3.5).contains(paint), "\(weather): \(paint)")
            #expect(paint.width >= 0.8 * side && paint.height >= 0.75 * side, "\(weather): \(paint)")
        }
    }

    @Test("Each tier's road has a slope of its own, down for a good recovery, up for a low one, inside the square")
    func roads() {
        let rise: (SlopeTier?) -> CGFloat = { tier in
            let road = SceneMarkGeometry.road(tier, side: 28)
            return road.start.y - road.end.y
        }
        #expect(rise(.go) == -8 && rise(.steady) == 0 && rise(.care) == 9 && rise(.recover) == 16)
        #expect(rise(nil) == 0)
        for tier in [SlopeTier.go, .steady, .care, .recover] {
            // The same sign as the picture's own angle.
            #expect((rise(tier) > 0) == (tier.degrees > 0) && (rise(tier) < 0) == (tier.degrees < 0))
            let road = SceneMarkGeometry.road(tier, side: 28)
            #expect(road.start.x == 2 && road.end.x == 26 && road.foot == 24)
            #expect(max(road.start.y, road.end.y) < road.foot && min(road.start.y, road.end.y) >= 2)
        }
        // It grows with its square.
        let large = SceneMarkGeometry.road(.care, side: 56)
        #expect(large.start == CGPoint(x: 4, y: 36) && large.end == CGPoint(x: 52, y: 18) && large.foot == 48)
    }
}
