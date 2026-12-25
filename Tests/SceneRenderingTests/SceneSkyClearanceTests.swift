import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The sky's piece in the Home Screen widgets keeps clear of him, and on the small one leaves the strip over it free (25 December
/// 2026, D-UI-26). The rule is 3 pt from every picture a widget draws, and two slow checks hold it on the pictures themselves: the
/// app probe on every body's stills (`checkPicture`, tools/figure-rig/app-probe/picture.swift) and the widget bake's tests on the
/// drawn frames' own ink (tools/widget-bake/tests/test_drawn_clear_of_sky.py). This is the quick one, for whoever changes
/// `SceneLayoutMetrics`: it runs in the fast suite and on Linux (`tools/linux-check/Package.swift.linux`).
@Suite("The sky's piece keeps clear of him")
struct SceneSkyClearanceTests {

    /// The bodies `FigureReach.measured` holds, and each one's height over the reference's (`FigureBodyFit.measured`).
    private static let bodies: [(key: String, ratio: CGFloat)] = [(FigureReach.reference, 1), ("middle", 1.189), ("old", 0.992)]

    /// How far the sun sinks as it fades at dusk, in weather sizes (`WatercolorArt.Daylight.sunDrop`, a file of the Mac's build).
    private static let sunDrop: CGFloat = 0.35

    @Test("The widest outline of every body, in any posture or change, stays off the sky's piece on every slope and size, at every place on the road")
    func offThePiece() throws {
        for (canvas, size) in SceneLineBandTests.sizes {
            for slope in SlopeTier.allCases {
                let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope)
                let places: [Double] = Self.places(on: layout)
                for body in Self.bodies {
                    for group in FigureReach.Group.allCases {
                        let reach = try #require(FigureReach.measured[body.key]?[group]?[slope])
                        var least = CGFloat.infinity
                        var nearest = ""
                        for u in places {
                            let zones: [CGRect] = reach.zones(ground: layout.groundPoint(at: u), height: layout.figureHeight * body.ratio)
                            for weather in Weather.allCases {
                                let gap: CGFloat = Self.gap(zones, WatercolorSky.pieces(weather, in: layout, figureAt: u), size: layout.weatherSize)
                                if gap < least { (least, nearest) = (gap, "u = \(u), \(weather)") }
                            }
                        }
                        // 1 pt, not the pictures' 3: the outline takes in every frame the rig ever draws, the older man's stick at
                        // the end of its swing among them, in bands of a tenth of his height.
                        #expect(least >= 1, "\(canvas) \(size) \(slope) \(body.key) \(group): \(least) pt at \(nearest)")
                    }
                }
            }
        }
    }

    @Test("On the small widget the strip from 28 to 43 of its 170 pt is free of the sky's piece on both sides, in every weather: a second line fits there")
    func aSecondLineOverThePiece() {
        for (canvas, size) in SceneLineBandTests.sizes where canvas == .systemSmall {
            for slope in SlopeTier.allCases {
                let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope)
                for side in [CGFloat(1), -1] {
                    for weather in Weather.allCases {
                        for piece in WatercolorSky.pieces(weather, in: layout, at: layout.weatherPlace(side: side)) {
                            let top: CGFloat = Self.isRound(piece) ? piece.rect.midY - Self.radius(of: piece) : piece.paintRect.minY
                            #expect(top >= size.height * 43 / 170, "\(size) \(slope) side \(side) \(weather) \(piece.art): it begins at \(top) pt")
                        }
                    }
                }
            }
        }
    }

    /// Every fiftieth of the road, and both sides of the place where the sky's piece changes sides (`PlaceholderLayout.weatherPlace`):
    /// he stands nearest to it there.
    private static func places(on layout: PlaceholderLayout) -> [Double] {
        let steps: [Double] = (0...50).map { Double($0) / 50 }
        guard layout.weatherPlace(figureAt: 0).side != layout.weatherPlace(figureAt: 1).side else { return steps }
        var before = 0.0
        var after = 1.0
        while after - before > 1e-6 {
            let middle: Double = (before + after) / 2
            if layout.weatherPlace(figureAt: middle).side == 1 { before = middle } else { after = middle }
        }
        return steps + [before, after]
    }

    /// The sun's and the moon's paint is a disc about their sheet's middle, the cloud's and the rain's a box (`SkyPiece.paintRect`).
    private static func isRound(_ piece: SkyPiece) -> Bool { piece.art == .sun || piece.art == .moon }
    private static func radius(of piece: SkyPiece) -> CGFloat { piece.rect.width * WatercolorSky.lightReach }

    /// How far `zones` stay from the paint of `pieces`, at the narrowest (pt; 0 where they touch), the sun both where it stands and
    /// where it sinks to; `size`: the layout's weather size.
    private static func gap(_ zones: [CGRect], _ pieces: [SkyPiece], size: CGFloat) -> CGFloat {
        var least = CGFloat.infinity
        for piece in pieces {
            for zone in zones {
                if isRound(piece) {
                    let sunk: CGFloat = piece.art == .sun ? sunDrop * size : 0
                    for y in [piece.rect.midY, piece.rect.midY + sunk] {
                        let dx: CGFloat = max(zone.minX - piece.rect.midX, piece.rect.midX - zone.maxX, 0)
                        let dy: CGFloat = max(zone.minY - y, y - zone.maxY, 0)
                        least = min(least, max((dx * dx + dy * dy).squareRoot() - radius(of: piece), 0))
                    }
                } else {
                    let paint: CGRect = piece.paintRect
                    let dx: CGFloat = max(zone.minX - paint.maxX, paint.minX - zone.maxX, 0)
                    let dy: CGFloat = max(zone.minY - paint.maxY, paint.minY - zone.maxY, 0)
                    least = min(least, (dx * dx + dy * dy).squareRoot())
                }
            }
        }
        return least
    }
}
