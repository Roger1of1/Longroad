import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The full-screen composition (the scene Home, product v3): the prototype's numbers on its 402 x 874 pt screen, and the rules
/// that hold on every size from 375 x 667 to 440 x 956 pt. The figure's own frames against the screen's edges are the app
/// probe's check (`tools/figure-rig/app-probe/run.sh check`); the layout's rules are here.
@Suite("Full-screen composition")
struct FullScreenLayoutTests {

    static let screens: [CGSize] = [
        CGSize(width: 402, height: 874), CGSize(width: 375, height: 667), CGSize(width: 390, height: 844),
        CGSize(width: 393, height: 852), CGSize(width: 430, height: 932), CGSize(width: 440, height: 956),
    ]

    private static func layout(_ size: CGSize, _ slope: SlopeTier) -> PlaceholderLayout {
        PlaceholderLayout(size: size, canvas: .appScreen, slope: slope, composition: .fullScreen)
    }

    @Test("On the 402 x 874 pt screen: the ground's low end at 0.707 of the height, the road kept 16 pt clear of the edges")
    func prototypeNumbers() {
        let layout = Self.layout(CGSize(width: 402, height: 874), .gentle)
        // The line's slope keeps the prototype's span; the figure walks its inner part, which keeps the furthest frame 16 pt inside
        // the edges: 0.47 behind and 0.62 ahead of the child's height.
        #expect(isApproximatelyEqual(Double(layout.groundStart.x), 86, tolerance: 0.01))
        #expect(isApproximatelyEqual(Double(layout.groundEnd.x), 316, tolerance: 0.01))
        // Typed steps: the compiler was slow on the literals' arithmetic inside the macro (the type-check guard, under load).
        let child: Double = 196
        let lowEnd: Double = 16 + 0.47 * child
        let highEnd: Double = 402 - 16 - 0.62 * child
        let groundY: Double = 0.707 * 874
        let weatherX: Double = 0.79 * 402
        let weatherY: Double = 0.364 * 874
        #expect(isApproximatelyEqual(Double(layout.groundPoint(at: 0).x), lowEnd, tolerance: 0.01))
        #expect(isApproximatelyEqual(Double(layout.groundPoint(at: 1).x), highEnd, tolerance: 0.01))
        #expect(isApproximatelyEqual(Double(layout.figureHeight), 196, tolerance: 0.01))
        #expect(isApproximatelyEqual(Double(layout.groundStart.y), groundY, tolerance: 0.01))
        #expect(isApproximatelyEqual(Double(layout.weatherCenter.x), weatherX, tolerance: 0.01))
        #expect(isApproximatelyEqual(Double(layout.weatherCenter.y), weatherY, tolerance: 0.01))
        #expect(isApproximatelyEqual(Double(layout.weatherSize * WatercolorSky.sunWidth), 92, tolerance: 0.01))
        #expect(layout.size == CGSize(width: 402, height: 874))
        #expect(layout.composition == .fullScreen)
    }

    @Test("The slope's angle is the tier's on every screen (a steep road is shortened, not tilted down)")
    func angles() {
        for size in Self.screens {
            for slope in SlopeTier.allCases {
                let layout = Self.layout(size, slope)
                let degrees = atan2(layout.groundStart.y - layout.groundEnd.y, layout.groundEnd.x - layout.groundStart.x) * 180 / .pi
                #expect(isApproximatelyEqual(Double(degrees), slope.degrees, tolerance: 1e-6), "\(size) \(slope)")
                #expect(layout.groundEnd.x > layout.groundStart.x)
            }
        }
    }

    @Test("Nothing of the sky's piece or of the highest figure above 0.29 of the height, at the high end of every road")
    func headroom() {
        for size in Self.screens {
            for slope in SlopeTier.allCases {
                let layout = Self.layout(size, slope)
                let top = 0.29 * size.height
                // The grown-up's hair at the top of a step: 1.28 of the child's drawn height (`figureHeadroom` 1.29 holds it).
                let hair = layout.groundPoint(at: 1).y - 1.28 * layout.figureHeight
                #expect(hair >= top - 0.01, "\(size) \(slope): hair \(hair) over \(top)")
                for side: CGFloat in [1, -1] {
                    let place = layout.weatherPlace(side: side)
                    for weather in [Weather.clear, .cloudy, .rain] {
                        for piece in WatercolorSky.pieces(weather, in: layout, at: place) {
                            #expect(piece.paintRect.minY >= top - 0.01, "\(size) \(weather) \(piece.art)")
                        }
                    }
                }
            }
        }
    }

    @Test("The ground's low end keeps the bottom 150 pt free")
    func bottomFree() {
        for size in Self.screens {
            for slope in SlopeTier.allCases {
                let layout = Self.layout(size, slope)
                #expect(layout.groundStart.y <= size.height - 150 + 0.01, "\(size)")
                #expect(layout.groundEnd.y <= layout.groundStart.y)
            }
        }
    }

    @Test("The road keeps a body's furthest reach 16 pt inside both edges, at both ends")
    func sides() {
        typealias Metrics = SceneLayoutMetrics.FullScreen
        for size in Self.screens {
            for slope in SlopeTier.allCases {
                let layout = Self.layout(size, slope)
                let behind = layout.groundPoint(at: 0).x - CGFloat(Metrics.reachBehind) * layout.figureHeight
                let ahead = layout.groundPoint(at: 1).x + CGFloat(Metrics.reachAhead) * layout.figureHeight
                #expect(behind >= 16 - 0.01, "\(size) \(slope)")
                #expect(ahead <= size.width - 16 + 0.01, "\(size) \(slope)")
            }
        }
    }

    @Test("The sky's piece is on the half the figure is not in, mirrored about the middle; the child grows with the screen")
    func skySide() {
        let size = CGSize(width: 402, height: 874)
        let layout = Self.layout(size, .gentle)
        #expect(layout.weatherPlace(figureAt: 0.1).side == 1)
        #expect(layout.weatherPlace(figureAt: 1).side == -1)
        #expect(isApproximatelyEqual(Double(layout.weatherPlace(side: -1).center.x), 0.21 * 402, tolerance: 0.01))
        let small = Self.layout(CGSize(width: 375, height: 667), .gentle)
        let large = Self.layout(CGSize(width: 440, height: 956), .gentle)
        #expect(small.figureHeight < layout.figureHeight && layout.figureHeight < large.figureHeight)
    }

    @Test("The framed composition and every widget family are as they were")
    func framedUnchanged() {
        for canvas in SceneCanvas.allCases {
            let plain = PlaceholderLayout(size: canvas.referenceSize, canvas: canvas, slope: .uphill)
            let named = PlaceholderLayout(size: canvas.referenceSize, canvas: canvas, slope: .uphill, composition: .framed)
            #expect(plain == named)
            #expect(plain.composition == .framed)
        }
        // A widget family asked for the full screen draws as it always did.
        let small = SceneCanvas.systemSmall.referenceSize
        let widget = PlaceholderLayout(size: small, canvas: .systemSmall, slope: .uphill, composition: .fullScreen)
        #expect(widget == PlaceholderLayout(size: small, canvas: .systemSmall, slope: .uphill))
    }

    @Test("The hill wash begins at the ground's highest point (less 24 pt) on the full screen, and at the top of the canvas everywhere else")
    func hillBand() {
        for size in Self.screens {
            for slope in SlopeTier.allCases {
                let layout = Self.layout(size, slope)
                #expect(abs(layout.hillTop - (min(layout.groundStart.y, layout.groundEnd.y) - 24)) < 0.01)
                #expect(layout.hillTop > size.height / 2 && layout.hillTop < size.height)
            }
        }
        for canvas in SceneCanvas.allCases {
            #expect(PlaceholderLayout(size: canvas.referenceSize, canvas: canvas, slope: .steep).hillTop == 0)
        }
    }

    @Test("The context's full-screen entry sets the composition and nothing else")
    func context() {
        let context = SceneRenderContext.appFullScreen()
        #expect(context.composition == .fullScreen && context.canvas == .appScreen && context.layoutInsets == .zero)
        #expect(SceneRenderContext.appScreen().composition == .framed)
        #expect(SceneRenderContext.widget(.systemSmall).composition == .framed)
    }
}
