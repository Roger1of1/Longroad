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
    /// When the focus session shown last ended, on the same clock (`SceneRenderContext.focusEnd`); nil while one runs or when
    /// none has ended. A moving walk stretches from that moment, then walks on (`RigPoseSource`); a still ignores it. The trigger
    /// table's `focusEnded` cue (`FigurePoseSources.triggers`, off) reads it too.
    var focusEnd: TimeInterval? = nil
    /// Actions the figure plays instead of the walk and the drawn pose while it moves (a DEBUG preview, `SceneFigurePreview`),
    /// or nil: the walk and the drawn pose, as before (and the product's trigger table, `FigurePoseSources.triggers`, once
    /// Roger turns it on).
    var actions: FigureActions? = nil
    /// Whether this moving request follows a frame that the clock held on screen until now. The clock stops while nothing moves
    /// (`SceneAnimationHold`), so it asked for no frames in between. The pose source then counts the pose drawn last as shown
    /// until this request, as though frames had come every 1/30 s: a posture change blends from it.
    var resumesHold: Bool = false
}

/// What a figure plays instead of the walk and the drawn pose (`RigPoseSource` keeps a `FigureActionStage` for it).
struct FigureActions: Sendable, Hashable {
    var program: FigureActionStage.Program
    /// Seconds after the actions start at which the figure stops (a still for screenshots), or nil.
    var freezeAt: Double?
}

/// Where the watercolor figure's pose comes from (D-UI-13, the parts lab): the code skeleton (`RigPoseSource`, over `FigureRig`)
/// for walking, the PSD's own drawn pose (`RestPoseProvider`) for what it does not walk yet. A pose is in figure space, art
/// units (PSD pixels), with the origin at the ground point under the hip and the ground through it tilted by the request's slope
/// (`FigurePose`; `FigureOrigin` holds the rule, the same for every source, so a posture change keeps the hip over the ground
/// point); the renderer only scales it and puts that origin on the scene's ground line (`FigurePlacement`).
///
/// A still (`time` nil) is a function of the request alone. A moving pose also follows from the frames asked before (the
/// skeleton integrates its springs as time moves forward), so the app screen asks every frame and a widget once. The stretch at
/// a focus session's end is the exception that holds strictly: its frames are a function of the request (the session's end
/// included), whatever was asked before. Actions (`FigureActions`: a DEBUG preview, or the trigger table once it is on) play on
/// a `FigureActionStage` whose decisions fall on a fixed grid, so their pose at a time does not depend on how often frames
/// were asked for either.
protocol FigurePoseSource: Sendable {
    func pose(for request: FigurePoseRequest) -> FigurePose

    /// Whether the pose just drawn for `request` (a moving request, asked for with `pose(for:)` first) is the pose at every later
    /// time while the request stays the same apart from its time. If so, the clock may stop asking until the request changes
    /// (`SceneAnimationHold`). The default is false: the clock asks every frame.
    func isSettled(_ request: FigurePoseRequest) -> Bool
}

extension FigurePoseSource {
    func isSettled(_ request: FigurePoseRequest) -> Bool { false }
}

/// The pose source every watercolor figure draws with: the skeleton's walk (28 October 2026), the drawn pose for the rest.
enum FigurePoseSources {
    static let current: any FigurePoseSource = RigPoseSource(triggers: triggers)

    /// When the figure plays actions in the product: nil, none, until Roger decides (the figure-animation handoff, open
    /// question 2, and its "Triggers" section with the recommended table). This is the one place that turns them on: set it to
    /// `.recommended` (or the table he approves), and `RigPoseSource` plays the table on Home's standing figure (idle picks
    /// instead of the drawn stand; a stretch when a session ends while it stands, as the walk already stretches; a head scratch
    /// after a long seated stretch). Widgets and Reduce Motion keep their stills either way.
    static let triggers: FigureActionTriggers? = nil
}

/// The illustrator's own picture: every part at its box in the PSD, one strip covering the whole part, in the PSD's layer order.
/// `RigPoseSource` draws it for every posture but walking.
///
/// Its origin is the walk's (`FigureOrigin`): the ground point under the drawn hip, so a posture change keeps the hip over the
/// scene's ground point. The drawn soles stand on the line through the point midway between their lowest ink
/// (`FigurePartArt.groundX`/`groundY`), tilted by the request's slope: the drawn pose has one stride and cannot follow a slope, so
/// that line keeps it balanced between its soles on any slope, as the five-piece figure stood. Of the request it reads only the
/// slope (clamped as the walk's, `RigPoseSource.slopeDegrees(for:)`).
///
/// What a posture change still moves is the pose itself, against the walk's still (measured 30 October 2026; Home draws about
/// 0.095 pt per PSD px): the drawn hip stands 16–48 px lower, its legs spread wider than the walk's contact pose (18 px for the
/// young body on level ground, 48 for the old body's short stride); the drawn spine leans 13° from hip to neck where the walk's
/// leans 1–16° with body and slope; and the drawn soles lie 11 px either side of their line (the far foot drawn in
/// perspective). Smoothing that is a transition's work (the clip player, the figure-animation handoff), not the origin's.
struct RestPoseProvider: FigurePoseSource {

    func pose(for request: FigurePoseRequest) -> FigurePose {
        Self.pose(slopeDegrees: RigPoseSource.slopeDegrees(for: request))
    }

    /// The drawn pose on level ground.
    static let pose: FigurePose = pose(slopeDegrees: 0)

    /// The drawn pose standing on a ground of `slopeDegrees`.
    static func pose(slopeDegrees: Double) -> FigurePose {
        let map: RigAffine = Self.map(slopeDegrees: slopeDegrees)
        return FigurePose(parts: FigurePartArt.layerOrder.map { Self.part($0, map: map) })
    }

    /// The PSD's canvas to figure space: a move putting the origin under the drawn hip, on the soles' line (`FigureOrigin`).
    static func map(slopeDegrees: Double) -> RigAffine {
        let ground = FigureJoints.Point(x: FigurePartArt.groundX, y: FigurePartArt.groundY)
        return FigureOrigin.drawnMap(ground: ground, slopeDegrees: slopeDegrees)
    }

    /// One part as drawn: its whole box, moved from the PSD's canvas to figure space by `map`.
    static func part(_ part: FigurePart, map: RigAffine) -> PartPose {
        let box: RigRect = FigurePartArt.entry(part).box
        let strip = StripPose(
            source: RigRect(x: 0, y: 0, width: box.width, height: box.height),
            transform: RigAffine(a: 1, b: 0, c: 0, d: 1, tx: box.x + map.tx, ty: box.y + map.ty)
        )
        return PartPose(part: part, strips: [strip])
    }
}
