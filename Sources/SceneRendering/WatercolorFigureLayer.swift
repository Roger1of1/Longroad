import FigureRig
import SceneEngine
import SwiftUI

/// Puts the watercolor figure on the hill: its ground point on the ground line at u, the pose stood on the line's slope by the
/// pose source (`FigurePlacement`). Where there is no ground (the circular family) the drawn figure stands centred in the
/// layout's figure box.
///
/// On the app screen (`drivesLimbClock`, ruling R-P6-6) this layer drives its own clock (`SceneAnimationClock`, 30 frames a second
/// at most, Roger's cap): it asks the pose source for each frame, and a walking segment moves on along the line
/// (`Travel.position(at:)`). The clock holds while the app is not active, while the host hides the picture, and while everywhere
/// the figure can draw (`PlaceholderLayout.figureReach`) is scrolled out of sight. Widgets, the onboarding example and Reduce
/// Motion (the context has already turned the clock off) ask once, for the settled still pose; with a drawn still in the environment
/// (`SceneDrawnFigure`, the drawn-figure widget prototype's) they draw that picture instead, placed as the still, or its moving loop
/// where it carries one (`SceneDrawnFigure.Motion`, inked and faded as the still). Each moving request carries
/// when the last focus session ended (the stretch after it) and the environment's figure preview (`SceneFigurePreview`: actions
/// instead of the walk; only the app's DEBUG launch arguments set one). With the environment's frame log (`SceneFrameLog`, the
/// DEBUG launch argument `-DVFrameLog`), each moving frame's draw is recorded with the clock's date it was posed at. A frame
/// whose pose the source says is settled (the drawn pose of a posture the manifest draws, none since 9 November 2026; a DEBUG
/// preview past its freeze), while the figure does not travel, is
/// held: the clock draws nothing until the request changes (`SceneAnimationHold`).
struct WatercolorFigureLayer: View {
    let parameters: SceneParameters
    let drivesLimbClock: Bool
    let travel: SceneFocusTimer.Travel?
    /// When the focus session shown last ended (`SceneRenderContext.focusEnd`): the moving figure stretches from then.
    let focusEnd: Date?
    let layout: PlaceholderLayout
    let theme: SceneTheme
    let silhouette: SceneColor?
    let poseSource: any FigurePoseSource
    /// What the drawn frames' figure plays (`SceneFigurePlayer`): this picture's own.
    let player: SceneFigurePlayer
    /// The coast he walks along, drawn behind and before the drawn frames' figure in the same tick (`WatercolorCoast`); nil, the hill
    /// is painted under this layer.
    var coast: WatercolorCoast? = nil
    /// Picture 2: the figure's light and the ground its shadow falls on (`WatercolorPictureLife`). The default draws the figure
    /// alone, unlit.
    var life = WatercolorPictureLife()

    @Environment(\.sceneFigurePreview) private var figurePreview
    /// The picture this figure is drawn in (`FigurePicture`; Home sets one), for its moving requests.
    @Environment(\.sceneFigurePicture) private var figurePicture
    /// The frame-pacing log (DEBUG launch argument `-DVFrameLog` only): the moving figure's draws are recorded in it.
    @Environment(\.sceneFrameLog) private var frameLog
    /// `canvas`, unless the app's DEBUG launch argument `-DVFigureRenderer metal` asks for the Metal path (`FigureMetalLayer`).
    @Environment(\.sceneFigureRenderer) private var figureRenderer
    /// The body drawn (`SceneFigureBody`; nil, the reference): its own pose source and images. A body whose images are not all
    /// found draws as the reference.
    @Environment(\.sceneFigureBody) private var sceneFigureBody
    /// A drawn still to draw instead of the rig's still (`SceneDrawnFigure`; the drawn-figure widget prototype sets one). The moving
    /// figure ignores it.
    @Environment(\.sceneDrawnFigure) private var sceneDrawnFigure
    /// The drawn figure's frames (`SceneFigureFrames`; the scene Home sets them, D-UI-23): the figure is drawn from them, moving
    /// and still, instead of the rig.
    @Environment(\.sceneFigureFrames) private var figureFrames
    @Environment(\.displayScale) private var displayScale

    /// Another body to draw, when the environment names one that is whole.
    private var figureBody: SceneFigureBody? { sceneFigureBody.flatMap { $0.isComplete ? $0 : nil } }

    /// The pose source drawn from: the given one (the reference's), or the environment's body's own.
    private var source: any FigurePoseSource {
        figureBody.map { FigurePoseSources.source(for: $0.body) } ?? poseSource
    }

    var body: some View {
        if let figureFrames {
            if drivesLimbClock {
                framesClock(figureFrames)
            } else {
                framesFigure(figureFrames, at: parameters.position, time: nil, pool: source.pose(for: request(time: nil)))
            }
        } else if drivesLimbClock {
            // The Metal path draws the reference's meshes only: another body stays on `Canvas`.
            if let metal = FigureMetalLayer(
                renderer: figureBody == nil ? figureRenderer : .canvas, parameters: parameters, layout: layout, travel: travel,
                focusEnd: focusEnd, actions: figurePreview?.actions, silhouette: silhouette, poseSource: source, displayScale: displayScale,
                postureFreezeAt: figurePreview?.postureFreezeAt, picture: figurePicture, fallback: { AnyView(canvasClock) }
            ) {
                // The Metal path (DEBUG) draws the figure's frames itself: the pool under it is the still's.
                life.shadow(under: source.pose(for: request(time: nil)), at: parameters.position, layout: layout, body: figureBody?.body)
                metal
                    .colorMultiply(life.light.color)
            } else {
                canvasClock
            }
        } else if let drawn = sceneDrawnFigure {
            drawnPicture(drawn)
        } else {
            figure(at: parameters.position, time: nil)
        }
    }

    /// A drawn still where the rig's still would stand: its origin pixel on the rig figure's origin (`FigurePlacement.scene` at u,
    /// the reference's scale: only the child is drawn, so the body the environment names does not scale it), lit as the rig's
    /// figure, inked and faded by `SceneDrawnFigureView`, its whole picture the figure's anchor (the widget's tap target). The pool
    /// of ground shadow under it, where the picture lays one, is the rig's still's, as the backdrop drawn alone lays it.
    private func drawnPicture(_ drawn: SceneDrawnFigure) -> some View {
        let placement: FigurePlacement = FigurePlacement.scene(layout, at: parameters.position)
        let box: CGRect = placement.rect(drawn.figureRect)
        let figure = SceneDrawnFigureView(
            figure: drawn,
            style: WatercolorFigureStyle(parameters: parameters),
            placement: placement.relative(to: box.origin),
            size: box.size,
            silhouette: silhouette
        )
        .colorMultiply(life.light.color)
        .overlay {
            Color.clear
                .sceneFigureAnchor()
                .allowsHitTesting(false)
        }
        .position(x: box.midX, y: box.midY)
        return ZStack(alignment: .topLeading) {
            if life.ground != nil {
                life.shadow(under: poseSource.pose(for: request(time: nil)), at: parameters.position, layout: layout, body: nil)
            }
            figure
        }
    }

    /// The drawn figure on the app screen's clock (`SceneAnimationClock`, the same pauses as the rig's), its frames from
    /// `frames` (D-UI-23). It never settles, except frozen by the UI tests' `-DVFigureAt` while it does not travel: then the
    /// clock holds the frozen frame. The pool of ground shadow under it is the rig's still's, as the drawn widgets' (a drawing has
    /// no feet to measure).
    private func framesClock(_ frames: SceneFigureFrames) -> some View {
        let freezeAt: Double? = figurePreview?.postureFreezeAt
        let pool: FigurePose = source.pose(for: request(time: nil))
        let layout: PlaceholderLayout = layout
        let travel: SceneFocusTimer.Travel? = travel
        return SceneAnimationClock(
            reach: layout.figureReach(at: parameters.position, travel: travel),
            holding: FramesHeld(parameters: parameters, freezeAt: freezeAt, travel: travel),
            settles: { date in
                freezeAt != nil && !FigureHold.travels(showsGround: layout.showsGround, travel: travel, at: date)
            }
        ) { frame in
            framesFigure(frames, at: position(at: frame.date), time: frame.date.timeIntervalSinceReferenceDate, pool: pool)
        }
    }

    /// What the drawn figure shows apart from the time: the clock holds a frozen frame while this stays the same.
    private struct FramesHeld: Equatable {
        let parameters: SceneParameters
        let freezeAt: Double?
        let travel: SceneFocusTimer.Travel?
    }

    /// The drawn figure at `position` and `time` (nil: the still): the clip the day's state plays at the day's age
    /// (`SceneFrameReels`; the age is the body the environment names, its drawings the child's for any other body), dissolving
    /// from the clip before. Each frame stands on the line's slope (`SceneFrameGround`, 2 December 2026: bent for it, its lowest
    /// point on the line, the parts drawn just over the ground brought onto it) and lands as a drawn still does (`drawnPicture`):
    /// its ground point on the figure's ground point at u, lit by the picture's light, inked and faded by `SceneDrawnFigureView`,
    /// the frame's box the figure's anchor.
    /// When the table holds no clip for the state, or a frame cannot be decoded, the rig draws the figure.
    /// The coast stands behind and before him, its road as far back as his shoes have covered (`SceneFigureFrames.road`). A focus walk's
    /// own way along the ground line (`Travel`, 0.16 pt a second) is not taken off the road's: it is a thousandth of his pace.
    private func framesFigure(_ frames: SceneFigureFrames, at position: Double, time: TimeInterval?, pool: FigurePose) -> some View {
        let frameState = SceneFrameState(
            posture: parameters.posture, band: parameters.figureEnergyBand, recovering: parameters.recovering
        )
        let age = SceneFrameAge(bodyAge: sceneFigureBody?.body.age)
        // A focus walk that moves the figure along the road plays no stop or start (Three Ages v4, 16 December 2026).
        let travels: Bool = time.map {
            FigureHold.travels(showsGround: layout.showsGround, travel: travel, at: Date(timeIntervalSinceReferenceDate: $0))
        } ?? false
        let shotted: SceneFigureFrames.Shot? = frames.shot(
            frameState, age: age, player: player, time: time, freezeAt: figurePreview?.postureFreezeAt,
            slopeDegrees: layout.figureSlopeDegrees, travels: travels
        )
        let placement: FigurePlacement = FigurePlacement.scene(layout, at: position)
        let style = WatercolorFigureStyle(parameters: parameters)
        let gone: CGFloat = CGFloat(frames.road(under: player) * placement.pointsPerUnit)
        return ZStack(alignment: .topLeading) {
            coast?.behind(gone: gone)
            if let shot = shotted {
                life.shadow(under: pool, at: position, layout: layout, body: figureBody?.body, onPath: coast != nil)
                if let previous = shot.previous {
                    framesPicture(previous, placement: placement, style: style, isAnchor: false)
                        .opacity(1 - shot.mix)
                }
                framesPicture(shot.current, placement: placement, style: style, isAnchor: true)
                    .opacity(shot.mix)
            } else {
                figure(at: position, time: time)
            }
            coast?.before(gone: gone)
        }
    }

    /// One drawn frame placed on the figure's ground point, lit and treated as a drawn still (`drawnPicture`).
    private func framesPicture(
        _ drawn: SceneDrawnFigure, placement: FigurePlacement, style: WatercolorFigureStyle, isAnchor: Bool
    ) -> some View {
        let box: CGRect = placement.rect(drawn.figureRect)
        return SceneDrawnFigureView(
            figure: drawn,
            style: style,
            placement: placement.relative(to: box.origin),
            size: box.size,
            silhouette: silhouette
        )
        .colorMultiply(life.light.color)
        .overlay {
            if isAnchor {
                Color.clear
                    .sceneFigureAnchor()
                    .allowsHitTesting(false)
            }
        }
        .position(x: box.midX, y: box.midY)
    }

    /// The moving figure on `Canvas`, on the app screen's clock (`SceneAnimationClock`), held while it settles. Also what the
    /// DEBUG Metal path falls back to when its renderer cannot be made (`FigureMetalLayer`'s `fallback`).
    private var canvasClock: some View {
        let held = Held(
            parameters: parameters, slopeDegrees: layout.figureSlopeDegrees, focusEnd: focusEnd, actions: figurePreview?.actions,
            postureFreezeAt: figurePreview?.postureFreezeAt, travel: travel
        )
        return SceneAnimationClock(
            reach: layout.figureReach(at: parameters.position, travel: travel), holding: held, settles: { settles(at: $0) }
        ) { frame in
            figure(at: position(at: frame.date), time: frame.date.timeIntervalSinceReferenceDate, resumesHold: frame.resumesHold,
                   logs: !frame.isHeld)
        }
    }

    /// What the moving figure shows apart from the time (its pose request without the time, and the segment it travels): the
    /// clock holds a settled frame while this stays the same.
    private struct Held: Equatable {
        let parameters: SceneParameters
        let slopeDegrees: Double
        let focusEnd: Date?
        let actions: FigureActions?
        let postureFreezeAt: Double?
        let travel: SceneFocusTimer.Travel?
    }

    /// Whether the frame just posed at `date` stays as it is (`FigureHold`, the Metal path's rule too): the figure does not travel,
    /// and the pose source says its pose does.
    private func settles(at date: Date) -> Bool {
        FigureHold.mayStop(
            settled: source.isSettled(request(time: date.timeIntervalSinceReferenceDate)), showsGround: layout.showsGround,
            travel: travel, at: date
        )
    }

    /// The pose request at `time` (nil: the still). A moving one says whether a walking segment moves the figure then
    /// (`FigurePoseRequest.travels`: the walk does not stop while it does).
    private func request(time: TimeInterval?, resumesHold: Bool = false) -> FigurePoseRequest {
        var travels: Bool = false
        if let time {
            let date: Date = Date(timeIntervalSinceReferenceDate: time)
            travels = FigureHold.travels(showsGround: layout.showsGround, travel: travel, at: date)
        }
        return FigurePoseRequest(
            parameters: parameters, slopeDegrees: layout.figureSlopeDegrees, time: time,
            focusEnd: time == nil ? nil : focusEnd?.timeIntervalSinceReferenceDate, travels: travels, actions: figurePreview?.actions,
            postureFreezeAt: figurePreview?.postureFreezeAt, resumesHold: resumesHold, picture: time == nil ? nil : figurePicture
        )
    }

    /// A walking segment's continuous position along the line (families with a ground line only).
    private func position(at date: Date) -> Double {
        guard layout.showsGround, let travel else { return parameters.position }
        return travel.position(at: date)
    }

    /// The figure at `position`: its canvas (`WatercolorArt.figureCanvas` placed in the scene) and, over the drawn figure's
    /// own bounds, the figure's anchor (the widget's tap target, `.sceneFigureOverlay`).
    /// `resumesHold`: the first frame after the clock held one (`FigurePoseRequest.resumesHold`). `logs`: a tick of the clock, which
    /// the frame log records (not the held frame drawn again).
    private func figure(at position: Double, time: TimeInterval?, resumesHold: Bool = false, logs: Bool = true) -> some View {
        let placement: FigurePlacement = FigurePlacement.scene(layout, at: position, bodyScale: FigureBodyFit.scale(of: figureBody?.body))
        let poseRequest: FigurePoseRequest = request(time: time, resumesHold: resumesHold)
        let box: CGRect = placement.rect(WatercolorArt.figureCanvas)
        let anchor: CGRect = placement.rect(FigurePartArt.restBounds)
        let source: any FigurePoseSource = self.source
        let pose: FigurePose = time == nil
            ? source.pose(for: poseRequest)
            : FigureSignposts.pose(parameters.posture.rawValue) { source.pose(for: poseRequest) }
        let drawn = WatercolorFigure(
            pose: pose,
            style: WatercolorFigureStyle(parameters: parameters),
            placement: placement.relative(to: box.origin),
            size: box.size,
            theme: theme,
            silhouette: silhouette,
            frameLog: time == nil || !logs ? nil : frameLog,
            frameTime: time,
            figureBody: figureBody
        )
        // Always applied (white by day and in a sketch), so the figure's identity and its clock never change with the light.
        .colorMultiply(life.light.color)
        .overlay(alignment: .topLeading) {
            Color.clear
                .frame(width: anchor.width, height: anchor.height)
                .sceneFigureAnchor()
                .padding(.leading, anchor.minX - box.minX)
                .padding(.top, anchor.minY - box.minY)
                .allowsHitTesting(false)
        }
        .position(x: box.midX, y: box.midY)
        // Picture 2: under the figure's parts, the pool of ground pigment this frame's pose leaves.
        return ZStack(alignment: .topLeading) {
            life.shadow(under: pose, at: position, layout: layout, body: figureBody?.body)
            drawn
        }
    }
}

extension PlaceholderLayout {
    /// Everywhere the watercolor figure can draw while it stands at `position` or walks `travel` (this layout's coordinates): its
    /// canvas (`WatercolorArt.figureCanvas`, which the drawing never leaves) where it stands, or at the segment's two ends. The
    /// ground is a straight line, so every canvas on the way lies inside those two. Where there is no ground it does not travel.
    func figureReach(at position: Double, travel: SceneFocusTimer.Travel?) -> CGRect {
        let ends: [Double] = showsGround ? travel.map { [$0.from, $0.to] } ?? [position] : [position]
        return SceneViewport.enclosing(ends.map { FigurePlacement.scene(self, at: $0).rect(WatercolorArt.figureCanvas) })
    }
}
