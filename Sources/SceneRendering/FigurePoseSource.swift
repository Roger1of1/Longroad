import FigureRig
import Foundation
import SceneEngine
import Synchronization

/// What the watercolor figure asks its pose source for, once per frame (or once for a still).
struct FigurePoseRequest: Sendable, Equatable {
    /// The picture's parameters: the walk reads posture, body (κ) and spirit (head pitch, foot lift, cadence) from them.
    var parameters: SceneParameters
    /// The ground's screen angle under the figure (degrees, positive = rising the way the figure walks, to the right; negative = a
    /// downhill, Go's since SceneEngine 3.14.0); 0 where the family has no ground (the circular widget).
    var slopeDegrees: Double
    /// Seconds on the renderer's clock (`Date.timeIntervalSinceReferenceDate`) while the figure moves; nil asks for the settled
    /// still pose: widgets, Reduce Motion and the onboarding example (spec 10.2, no limb animation outside the app screen).
    var time: TimeInterval?
    /// When the focus session shown last ended, on the same clock (`SceneRenderContext.focusEnd`); nil while one runs or when
    /// none has ended. A moving walk stretches from that moment, then walks on (`RigPoseSource`); a still ignores it. The trigger
    /// tables' `focusEnded` cue (`FigurePoseSources.packs`, a standing figure's) reads it too.
    var focusEnd: TimeInterval? = nil
    /// Whether a focus session's walking segment moves the figure along the road at this frame (`SceneFocusTimer.Travel`,
    /// `FigureHold.travels`): its position is linear in time, so the walk never stops while it moves (a stop would slide; the
    /// action pruning's decision 4). Set by the moving frames of `WatercolorFigureLayer` and `FigureMetalScene`; a still ignores it.
    var travels: Bool = false
    /// Actions the figure plays instead of its posture while it moves (a DEBUG preview, `SceneFigurePreview`), or nil: the
    /// posture as the manifest says (the walk, the drawn pose, or a posture's clips; the standing figure's with the trigger table).
    var actions: FigureActions? = nil
    /// DEBUG: seconds after a posture's clips start at which they stop (`SceneFigurePreview.postures(freezeAt:)`, the launch
    /// argument `-DVFigureAt` alone: the UI tests' screenshots), or nil: they play on. Only the app's DEBUG code sets it.
    var postureFreezeAt: Double? = nil
    /// Whether this moving request follows a frame that the clock held on screen until now. The clock stops while nothing moves
    /// (`SceneAnimationHold`), so it asked for no frames in between. The pose source then counts the pose drawn last as shown
    /// until this request, as though frames had come every 1/30 s: a posture change blends from it.
    var resumesHold: Bool = false
    /// The picture this moving frame is drawn in (`sceneFigurePicture`), whose own posture state the pose source keeps; nil: the
    /// one state shared by every picture without one. A still ignores it.
    var picture: FigurePicture? = nil
}

/// Which picture a moving figure is drawn in (the environment's `sceneFigurePicture`; 8 November 2026, the integration review's
/// F11). The pose source keeps each picture's own moving state (`RigPoseSource`: the posture it showed last, a posture change
/// under way, its posture's stage, its walks and stretches), so two moving pictures at once (two windows on an iPad, a sheet over
/// Home, a future screen) do not take each other's postures for changes: no blend between two pictures, no blend that never ends,
/// no hold lost. Home sets one for its picture, open or locked, from a state that outlives the picture's own identity (which
/// changes with every snapshot and session); without one (tests, previews, the widget's stills) a picture shares the one state
/// every picture shared before.
public struct FigurePicture: Hashable, Sendable {
    let id: UUID

    public init() {
        id = UUID()
    }
}

/// What a figure plays on a `FigureActionStage` (`RigPoseSource` keeps one for it): a DEBUG preview instead of the posture, or a
/// posture's own clips (`FigureActionStage.Program.posture`).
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
/// included), whatever was asked before. Actions (`FigureActions`: a DEBUG preview, or a posture's clips with the standing
/// figure's trigger table) play on a `FigureActionStage` whose decisions fall on a fixed grid, so their pose at a time does not
/// depend on how often frames were asked for either.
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

/// The pose source every watercolor figure draws with: the skeleton's walk (28 October 2026) and run (9 November 2026), the
/// postures manifest's clips for standing (4 November 2026) and for resting and reading on the ground (9 November 2026), the
/// drawn pose for a posture the manifest draws (none in the bundled manifest since 9 November 2026).
enum FigurePoseSources {
    static let current: any FigurePoseSource = RigPoseSource(packs: packs)

    /// The pose source of `body`: `current` for the reference; another body's own `RigPoseSource` (the same packs: the cell
    /// follows the body drawn, `FigurePackCell.age(body:level:)`), made once per body and kept, so its walks and stages live on
    /// from frame to frame. Home's picture and the widgets ask for the day's body (`SceneFigureBody.resolved(family:level:)`).
    static func source(for body: FigureBody) -> any FigurePoseSource {
        guard !body.isReference else { return current }
        return bodySources.withLock { sources -> RigPoseSource in
            if let known = sources.first(where: { $0.body === body }) { return known }
            let made = RigPoseSource(packs: packs, body: body)
            sources.append(made)
            return made
        }
    }

    /// Whether the moving figure of `parameters`, drawn as `body`, stops now and then on its walk (`FigurePacks.walkBreaks`), so
    /// VoiceOver can say so (`SceneVocabulary.accessibilityLabel(for:language:walkStops:)`): walking, with a cell that stops.
    static func walkStops(_ parameters: SceneParameters, body: FigureBody = .reference) -> Bool {
        guard parameters.posture == .walking, let packs else { return false }
        return packs.walkBreaks(for: RigPoseSource.cell(parameters, body: body)) != nil
    }

    /// The other bodies' sources made so far.
    private static let bodySources = Mutex<[RigPoseSource]>([])

    /// When the figure plays actions in the product (the figure-animation handoff, "Triggers"): the product's packs
    /// (`FigurePacks.product`, the action pruning of 14 November 2026: only actions that show the body's state, a pack for each
    /// age, by energy and by whether the body is recovering from a workout; Roger had turned the tables on on 4 November 2026,
    /// "全面开干", and made them livelier on 9 and 10 November 2026, "不够在手机里活动度，感觉有时候卡住了也不确定"). `RigPoseSource`
    /// plays the cell's table of each posture over its hold, which breathes deeper and plays a light breeze in the scarf
    /// (`FigureActionStage.standingBreath`, `standingBreeze`, and the seat's `seatedBreath`, `seatedBreeze`): standing, a pick
    /// within 1–3 s of Home showing the figure, then after every 3–8 s of the hold (the tired column 4–9 s, the older man a second
    /// calmer), from at least three body-state clips, a stretch when a session ends while the figure stands (the walk stretches
    /// by itself) and the check-in's tell; resting and reading, seated on the ground, within 2–5 s, then after every 5–12 s, only
    /// gestures that keep the seat; never the same clip twice in a row. A walk of a cell that stops (the child tired, the
    /// grown-up, the older man) stops now and then on the way (`FigureWalkBreaks`). No standing clip plays over a seat. nil turns
    /// them off. Widgets and Reduce Motion keep their stills either way.
    static let packs: FigurePacks? = .product
}

/// The illustrator's own picture: every part at its box in the PSD, one strip covering the whole part, in the PSD's layer order.
/// `RigPoseSource` draws it for the postures the postures manifest draws (running and reading from 4 to 9 November 2026, when
/// standing and resting began to breathe; none in the bundled manifest since), and blends from and into it.
///
/// Its origin is the walk's (`FigureOrigin`): the ground point under the drawn hip, so a posture change keeps the hip over the
/// scene's ground point. The drawn soles stand on the line through the point midway between their lowest ink
/// (`FigurePartArt.groundX`/`groundY`), tilted by the request's slope: the drawn pose has one stride and cannot follow a slope, so
/// that line keeps it balanced between its soles on any slope, as the five-piece figure stood. Of the request it reads only the
/// slope (clamped as the walk's, `RigPoseSource.slopeDegrees(for:)`).
///
/// What a posture change still moves is the pose itself, against the walk's still (measured 30 October 2026; Home draws about
/// 0.095 pt per PSD px): the drawn hip stands 16–48 px lower, its legs spread wider than the walk's contact pose (18 px for the
/// young body on level ground, 48 for the old body's short stride; up to 54 on Go's downhill, where the walk's steps are shorter); the drawn spine leans 13° from hip to neck where the walk's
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
