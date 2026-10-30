import CoreGraphics
import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// When the app screen's figure holds still for being scrolled out of sight (D-UI-16, `SceneAnimationClock`): where it can draw
/// against where the scroll view shows its content.
@Suite("Scene viewport")
struct SceneViewportTests {

    /// A scroll view's visible part in a figure layer's coordinates: Home scrolled 500 pt down.
    private static let viewport = CGRect(x: -8, y: 500, width: 402, height: 700)

    @Test("Any overlap is in sight; wholly outside, or only touching an edge, is not")
    func overlap() {
        let cases: [(CGRect, Bool, String)] = [
            (CGRect(x: 20, y: 600, width: 100, height: 100), true, "inside"),
            (CGRect(x: 20, y: 401, width: 100, height: 100), true, "a 1 pt sliver at the top"),
            (CGRect(x: 20, y: 1199, width: 100, height: 100), true, "a 1 pt sliver at the bottom"),
            (CGRect(x: 20, y: 300, width: 100, height: 150), false, "wholly above"),
            (CGRect(x: 20, y: 400, width: 100, height: 100), false, "touching the top edge"),
            (CGRect(x: 20, y: 1200, width: 100, height: 100), false, "touching the bottom edge"),
            (CGRect(x: 394, y: 600, width: 100, height: 100), false, "beside it"),
        ]
        for (reach, expected, label) in cases {
            #expect(SceneViewport.shows(reach, in: Self.viewport) == expected, "\(label)")
        }
    }

    @Test("Outside a scroll view, or before anything is laid out, the figure walks; an empty viewport shows nothing")
    func unjudged() {
        #expect(SceneViewport.shows(CGRect(x: 0, y: -5000, width: 10, height: 10), in: nil))
        #expect(SceneViewport.shows(.zero, in: Self.viewport))
        #expect(!SceneViewport.shows(CGRect(x: 0, y: 0, width: 10, height: 10), in: CGRect(x: 0, y: 5, width: 402, height: 0)))
    }

    @Test("The viewport takes in the strip between the window's top and the scroll view's, and is never smaller than the bounds")
    func windowTop() {
        // The window's top 62 pt above the scroll view's (the status bar over Home): the strip counts.
        let stretched: CGRect? = SceneViewport.viewport(scrollBounds: Self.viewport, windowTop: 438)
        #expect(stretched == CGRect(x: -8, y: 438, width: 402, height: 762))
        // Bounds that already reach the window's top stay as they are.
        #expect(SceneViewport.viewport(scrollBounds: Self.viewport, windowTop: 500) == Self.viewport)
        #expect(SceneViewport.viewport(scrollBounds: Self.viewport, windowTop: 560) == Self.viewport)
        #expect(SceneViewport.viewport(scrollBounds: nil, windowTop: 0) == nil)
        // A figure seen under the status bar walks on.
        let underStatusBar = CGRect(x: 20, y: 380, width: 100, height: 80)
        #expect(!SceneViewport.shows(underStatusBar, in: Self.viewport))
        #expect(SceneViewport.shows(underStatusBar, in: stretched))
    }

    @Test("The enclosing rectangle holds every rectangle and no more")
    func enclosing() {
        let first = CGRect(x: 10, y: 20, width: 30, height: 40)
        let second = CGRect(x: -5, y: 50, width: 10, height: 100)
        #expect(SceneViewport.enclosing([]) == .zero)
        #expect(SceneViewport.enclosing([first]) == first)
        #expect(SceneViewport.enclosing([first, second]) == CGRect(x: -5, y: 20, width: 45, height: 130))
    }

    @Test("The figure's reach holds its canvas wherever a walking segment takes it along the line, and only its canvas standing")
    func figureReach() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let travel = SceneFocusTimer.Travel(interval: start...start.addingTimeInterval(600), from: 0.2, to: 0.8)
        for slope in SlopeTier.allCases {
            let layout = PlaceholderLayout(size: CGSize(width: 386, height: 428), canvas: .appScreen, slope: slope)
            let reach: CGRect = layout.figureReach(at: 0.2, travel: travel)
            for step in 0...12 {
                let canvas: CGRect = FigurePlacement.scene(layout, at: 0.2 + 0.05 * Double(step)).rect(WatercolorArt.figureCanvas)
                #expect(Self.holds(reach, canvas), "\(slope) step \(step)")
            }
            let standing: CGRect = FigurePlacement.scene(layout, at: 0.5).rect(WatercolorArt.figureCanvas)
            #expect(layout.figureReach(at: 0.5, travel: nil) == standing, "\(slope)")
        }
    }

    private static func holds(_ outer: CGRect, _ inner: CGRect) -> Bool {
        let tolerance: CGFloat = 1e-9
        return outer.minX <= inner.minX + tolerance && outer.minY <= inner.minY + tolerance
            && inner.maxX <= outer.maxX + tolerance && inner.maxY <= outer.maxY + tolerance
    }
}
