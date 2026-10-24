import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The watercolor figure (D-UI-13): body, spirit, posture, sketch and opacity each change the drawing in a way that can be
/// told apart, with the one painted pose.
@Suite("Watercolor figure")
struct WatercolorFigureStyleTests {

    private static func style(
        posture: Posture = .walking,
        bodyTier: Int = 2,
        slope: SlopeTier = .gentle,
        sketch: SketchFlags = [],
        figureOpacity: Double = 1,
        phase: Double = 0,
        animates: Bool = false
    ) -> WatercolorFigureStyle {
        WatercolorFigureStyle(
            parameters: SceneSamples.parameters(
                slope: slope, bodyTier: bodyTier, posture: posture, keyframePhase: phase, sketch: sketch, figureOpacity: figureOpacity
            ),
            animatesLimbs: animates
        )
    }

    @Test("Spine curvature bends the upper body forward, more for an older body tier; only the oldest carries a cane")
    func bodyTiers() {
        let tiers: [WatercolorFigureStyle] = (0...4).map { Self.style(bodyTier: $0) }
        for (younger, older) in zip(tiers, tiers.dropFirst()) {
            #expect(younger.spineDegrees <= older.spineDegrees)
        }
        #expect(tiers[0].spineDegrees < tiers[4].spineDegrees)
        #expect(tiers.map(\.showsCane) == [false, false, false, false, true])
    }

    @Test("Spirit turns the head: up on a flat Go day, down on a steep Recover day")
    func spiritTurnsTheHead() {
        let go = Self.style(slope: .flat)
        let recover = Self.style(slope: .steep)
        #expect(go.headDegrees < 0, "chin up")
        #expect(recover.headDegrees > 0, "chin down")
    }

    @Test("Postures: running leans further, resting slumps, reading bows the head over a book")
    func postures() {
        let walking = Self.style(posture: .walking)
        #expect(Self.style(posture: .running).spineDegrees > walking.spineDegrees)
        #expect(Self.style(posture: .resting).spineDegrees > walking.spineDegrees)
        let reading = Self.style(posture: .reading)
        #expect(reading.holdsBook)
        #expect(reading.headDegrees > walking.headDegrees)
        #expect(!walking.holdsBook)
    }

    @Test("Still unless the renderer animates: the walk bobs and the scarf swings; standing breathes instead")
    func motion() {
        let still = Self.style(phase: 0.25, animates: false)
        #expect(still.bobOffset == 0 && still.breathScale == 1 && still.scarfDegrees == 0)
        let walking = Self.style(phase: 0.25, animates: true)
        #expect(walking.bobOffset < 0)
        #expect(walking.scarfDegrees > 0)
        let standing = Self.style(posture: .standing, phase: 0.25, animates: true)
        #expect(standing.bobOffset == 0)
        #expect(standing.breathScale > 1)
    }

    @Test("A sketch fades to the placeholder's sketch opacity; otherwise the parameters' opacity")
    func sketchAndOpacity() {
        let sketch = Self.style(sketch: .figureSketch, figureOpacity: 0.8)
        #expect(sketch.isSketch)
        #expect(sketch.layerOpacity == SceneTheme.Placeholder.sketchFigureOpacity)
        #expect(Self.style(figureOpacity: 0.8).layerOpacity == 0.8)
    }
}

/// The art's geometry and files: every pivot inside the figure's frame, the feet on its bottom edge, every file in the package.
@Suite("Watercolor art")
@MainActor
struct WatercolorArtTests {

    @Test("Pivots and the feet lie inside the figure's frame; the feet are on its bottom edge")
    func geometry() {
        let frame = CGRect(origin: .zero, size: WatercolorArt.figurePixels)
        for point in [WatercolorArt.feet, WatercolorArt.hip, WatercolorArt.neck, WatercolorArt.scarfKnot, WatercolorArt.forwardHand] {
            #expect(frame.contains(point), "\(point)")
        }
        #expect(WatercolorArt.feet.y > frame.height * 0.95)
        #expect(WatercolorArt.neck.y < WatercolorArt.hip.y && WatercolorArt.hip.y < WatercolorArt.feet.y)
    }

    @Test("Every piece of art is in the package and decodes; every figure piece has the frame's size")
    func artLoads() throws {
        for name in WatercolorArt.allArtNames {
            let image = try #require(WatercolorArt.image(name), "\(name)")
            if name.hasPrefix("figure-") {
                #expect(CGFloat(image.width) == WatercolorArt.figurePixels.width, "\(name)")
                #expect(CGFloat(image.height) == WatercolorArt.figurePixels.height, "\(name)")
            }
        }
        for name in ["sky-clear", "sky-cloudy", "sky-rain", "hill", "sun", "cloud", "rain"] {
            #expect(WatercolorArt.image(name, dark: true) != nil, "\(name) dark")
        }
    }

    @Test("Turning a point about a pivot: a quarter turn clockwise on screen")
    func rotation() {
        let turned = WatercolorFigure.rotated(CGPoint(x: 10, y: 0), about: .zero, degrees: 90)
        #expect(abs(turned.x) < 1e-9 && abs(turned.y - 10) < 1e-9)
    }
}
