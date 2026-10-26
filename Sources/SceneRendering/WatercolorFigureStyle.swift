import CoreGraphics
import Foundation
import SceneEngine

/// How the watercolor figure carries the parameters (pure mapping, asserted by the tests). Only the walking pose is painted
/// (D-UI-13), so the axes act on its pieces:
///
/// | Parameter | Watercolor figure |
/// |---|---|
/// | κ spine curvature | the upper body bends forward at the hip, κ × 40° × 0.5 (as the placeholder leaned) |
/// | head pitch (spirit) | the head turns about the neck: up for Go, down for Recover |
/// | posture | running leans further, resting slumps, reading bows the head over a book; standing and resting do not bob |
/// | foot lift (spirit) | the walk's bob, app screen only |
/// | opacity | the whole figure (a sketch fades instead) |
/// | sketch | colourless, the lower half faded, as the placeholder's sketch |
///
/// σ (stride), ρ (backpack) and the cane have no carrier: the painting is the young figure, with one stride and no backpack
/// (D-UI-13). Roger, 24 October 2026: the cane belongs to an older figure the illustrator will paint, and the body tiers
/// will choose between painted figures by age; until then every tier draws this one and κ alone carries the body axis.
struct WatercolorFigureStyle: Sendable, Equatable {
    /// Forward bend of everything above the legs at the hip (degrees, positive = forward, clockwise for a figure facing right).
    let spineDegrees: Double
    /// Turn of the head about the neck (degrees, positive = chin down).
    let headDegrees: Double
    /// Swing of the scarf's end about its knot (degrees; 0 when not animating).
    let scarfDegrees: Double
    let holdsBook: Bool
    let isSketch: Bool
    /// The whole figure's opacity.
    let layerOpacity: Double
    /// Bob (× the figure's height, negative = up) and breath scale; 0 and 1 when not animating.
    let bobOffset: CGFloat
    let breathScale: CGFloat

    /// `limbPhase`: the renderer's own phase (`LimbClock`; the screen's `keyframePhase` is always 0, ruling R-P6-6); nil takes
    /// the parameters' phase (previews and tests). Nothing moves when `animatesLimbs` is false (widgets, Reduce Motion).
    init(parameters: SceneParameters, animatesLimbs: Bool, limbPhase: Double? = nil) {
        typealias Metrics = SceneTheme.Placeholder
        let posture = parameters.posture
        let strides = posture == .walking || posture == .running
        let footLift = Self.unit(parameters.spirit.footLift)

        var spine = Self.unit(parameters.body.spineCurvature) * SceneConstants.Scene.Body.spineMaxDegrees * Metrics.leanPerSpineDegree
        var head = -parameters.spirit.headPitchDegrees
        switch posture {
        case .running: spine += WatercolorArt.runningLean
        case .resting: spine += WatercolorArt.restingLean
        case .reading: head += WatercolorArt.readingHeadBow
        case .walking, .standing: break
        }
        spineDegrees = spine.isFinite ? spine : 0
        headDegrees = head.isFinite ? head : 0
        holdsBook = posture == .reading
        isSketch = parameters.sketch.contains(.figureSketch)
        layerOpacity = isSketch ? Metrics.sketchFigureOpacity : Self.unit(parameters.figureOpacity)

        let wave = sin(2 * .pi * (limbPhase ?? parameters.keyframePhase))
        if animatesLimbs && wave.isFinite {
            bobOffset = strides ? CGFloat(-abs(wave) * Metrics.bobAmplitude * footLift) : 0
            breathScale = strides ? 1 : CGFloat(1 + Metrics.breathAmplitude * wave)
            scarfDegrees = WatercolorArt.scarfSwing * wave
        } else {
            bobOffset = 0
            breathScale = 1
            scarfDegrees = 0
        }
    }

    private static func unit(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return min(max(value, 0), 1)
    }
}
