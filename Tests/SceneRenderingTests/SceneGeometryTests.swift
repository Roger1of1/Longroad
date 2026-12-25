import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// What a host reads to set words beside the picture (`SceneGeometry`): the same places the renderer draws from.
@Suite("Scene geometry")
struct SceneGeometryTests {

    private static func parameters(slope: SlopeTier = .steady, position: Double = 0.4, weather: Weather? = .clear) -> SceneParameters {
        SceneParameters(
            slopeTier: slope, position: position, projectedPosition: nil, weather: weather, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .standing, keyframePhase: 0, sketch: [],
            figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
    }

    private static let size = CGSize(width: 402, height: 874)

    /// `outer` holds `inner` (to a hundredth of a point).
    private static func holds(_ outer: CGRect, _ inner: CGRect) -> Bool {
        outer.minX <= inner.minX + 0.01 && outer.minY <= inner.minY + 0.01 && outer.maxX >= inner.maxX - 0.01 && outer.maxY >= inner.maxY - 0.01
    }

    @Test("The figure's feet, the road's ends, the ground line's height and the sky's piece match the layout the renderer draws from")
    func matchesLayout() {
        for slope in SlopeTier.allCases {
            for position in [0.0, 0.3, 0.5, 0.62, 1.0] {
                let parameters = Self.parameters(slope: slope, position: position)
                let context = SceneRenderContext.appFullScreen()
                let geometry = SceneGeometry(size: Self.size, parameters: parameters, context: context)
                let layout = PlaceholderLayout(size: Self.size, canvas: .appScreen, slope: slope, composition: .fullScreen)
                #expect(geometry.figureGround == layout.groundPoint(at: position))
                #expect(geometry.groundStart == layout.groundStart && geometry.groundEnd == layout.groundEnd)
                for x in [0, 201, 402] as [CGFloat] {
                    #expect(geometry.groundY(at: x) == layout.groundY(at: x), "\(slope) x = \(x)")
                }
                #expect(geometry.skyCenter == layout.weatherPlace(figureAt: position).center)
                #expect(geometry.figureHeight == layout.figureHeight)
                #expect(geometry.composition == .fullScreen)
                #expect(isApproximatelyEqual(geometry.slopeDegrees, slope.degrees, tolerance: 1e-9))
            }
        }
        // The angle is the one drawn: flatter in the flat Lock Screen picture (25 December 2026, D-UI-26).
        let flat = SceneGeometry(
            size: SceneCanvas.accessoryRectangular.referenceSize, parameters: Self.parameters(slope: .recover),
            context: .widget(.accessoryRectangular)
        )
        #expect(isApproximatelyEqual(flat.slopeDegrees, 9.9, tolerance: 1e-9))
    }

    @Test("The sky's piece is on the side the figure is not on, and its rect holds every part of it")
    func skyRect() {
        let left = SceneGeometry(size: Self.size, parameters: Self.parameters(position: 0.2), context: .appFullScreen())
        let right = SceneGeometry(size: Self.size, parameters: Self.parameters(position: 0.9), context: .appFullScreen())
        #expect(left.skyIsTrailing && left.skyCenter.x > 201)
        #expect(!right.skyIsTrailing && right.skyCenter.x < 201)
        for weather in [Weather.clear, .cloudy, .rain] {
            let geometry = SceneGeometry(size: Self.size, parameters: Self.parameters(weather: weather), context: .appFullScreen())
            let layout = PlaceholderLayout(size: Self.size, canvas: .appScreen, slope: .steady, composition: .fullScreen)
            for piece in WatercolorSky.pieces(weather, in: layout, at: layout.weatherPlace(figureAt: 0.4)) {
                #expect(Self.holds(geometry.skyRect, piece.paintRect))
            }
            #expect(geometry.skyRect.insetBy(dx: -0.01, dy: -0.01).contains(geometry.skyCenter))
            #expect(geometry.skyRect.minY >= 0.29 * 874 - 0.01)
        }
        let empty = SceneGeometry(size: Self.size, parameters: Self.parameters(weather: nil), context: .appFullScreen())
        #expect(empty.skyRect == .zero)
    }

    @Test("A taller body is drawn taller; the figure's rect stands on its feet")
    func bodies() {
        let child = SceneGeometry(size: Self.size, parameters: Self.parameters(), context: .appFullScreen())
        let grownUp = SceneGeometry(size: Self.size, parameters: Self.parameters(), context: .appFullScreen(), figureHeightRatio: 1.189)
        #expect(isApproximatelyEqual(Double(grownUp.figureHeight / child.figureHeight), 1.189, tolerance: 1e-9))
        #expect(child.figureRect.maxY == child.figureGround.y && child.figureRect.midX == child.figureGround.x)
        #expect(child.figureHead.y == child.figureRect.minY)
        let junk = SceneGeometry(size: Self.size, parameters: Self.parameters(), context: .appFullScreen(), figureHeightRatio: .nan)
        #expect(junk.figureHeight == child.figureHeight)
    }

    @Test("The framed composition reads the same way, and `groundPoint(at:)` clamps")
    func framed() {
        let context = SceneRenderContext.appScreen()
        let geometry = SceneGeometry(size: SceneCanvas.appScreen.referenceSize, parameters: Self.parameters(), context: context)
        #expect(geometry.composition == .framed)
        #expect(geometry.groundPoint(at: -3) == geometry.groundStart && geometry.groundPoint(at: 7) == geometry.groundEnd)
    }

    @Test("The sun's drop at dusk is the art's")
    func sunDrop() {
        #expect(SceneGeometry.sunDrop == 0.35)
    }
}
