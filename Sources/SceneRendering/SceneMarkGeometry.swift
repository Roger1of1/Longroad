import Foundation
import SceneEngine

/// Where the lines and the painted sheets of the picture's marks lie (`SceneSkyMark`, `SceneRoadMark`; 25 December 2026, D-UI-25,
/// `docs/plans/2026-12-24-clear-first-minute.md`, section 3.10 (a)), in a square of `side` points. Foundation only, checked off the
/// Mac.
enum SceneMarkGeometry {
    /// The marks are drawn in a box of 28 units, one point each at the size Home's key row shows them.
    static let box: CGFloat = 28
    /// The pencil's width in the box, and its dashes where the thing is not drawn yet (the round caps close 1.8 of each gap).
    static let lineWidth: CGFloat = 1.8
    static let dash: [CGFloat] = [3, 3.4]

    /// The painted sheets of `weather`, back to front: the picture's own, gathered for the small square, with the sun or the moon
    /// as the picture shows them at the hour.
    static func skyPieces(_ weather: Weather, daylight: SceneDaylight, side: CGFloat) -> [SkyPiece] {
        let light: SkyPiece.Art = daylight.moon > daylight.sun ? .moon : .sun
        let at: (_ x: CGFloat, _ y: CGFloat) -> CGPoint = { CGPoint(x: $0 * side, y: $1 * side) }
        switch weather {
        case .clear:
            return [SkyPiece(light, width: 1.07 * side, center: at(0.5, 0.5))]
        case .cloudy:
            return [SkyPiece(light, width: side, center: at(0.36, 0.36)), SkyPiece(.cloud, width: 0.76 * side, center: at(0.62, 0.615))]
        case .rain:
            return [SkyPiece(.rain, width: 0.72 * side, center: at(0.5, 0.74)), SkyPiece(.cloud, width: side, center: at(0.5, 0.34))]
        }
    }

    /// The road from the left to the right, the way the figure walks, and the y its wash ends at. Each tier has a slope of its own,
    /// steeper than the picture's, so that the four are told apart at 28 points; without a tier the road is level.
    static func road(_ tier: SlopeTier?, side: CGFloat) -> (start: CGPoint, end: CGPoint, foot: CGFloat) {
        let heights: (start: CGFloat, end: CGFloat) = switch tier {
        case .go: (9, 17)
        case .steady, nil: (14, 14)
        case .care: (18, 9)
        case .recover: (21, 5)
        }
        let unit: CGFloat = side / box
        return (CGPoint(x: 2 * unit, y: heights.start * unit), CGPoint(x: 26 * unit, y: heights.end * unit), 24 * unit)
    }
}
