import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The picture of the Home Screen widget in which he lives (`SceneComposition.living`, 26 December 2026; the plan's 4.1): how large he
/// stands, and what has room round him on every size, slope and place on the road.
@Suite("The living widget's picture")
struct SceneLivingLayoutTests {

    private typealias Sky = SceneLayoutMetrics.LivingSky

    /// The child's height in the drawing's units (`FigurePartArt.figureHeight`, a file of the Mac's build), and the grown-up's from the
    /// ground to the hair where they stand (rest-middle-stand, 699 px at 0.48 px a unit).
    private static let child: Double = 1168
    private static let grownUp: Double = 1456

    private static func layout(_ canvas: SceneCanvas, _ size: CGSize, _ slope: SlopeTier) -> PlaceholderLayout {
        PlaceholderLayout(size: size, canvas: canvas, slope: slope, composition: .living)
    }

    @Test("The grown-up is 0.6 of the picture's height tall, and one unit of the drawn people is 0.21 pixels of a widget 170 pt high: a step of the grown-up's walk is a whole number of pixels")
    func hisSize() {
        for (canvas, size) in SceneLineBandTests.sizes {
            let layout = Self.layout(canvas, size, .steady)
            let grownUp: CGFloat = layout.figureHeight * CGFloat(Self.grownUp / Self.child)
            #expect(isApproximatelyEqual(Double(grownUp / size.height), 0.6, tolerance: 0.001), "\(canvas) \(size): \(grownUp) pt")
            guard size.height == 170 else { continue }
            let pixels: Double = Double(layout.figureHeight) * 3 / Self.child
            #expect(isApproximatelyEqual(pixels, 0.21, tolerance: 0.0002), "\(canvas): \(pixels) pixels a unit")
        }
    }

    @Test("At every place on every road his hair keeps a tenth of the height from the top, an arm raised a quarter of his height over it stays in the picture, and the day still moves him")
    func roomOverHim() {
        for (canvas, size) in SceneLineBandTests.sizes {
            for slope in SlopeTier.allCases {
                let layout = Self.layout(canvas, size, slope)
                let highest: CGFloat = min(layout.groundPoint(at: 0).y, layout.groundPoint(at: 1).y)
                let hair: CGFloat = highest - layout.figureHeight * CGFloat(SceneLayoutMetrics.figureHeadroom)
                #expect(hair >= size.height * 0.10 - 1e-6, "\(canvas) \(size) \(slope): the hair at \(hair)")
                let arm: CGFloat = highest - layout.figureHeight * CGFloat(Self.grownUp / Self.child) * 1.25
                #expect(arm >= 0, "\(canvas) \(size) \(slope): a raised arm at \(arm)")
                let road: CGFloat = layout.groundEnd.x - layout.groundStart.x
                #expect(road >= size.height / 3, "\(canvas) \(size) \(slope): a road of \(road)")
            }
        }
    }

    /// The least a room of the sky keeps over the grass (points, at right angles to the ground line), its lower corners round.
    private static func air(under room: Sky.Room, at place: WeatherPlace, in layout: PlaceholderLayout) -> CGFloat {
        let z: CGFloat = layout.weatherSize
        let grass: CGFloat = Sky.grass * layout.figureHeight
        let left: CGFloat = place.side > 0 ? room.inward : room.outward
        let right: CGFloat = place.side > 0 ? room.outward : room.inward
        let corners: [CGFloat] = [place.center.x - (left - room.corner) * z, place.center.x + (right - room.corner) * z]
        let y: CGFloat = place.center.y + (room.foot - room.corner) * z
        return corners.map { (layout.groundY(at: $0) - grass - y) * CGFloat(cos(layout.slopeRadians)) - room.corner * z }.min() ?? 0
    }

    @Test("The sky's piece is whole in the picture and over the grass, on either side, in every weather, on every slope and size")
    func theSkysPiece() {
        for (canvas, size) in SceneLineBandTests.sizes {
            for slope in SlopeTier.allCases {
                let layout = Self.layout(canvas, size, slope)
                let z: CGFloat = layout.weatherSize
                #expect(z == min(size.width, size.height) * (canvas == .systemSmall ? 0.165 : 0.19))
                for side in [CGFloat(1), -1] {
                    let place: WeatherPlace = layout.weatherPlace(side: side)
                    // The rooms the layout keeps, which hold every piece (`everyPieceHasItsRoom`): the widest cloud whole in the picture.
                    let widest: CGFloat = max(Sky.fairCloud.outward, Sky.rainCloud.outward) * z
                    let edge: CGFloat = side > 0 ? size.width - place.center.x : place.center.x
                    #expect(edge >= widest, "\(canvas) \(size) \(slope) side \(side): \(edge) pt to the edge, the cloud \(widest)")
                    #expect(place.center.y >= Sky.light.foot * z, "\(canvas) \(size) \(slope): the rays from the top")
                    for room in Sky.rooms {
                        let air: CGFloat = Self.air(under: room, at: place, in: layout)
                        #expect(air >= min(room.air, room.air * CGFloat(cos(layout.slopeRadians))) - 1e-6, "\(canvas) \(size) \(slope) side \(side) \(room): \(air) pt")
                    }
                }
                #expect(layout.weatherPlaceOverGrass(figureAt: 0) == layout.weatherPlace(figureAt: 0))
            }
        }
        // Only the steepest road of the wide picture moves it, to the picture's middle.
        for canvas in [SceneCanvas.systemSmall, .systemMedium] {
            for slope in SlopeTier.allCases {
                let layout = Self.layout(canvas, canvas.referenceSize, slope)
                let share: Double = Double(layout.weatherPlace(side: 1).center.x / canvas.referenceSize.width)
                let own: Double = canvas == .systemSmall ? 0.765 : 0.82
                let isMoved: Bool = canvas == .systemMedium && slope == .recover
                #expect(isApproximatelyEqual(share, isMoved ? 0.53 : own, tolerance: 0.01), "\(canvas) \(slope): \(share)")
            }
        }
    }

    @Test("Every piece of every sky lies in a room the layout keeps over the grass")
    func everyPieceHasItsRoom() {
        let layout = Self.layout(.systemMedium, SceneCanvas.systemMedium.referenceSize, .steady)
        let z: CGFloat = layout.weatherSize
        for side in [CGFloat(1), -1] {
            let place: WeatherPlace = layout.weatherPlace(side: side)
            for weather in Weather.allCases {
                for piece in WatercolorSky.pieces(weather, in: layout, at: place) {
                    let paint: CGRect = piece.paint
                    let left: CGFloat = (place.center.x - paint.minX) / z
                    let right: CGFloat = (paint.maxX - place.center.x) / z
                    let foot: CGFloat = (paint.maxY - place.center.y) / z
                    let holds: Bool = Sky.rooms.contains { room in
                        (side > 0 ? left : right) <= room.inward + 1e-9 && (side > 0 ? right : left) <= room.outward + 1e-9
                            && foot <= room.foot + 1e-9
                    }
                    #expect(holds, "\(weather) \(piece.art) side \(side): \(left) left, \(right) right, \(foot) down")
                }
            }
        }
    }

    @Test("Only the two Home Screen widgets have this picture; every other family draws as framed, and the public build's widget keeps its numbers")
    func whoHasIt() {
        for canvas in SceneCanvas.allCases {
            let lives: Bool = canvas == .systemSmall || canvas == .systemMedium
            let layout = PlaceholderLayout(size: canvas.referenceSize, canvas: canvas, slope: .care, composition: .living)
            let framed = PlaceholderLayout(size: canvas.referenceSize, canvas: canvas, slope: .care)
            #expect(layout.composition == (lives ? .living : .framed), "\(canvas)")
            #expect((layout == framed) == !lives, "\(canvas)")
            // A widget's hill fills the picture from the top in both (`PlaceholderLayout.hillTop`).
            #expect(layout.hillTop == 0, "\(canvas)")
        }
        #expect(SceneLayoutMetrics.metrics(for: .systemSmall).figureSize == 0.30)
        #expect(SceneLayoutMetrics.metrics(for: .systemMedium).figureSize == 0.30)
    }
}
