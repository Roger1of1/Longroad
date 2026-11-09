import FigureRig
import Foundation
import SceneEngine

/// What the watercolor figure takes from the parameters besides its pose (pure mapping, asserted by the tests). The pose itself
/// (the walk, its bob and arm swing, κ's lean, spirit's head pitch, foot lift and cadence, the other postures) is the pose
/// source's (`RigPoseSource`): the skeleton walks with them (`FigurePoseRequest.parameters`), and the drawn pose stands for the
/// postures it does not walk yet (D-UI-13: only the walking pose is painted).
///
/// | Parameter | Watercolor figure |
/// |---|---|
/// | posture reading | a book in the far hand, where the manifest draws reading (not the bundled one since 9 November 2026) |
/// | opacity | the whole figure (a sketch fades instead) |
/// | sketch | colourless, the lower half faded, as the placeholder's sketch |
///
/// σ (stride), ρ (backpack) and the cane have no carrier: the painting is the young figure, with no backpack (D-UI-13). Roger,
/// 24 October 2026: the cane belongs to an older figure the illustrator will paint, and the body tiers will choose between
/// painted figures by age; until then every tier draws this one.
struct WatercolorFigureStyle: Sendable, Equatable {
    let holdsBook: Bool
    let isSketch: Bool
    /// The whole figure's opacity.
    let layerOpacity: Double

    /// `postures`: what each posture plays (the bundled manifest). The book belongs to the drawn reading pose, whose far hand
    /// holds it up; reading played by clips (since 9 November 2026: the standing breath, the far hand hanging behind the near
    /// arm, the picks swinging it) holds none until a reading clip raises it.
    init(parameters: SceneParameters, postures: FigurePostures = .bundled) {
        holdsBook = parameters.posture == .reading && postures.plan(Posture.reading.rawValue) == .drawn
        isSketch = parameters.sketch.contains(.figureSketch)
        layerOpacity = isSketch ? SceneTheme.Placeholder.sketchFigureOpacity : Self.unit(parameters.figureOpacity)
    }

    private static func unit(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return min(max(value, 0), 1)
    }
}
