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

    @Test("The sky's piece is whole in the picture and over the grass, on either side, in every weather, on every slope and size")
    func theSkysPiece() {
        for (canvas, size) in SceneLineBandTests.sizes {
            for slope in SlopeTier.allCases {
                let layout = Self.layout(canvas, size, slope)
                let grass: CGFloat = Sky.grass * layout.figureHeight
                for side in [CGFloat(1), -1] {
                    let place: WeatherPlace = layout.weatherPlace(side: side)
                    #expect(layout.weatherSize == min(size.width, size.height) * (canvas == .systemSmall ? 0.165 : 0.19))
                    // The boxes the layout keeps clear, which hold every piece (`everyPieceIsInABox`): the widest cloud whole in the picture.
                    let half: CGFloat = 1.38 * layout.weatherSize
                    #expect(place.center.x - half >= 0 && place.center.x + half <= size.width, "\(canvas) \(size) \(slope) side \(side): \(place.center)")
                    for box in Sky.boxes {
                        let foot: CGFloat = place.center.y + box.foot * layout.weatherSize + box.air
                        for x in [place.center.x - box.half * layout.weatherSize, place.center.x + box.half * layout.weatherSize] {
                            #expect(foot <= layout.groundY(at: x) - grass + 1e-6, "\(canvas) \(size) \(slope) side \(side) \(box)")
                        }
                    }
                    let under: CGFloat = (layout.groundY(at: place.center.x) - grass - place.center.y) * CGFloat(cos(layout.slopeRadians))
                    #expect(under >= Sky.light * layout.weatherSize + Sky.air - 1e-6, "\(canvas) \(size) \(slope) side \(side): the light \(under) pt over the grass")
                    #expect(place.center.y - Sky.light * layout.weatherSize >= 0)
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
                #expect(isApproximatelyEqual(share, isMoved ? 0.511 : own, tolerance: 0.001), "\(canvas) \(slope): \(share)")
            }
        }
    }

    @Test("Every piece of every sky lies in the boxes the layout keeps over the grass")
    func everyPieceIsInABox() {
        let layout = Self.layout(.systemMedium, SceneCanvas.systemMedium.referenceSize, .steady)
        let z: CGFloat = layout.weatherSize
        for side in [CGFloat(1), -1] {
            let place: WeatherPlace = layout.weatherPlace(side: side)
            for weather in Weather.allCases {
                for piece in WatercolorSky.pieces(weather, in: layout, at: place) {
                    let paint: CGRect = piece.paint
                    let half: CGFloat = max(place.center.x - paint.minX, paint.maxX - place.center.x) / z
                    let foot: CGFloat = (paint.maxY - place.center.y) / z
                    switch piece.art {
                    case .sun, .moon: #expect(half <= Sky.light + 1e-9, "\(weather) \(piece.art): \(half)")
                    case .cloud: #expect(half <= Sky.boxes[0].half && foot <= Sky.boxes[0].foot, "\(weather) \(piece.art) side \(side): \(half), \(foot)")
                    case .rain: #expect(half <= Sky.boxes[1].half && foot <= Sky.boxes[1].foot, "\(weather) \(piece.art) side \(side): \(half), \(foot)")
                    }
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
