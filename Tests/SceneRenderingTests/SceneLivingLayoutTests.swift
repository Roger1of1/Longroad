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
        for (canvas, size) in HomeScreenWidgets.sizes {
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
        for (canvas, size) in HomeScreenWidgets.sizes {
            for slope in SlopeTier.allCases {
                let layout = Self.layout(canvas, size, slope)
                let highest: CGFloat = min(layout.groundPoint(at: 0).y, layout.groundPoint(at: 1).y)
                let hair: CGFloat = highest - layout.figureHeight * CGFloat(SceneLayoutMetrics.figureHeadroom)
                #expect(hair >= size.height * 0.10 - 1e-6, "\(canvas) \(size) \(slope): the hair at \(hair)")
                let arm: CGFloat = highest - layout.figureHeight * CGFloat(Self.grownUp / Self.child) * 1.25
                #expect(arm >= 0, "\(canvas) \(size) \(slope): a raised arm at \(arm)")
                // A third of the height on both until 26 December 2026: on the small picture everything he does has to end before the
                // sky's piece (`whateverHeDoes`), so the day moves him 27 of the 170 pt there.
                let road: CGFloat = layout.groundEnd.x - layout.groundStart.x
                #expect(road >= size.height * (canvas == .systemSmall ? 0.15 : 1.0 / 3), "\(canvas) \(size) \(slope): a road of \(road)")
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
        for (canvas, size) in HomeScreenWidgets.sizes {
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
                    #expect(place.center.y >= Sky.light.foot * z, "\(canvas) \(size) \(slope): the light from the top")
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
                #expect(isApproximatelyEqual(share, isMoved ? 0.54 : own, tolerance: 0.01), "\(canvas) \(slope): \(share)")
            }
        }
    }

    /// How far a column of his ink stays from a room of the sky, open upward with round lower corners (points; negative: inside it).
    private static func air(from column: CGRect, to room: Sky.Room, sunk: CGFloat, at place: WeatherPlace, in layout: PlaceholderLayout) -> CGFloat {
        let z: CGFloat = layout.weatherSize
        let corner: CGFloat = room.corner * z
        let left: CGFloat = place.center.x - (place.side > 0 ? room.inward : room.outward) * z + corner
        let right: CGFloat = place.center.x + (place.side > 0 ? room.outward : room.inward) * z - corner
        let foot: CGFloat = place.center.y + (room.foot + sunk) * z - corner
        let across: CGFloat = max(left - column.maxX, column.minX - right, 0)
        let down: CGFloat = max(column.minY - foot, 0)
        return hypot(across, down) - corner
    }

    /// In the posture he mostly has in each film. What he does in between, a jump or an arm that waves, is held to the same picture by picture
    /// where they are at hand (`tools/widget-film/phone.py`).
    @Test("Whatever film he is in, its pictures are whole in the widget's, and he keeps 2 of 170 pt from the sky's piece, the sun half sunk too, at the place where he always is, on every road")
    func whateverHeDoes() throws {
        let film = try #require(HomeScreenWidgets.film)
        #expect(film.channels.count >= 24)
        for (canvas, size) in HomeScreenWidgets.sizes {
            let least: CGFloat = 2 * size.height / 170 - 1e-6
            for slope in SlopeTier.allCases {
                let layout = Self.layout(canvas, size, slope)
                let u: Double = SceneLivingStand.position(canvas: canvas, slope: slope, size: size)
                let place: WeatherPlace = layout.weatherPlace(figureAt: u)
                // The piece stands before him, where he looks.
                #expect(place.side == 1, "\(size) \(slope)")
                for name in film.channels.keys {
                    let tile = try #require(HomeScreenWidgets.tile(name, of: film, on: layout, at: u))
                    let isWhole: Bool = tile.minX >= -1 && tile.maxX <= size.width && tile.minY >= 0
                    #expect(isWhole, "\(name) on \(canvas) \(size.width) \(slope): \(tile) is cut at the picture's edge")
                    var air: CGFloat = .infinity
                    for column in HomeScreenWidgets.ink(name, of: film, on: layout, at: u) {
                        for room in Sky.rooms {
                            // The sun fades as it sinks 0.35 of its size at dusk: half gone, it has sunk half of that.
                            let sunk: [CGFloat] = room == Sky.light ? [0, 0.175] : [0]
                            for sink in sunk { air = min(air, Self.air(from: column, to: room, sunk: sink, at: place, in: layout)) }
                        }
                    }
                    #expect(air >= least, "\(name) on \(canvas) \(size.width) \(slope): \(air) pt from the sky's piece")
                }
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

    @Test("Only the two Home Screen widgets have this picture; every other family draws as framed")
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
