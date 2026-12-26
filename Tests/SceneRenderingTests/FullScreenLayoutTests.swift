import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The full-screen composition (the scene Home, product v3): its numbers on a 402 x 874 pt screen, and the rules that hold on every size
/// from 375 x 667 to 440 x 956 pt. The figure's own frames against the screen's edges are the app probe's check
/// (`tools/figure-rig/app-probe/run.sh check`); the layout's rules are here. Since 26 December 2026 the person is 1.12 of his size before and
/// the road's low end lies at 0.765 of the height, not 0.75: the card with the two buttons has left the foot of Home (D-UI-30).
@Suite("Full-screen composition")
struct FullScreenLayoutTests {

    static let screens: [CGSize] = [
        CGSize(width: 402, height: 874), CGSize(width: 375, height: 667), CGSize(width: 390, height: 844),
        CGSize(width: 393, height: 852), CGSize(width: 430, height: 932), CGSize(width: 440, height: 956),
    ]

    /// The screen's bottom safe-area inset: 34 pt on every screen with a home indicator, none on the 375 x 667 pt one.
    static func bottomInset(_ size: CGSize) -> CGFloat {
        size.height <= 700 ? 0 : 34
    }

    private static func layout(_ size: CGSize, _ slope: SlopeTier, bottomInset: CGFloat? = nil) -> PlaceholderLayout {
        PlaceholderLayout(
            size: size, canvas: .appScreen, slope: slope, composition: .fullScreen,
            screenBottomInset: bottomInset ?? Self.bottomInset(size)
        )
    }

    @Test("On the 402 x 874 pt screen: the road's low end at 0.765 of the height, the figure's range kept 16 pt clear of the edges")
    func prototypeNumbers() {
        let layout = Self.layout(CGSize(width: 402, height: 874), .steady)
        // The line's slope keeps the prototype's span; the figure walks its inner part, which keeps the furthest frame 16 pt inside
        // the edges: 0.47 behind and 0.62 ahead of the child's height.
        #expect(isApproximatelyEqual(Double(layout.groundStart.x), 86, tolerance: 0.01))
        #expect(isApproximatelyEqual(Double(layout.groundEnd.x), 316, tolerance: 0.01))
        // Typed steps: the compiler was slow on the literals' arithmetic inside the macro (the type-check guard, under load).
        let child: Double = 220
        let lowEnd: Double = 16 + 0.47 * child
        let highEnd: Double = 402 - 16 - 0.62 * child
        let groundY: Double = 0.765 * 874
        let weatherX: Double = 0.79 * 402
        let weatherY: Double = 0.32 * 874
        #expect(isApproximatelyEqual(Double(layout.groundPoint(at: 0).x), lowEnd, tolerance: 0.01))
        #expect(isApproximatelyEqual(Double(layout.groundPoint(at: 1).x), highEnd, tolerance: 0.01))
        #expect(isApproximatelyEqual(Double(layout.figureHeight), child, tolerance: 0.01))
        #expect(isApproximatelyEqual(Double(layout.groundStart.y), groundY, tolerance: 0.01))
        #expect(isApproximatelyEqual(Double(layout.weatherCenter.x), weatherX, tolerance: 0.01))
        #expect(isApproximatelyEqual(Double(layout.weatherCenter.y), weatherY, tolerance: 0.01))
        #expect(isApproximatelyEqual(Double(layout.weatherSize * WatercolorSky.sunWidth), 92, tolerance: 0.01))
        #expect(layout.size == CGSize(width: 402, height: 874))
        #expect(layout.composition == .fullScreen)
        // Since 3.27.0 the lower ground leaves the head its room: the steep road keeps its whole span here (it was shortened).
        let steep = Self.layout(CGSize(width: 402, height: 874), .recover)
        #expect(isApproximatelyEqual(Double(steep.groundEnd.x), 316, tolerance: 0.01))
    }

    @Test("The foot's top: the height less the bottom inset beyond 6 pt, less 78 pt")
    func footTop() {
        typealias Metrics = SceneLayoutMetrics.FullScreen
        #expect(Metrics.footTop(height: 874, bottomInset: 34) == 768)
        #expect(Metrics.footTop(height: 667, bottomInset: 0) == 589)
        #expect(Metrics.footTop(height: 667, bottomInset: 4) == 589)
        #expect(Metrics.footTop(height: 844, bottomInset: 34) == 738)
        #expect(Metrics.groundRoom == 99 && Metrics.footReach == 78 && Metrics.footInsetOverlap == 6)
    }

    @Test("The road's low end keeps 99 pt over the top of a card at the foot: it binds on 375 x 667 and 390 x 844, not on 402 x 874")
    func groundRoom() {
        typealias Metrics = SceneLayoutMetrics.FullScreen
        for size in Self.screens {
            let inset: CGFloat = Self.bottomInset(size)
            let foot: CGFloat = CGFloat(Metrics.footTop(height: Double(size.height), bottomInset: Double(inset)))
            for slope in SlopeTier.allCases {
                let layout = Self.layout(size, slope)
                let low: CGFloat = max(layout.groundStart.y, layout.groundEnd.y)
                #expect(foot - low >= 99 - 0.01, "\(size) \(slope): \(foot - low) pt over the foot")
                #expect(low <= 0.765 * size.height + 0.01, "\(size) \(slope)")
            }
        }
        // Where it binds and where it does not (the gentle slope; the low end does not depend on the tier).
        let expected: [(CGSize, Double)] = [
            (CGSize(width: 375, height: 667), 490), (CGSize(width: 390, height: 844), 639),
            (CGSize(width: 402, height: 874), 668.61), (CGSize(width: 440, height: 956), 731.34),
        ]
        for (size, y) in expected {
            let layout = Self.layout(size, .steady)
            #expect(isApproximatelyEqual(Double(layout.groundStart.y), y, tolerance: 0.001), "\(size): \(layout.groundStart.y)")
        }
        let small = Self.layout(CGSize(width: 375, height: 667), .steady)
        let share: Double = Double(small.groundStart.y) / 667
        #expect(share > 0.734 && share < 0.735)
    }

    @Test("Without a bottom inset the foot's top is lower; a negative or non-finite inset counts as none")
    func insetEdges() {
        let size = CGSize(width: 390, height: 844)
        let none = Self.layout(size, .steady, bottomInset: 0)
        // 844 - 78 - 99 = 667 over the foot, so 0.765 of the height (645.66) binds.
        #expect(isApproximatelyEqual(Double(none.groundStart.y), 645.66, tolerance: 0.001))
        #expect(Self.layout(size, .steady, bottomInset: -20) == none)
        #expect(Self.layout(size, .steady, bottomInset: .nan) == none)
        #expect(Self.layout(size, .steady, bottomInset: .infinity) == none)
        // A screen too short for the room: the ground goes no lower than the room allows, and never below the top.
        let tiny = Self.layout(CGSize(width: 320, height: 177), .steady, bottomInset: 0)
        #expect(tiny.groundStart.y == 0)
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

    @Test("Nothing of the highest figure above 0.29 of the height, at the high end of every road, and nothing of the sky's piece above a quarter")
    func headroom() {
        for size in Self.screens {
            for slope in SlopeTier.allCases {
                let layout = Self.layout(size, slope)
                let top = 0.29 * size.height
                // The grown-up's hair at the top of a step: 1.28 of the child's drawn height (`figureHeadroom` 1.29 holds it), at the
                // high end of the figure's range: u = 1 on an uphill, u = 0 on Go's downhill.
                let high: CGFloat = min(layout.groundPoint(at: 0).y, layout.groundPoint(at: 1).y)
                let hair = high - 1.28 * layout.figureHeight
                #expect(hair >= top - 0.01, "\(size) \(slope): hair \(hair) over \(top)")
                for side: CGFloat in [1, -1] {
                    let place = layout.weatherPlace(side: side)
                    for weather in [Weather.clear, .cloudy, .rain] {
                        for piece in WatercolorSky.pieces(weather, in: layout, at: place) {
                            #expect(piece.paintRect.minY >= 0.25 * size.height - 0.01, "\(size) \(weather) \(piece.art)")
                        }
                    }
                }
            }
        }
    }

    /// Since 25 December 2026 (D-UI-26) the line runs on past the road's low end, down to the screen's edge: its lowest point is
    /// there, and still keeps the room.
    @Test("The ground line keeps the bottom 150 pt free at its lowest point, the screen's edge: the left one on an uphill, the right one on Go's downhill")
    func bottomFree() throws {
        for size in Self.screens {
            for slope in SlopeTier.allCases {
                let layout = Self.layout(size, slope)
                #expect(layout.groundLowY <= size.height - 150 + 0.01, "\(size)")
                let left: CGPoint = try #require(layout.groundPolyline.first)
                let right: CGPoint = try #require(layout.groundPolyline.last)
                if slope.degrees < 0 {
                    #expect(layout.groundStart.y < layout.groundEnd.y && layout.groundEnd.y < right.y, "\(size) \(slope)")
                    #expect(right.y == layout.groundLowY, "\(size) \(slope)")
                } else {
                    #expect(layout.groundEnd.y <= layout.groundStart.y && layout.groundStart.y <= left.y, "\(size) \(slope)")
                    #expect(left.y == layout.groundLowY, "\(size) \(slope)")
                }
            }
        }
    }

    @Test("Go's downhill (SceneEngine 3.14.0): the road's low end where the flat road lies, its high end over the start")
    func downhill() {
        for size in Self.screens {
            let down = Self.layout(size, .go)
            let flat = Self.layout(size, .steady)
            // Steady's road is level; the downhill road's right end (u = 1) lies at its height, so the handle's band and the road's
            // room are the same on every tier. The line itself runs on down to the screen's right edge.
            #expect(flat.groundStart.y == flat.groundEnd.y)
            #expect(down.groundEnd.y == flat.groundStart.y && down.groundLowY > flat.groundLowY, "\(size)")
            #expect(down.groundStart.y < down.groundEnd.y, "\(size): it falls to the right")
            // A 6 degree fall needs no shortening: the road keeps its span, and the figure its range on it.
            #expect(down.groundStart.x == flat.groundStart.x && down.groundEnd.x == flat.groundEnd.x, "\(size)")
            #expect(down.groundPoint(at: 0).x == flat.groundPoint(at: 0).x && down.groundPoint(at: 1).x == flat.groundPoint(at: 1).x)
            // The figure starts at the high end and walks down the way it faces.
            #expect(down.groundPoint(at: 0).y < down.groundPoint(at: 1).y)
            #expect(down.slopeDirection.dx > 0 && down.slopeDirection.dy > 0, "down to the right")
            #expect(down.upNormal.dy < 0 && down.upNormal.dx > 0, "the normal leans back, into the sky")
            // The hill's wash begins over the line's high end, at the left edge, as on an uphill at the right one.
            #expect(down.hillTop == max(down.groundY(at: 0) - 24, 0))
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

    /// It stood at 0.364 of the height until 26 December 2026, under a sentence; the words that are left keep clear of it as they did.
    @Test("The sun is 92 pt wide on a 402 pt screen and keeps that share of every one, 0.32 of the height down, under two lines of headline with a line under them")
    func skySize() {
        let bars: [CGFloat] = [59, 20, 47, 59, 62]
        for (size, bar) in zip([CGSize(width: 402, height: 874), CGSize(width: 375, height: 667), CGSize(width: 390, height: 844),
                                CGSize(width: 430, height: 932), CGSize(width: 440, height: 956)], bars) {
            let layout = Self.layout(size, .steady)
            let sun: CGFloat = layout.weatherSize * WatercolorSky.sunWidth
            #expect(isApproximatelyEqual(Double(sun), 92.0 / 402 * Double(size.width), tolerance: 0.001), "\(size): \(sun)")
            #expect(isApproximatelyEqual(Double(layout.weatherCenter.y), 0.32 * Double(size.height), tolerance: 0.001), "\(size)")
            // The header (44) under the status bar, 8 pt, the headline (36 a line), 4 pt and the line under it (17): `SceneTextColumnTests`.
            let words: CGFloat = bar + 2 + 44 + 8 + 2 * 36 + 4 + 17
            #expect(layout.weatherCenter.y - sun / 2 >= words + 3, "\(size): the sun from \(layout.weatherCenter.y - sun / 2), the words to \(words)")
        }
    }

    @Test("The sky's piece is on the half the figure is not in, mirrored about the middle; the child grows with the screen")
    func skySide() {
        let size = CGSize(width: 402, height: 874)
        let layout = Self.layout(size, .steady)
        #expect(layout.weatherPlace(figureAt: 0.1).side == 1)
        #expect(layout.weatherPlace(figureAt: 1).side == -1)
        #expect(isApproximatelyEqual(Double(layout.weatherPlace(side: -1).center.x), 0.21 * 402, tolerance: 0.01))
        let small = Self.layout(CGSize(width: 375, height: 667), .steady)
        let large = Self.layout(CGSize(width: 440, height: 956), .steady)
        #expect(small.figureHeight < layout.figureHeight && layout.figureHeight < large.figureHeight)
    }

    @Test("The framed composition and every widget family are as they were, whatever the bottom inset")
    func framedUnchanged() {
        for canvas in SceneCanvas.allCases {
            let plain = PlaceholderLayout(size: canvas.referenceSize, canvas: canvas, slope: .care)
            let named = PlaceholderLayout(size: canvas.referenceSize, canvas: canvas, slope: .care, composition: .framed)
            let inset = PlaceholderLayout(
                size: canvas.referenceSize, canvas: canvas, slope: .care, composition: .framed, screenBottomInset: 34
            )
            #expect(plain == named)
            #expect(plain == inset)
            #expect(plain.composition == .framed)
        }
        // A widget family asked for the full screen draws as it always did.
        let small = SceneCanvas.systemSmall.referenceSize
        let widget = PlaceholderLayout(size: small, canvas: .systemSmall, slope: .care, composition: .fullScreen, screenBottomInset: 34)
        #expect(widget == PlaceholderLayout(size: small, canvas: .systemSmall, slope: .care))
    }

    @Test("The hill wash begins at the ground's highest point (less 24 pt) on the full screen, and at the top of the canvas everywhere else")
    func hillBand() {
        for size in Self.screens {
            for slope in SlopeTier.allCases {
                let layout = Self.layout(size, slope)
                let highest: CGFloat = min(layout.groundY(at: 0), layout.groundY(at: size.width))
                #expect(abs(layout.hillTop - (highest - 24)) < 0.01)
                #expect(layout.hillTop > size.height / 2 && layout.hillTop < size.height)
            }
        }
        for canvas in SceneCanvas.allCases {
            #expect(PlaceholderLayout(size: canvas.referenceSize, canvas: canvas, slope: .recover).hillTop == 0)
        }
    }

    @Test("The context's full-screen entry sets the composition and the bottom inset, and nothing else")
    func context() {
        let context = SceneRenderContext.appFullScreen()
        #expect(context.composition == .fullScreen && context.canvas == .appScreen && context.layoutInsets == .zero)
        #expect(context.screenBottomInset == 0)
        #expect(SceneRenderContext.appFullScreen(screenBottomInset: 34).screenBottomInset == 34)
        #expect(SceneRenderContext.appScreen().screenBottomInset == 0)
        #expect(SceneRenderContext.appScreen().composition == .framed)
        #expect(SceneRenderContext.widget(.systemSmall).composition == .framed)
    }
}
