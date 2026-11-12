import FigureRig
import Foundation
import SceneEngine

/// What the watercolor figure takes from the parameters besides its pose (pure mapping, asserted by the tests). The pose itself
/// (the walk, its bob and arm swing, κ's lean and σ's stride, spirit's head pitch, foot lift and cadence, the other postures) is
/// the pose source's (`RigPoseSource`): the skeleton moves with them (`FigurePoseRequest.parameters`) in every posture the
/// postures manifest plays (the walk, the run, the standing breath, the ground seat).
///
/// | Parameter | Watercolor figure |
/// |---|---|
/// | posture reading | a book in the far hand, where reading holds one (`FigurePostures.readingHoldsBook`: seated on the ground, the bundled manifest's since 10 November 2026, or drawn; not where it stands and breathes) |
/// | opacity | the whole figure (a sketch fades instead) |
/// | sketch | colourless, the lower half faded, as the placeholder's sketch |
///
/// ρ (backpack) and the body tiers' cane have no carrier: no painted figure carries a backpack (D-UI-13). Roger, 24 October
/// 2026: the cane belongs to an older figure the illustrator paints; since 11 November 2026 the day's age, not the body tiers,
/// chooses the painted figure (`SceneFigureBody`), and the older man holds his own cane.
struct WatercolorFigureStyle: Sendable, Equatable {
    let holdsBook: Bool
    let isSketch: Bool
    /// The whole figure's opacity.
    let layerOpacity: Double

    /// `postures`: what each posture plays (the bundled manifest). The book is drawn only while the posture is reading, and only
    /// where reading holds one (`FigurePostures.readingHoldsBook`): the bundled manifest's reading sits on the ground and
    /// brings it up at the far hand (`read_ground_idle`); the drawn reading pose holds it up too. Reading that stands and
    /// breathes (Release's for a day, 9 November 2026: the far hand hanging behind the near arm, the picks swinging it) holds
    /// none.
    init(parameters: SceneParameters, postures: FigurePostures = .bundled) {
        holdsBook = parameters.posture == .reading && postures.readingHoldsBook()
        isSketch = parameters.sketch.contains(.figureSketch)
        layerOpacity = isSketch ? SceneTheme.Placeholder.sketchFigureOpacity : Self.unit(parameters.figureOpacity)
    }

    private static func unit(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return min(max(value, 0), 1)
    }
}
