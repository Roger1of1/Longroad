import FigureRig
import Foundation
import SceneEngine

/// What the watercolor figure asks its pose source for, once per frame (or once for a still).
struct FigurePoseRequest: Sendable, Equatable {
    /// The picture's parameters: the walk reads posture, body (κ) and spirit (head pitch, foot lift, cadence) from them.
    var parameters: SceneParameters
    /// The ground's screen angle under the figure (degrees, positive = rising the way the figure walks, to the right); 0 where
    /// the family has no ground (the circular widget).
    var slopeDegrees: Double
    /// Seconds on the renderer's clock (`Date.timeIntervalSinceReferenceDate`) while the figure moves; nil asks for the settled
    /// still pose: widgets, Reduce Motion and the onboarding example (spec 10.2, no limb animation outside the app screen).
    var time: TimeInterval?
    /// Actions the figure plays instead of the walk and the drawn pose while it moves (a DEBUG preview, `SceneFigurePreview`),
    /// or nil: the walk and the drawn pose, as before (and the product's trigger table, `FigurePoseSources.triggers`, once
    /// Roger turns it on).
    var actions: FigureActions? = nil
    /// Whether a focus session runs (the layer has a focus timer): where the trigger table's `focusEnded` cue comes from.
    var focusActive: Bool = false
}

/// What a figure plays instead of the walk and the drawn pose (`RigPoseSource` keeps a `FigureActionStage` for it).
struct FigureActions: Sendable, Hashable {
    var program: FigureActionStage.Program
    /// Seconds after the actions start at which the figure stops (a still for screenshots), or nil.
    var freezeAt: Double?
}

/// Where the watercolor figure's pose comes from (D-UI-13, the parts lab): the code skeleton (`RigPoseSource`, over `FigureRig`)
/// for walking, the PSD's own drawn pose (`RestPoseProvider`) for what it does not walk yet. A pose is in figure space, art
/// units (PSD pixels), with the origin at
/// the ground point under the figure and the ground through it tilted by the request's slope (`FigurePose`); the renderer only
/// scales it and puts that origin on the scene's ground line (`FigurePlacement`).
///
/// A still (`time` nil) is a function of the request alone. A moving pose also follows from the frames asked before (the
/// skeleton integrates its springs as time moves forward), so the app screen asks every frame and a widget once.
protocol FigurePoseSource: Sendable {
    func pose(for request: FigurePoseRequest) -> FigurePose
}

/// The pose source every watercolor figure draws with: the skeleton's walk (28 October 2026), the drawn pose for the rest.
enum FigurePoseSources {
    static let current: any FigurePoseSource = RigPoseSource(triggers: triggers)

    /// When the figure plays actions in the product: nil, none, until Roger decides (the figure-animation handoff, open
    /// question 2, and its "Triggers" section with the recommended table). This is the one place that turns them on: set it to
    /// `.recommended` (or the table he approves), and `RigPoseSource` plays the table on Home's standing figure (idle picks
    /// instead of the drawn stand; a stretch when a focus session ends; a head scratch after a long seated stretch). Widgets
    /// and Reduce Motion keep their stills either way.
    static let triggers: FigureActionTriggers? = nil
}

/// The illustrator's own picture: every part at its box in the PSD, one strip covering the whole part, in the PSD's layer order,
/// with the PSD's ground point under the figure (midway between the soles, `FigurePartArt.groundX`/`groundY`) as the origin. It
/// ignores the request: the drawn pose has one stride and stands as drawn on any slope, as the five-piece figure did.
/// `RigPoseSource` draws it for every posture but walking.
struct RestPoseProvider: FigurePoseSource {

    func pose(for request: FigurePoseRequest) -> FigurePose {
        Self.pose
    }

    static let pose = FigurePose(parts: FigurePartArt.layerOrder.map { Self.part($0) })

    /// One part as drawn: its whole box, moved from the PSD's canvas to figure space.
    static func part(_ part: FigurePart) -> PartPose {
        let box: RigRect = FigurePartArt.entry(part).box
        let strip = StripPose(
            source: RigRect(x: 0, y: 0, width: box.width, height: box.height),
            transform: RigAffine(a: 1, b: 0, c: 0, d: 1, tx: box.x - FigurePartArt.groundX, ty: box.y - FigurePartArt.groundY)
        )
        return PartPose(part: part, strips: [strip])
    }
}
