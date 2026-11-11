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
/// Motion (the context has already turned the clock off) ask once, for the settled still pose. Each moving request carries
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
    @Environment(\.displayScale) private var displayScale

    /// Another body to draw, when the environment names one that is whole.
    private var figureBody: SceneFigureBody? { sceneFigureBody.flatMap { $0.isComplete ? $0 : nil } }

    /// The pose source drawn from: the given one (the reference's), or the environment's body's own.
    private var source: any FigurePoseSource {
        figureBody.map { FigurePoseSources.source(for: $0.body) } ?? poseSource
    }

    var body: some View {
        if drivesLimbClock {
            // The Metal path draws the reference's meshes only: another body stays on `Canvas`.
            if let metal = FigureMetalLayer(
                renderer: figureBody == nil ? figureRenderer : .canvas, parameters: parameters, layout: layout, travel: travel,
                focusEnd: focusEnd, actions: figurePreview?.actions, silhouette: silhouette, poseSource: source, displayScale: displayScale,
                postureFreezeAt: figurePreview?.postureFreezeAt, picture: figurePicture, fallback: { AnyView(canvasClock) }
            ) {
                metal
            } else {
                canvasClock
            }
        } else {
            figure(at: parameters.position, time: nil)
        }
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

    /// The pose request at `time` (nil: the still).
    private func request(time: TimeInterval?, resumesHold: Bool = false) -> FigurePoseRequest {
        FigurePoseRequest(
            parameters: parameters, slopeDegrees: layout.figureSlopeDegrees, time: time,
            focusEnd: time == nil ? nil : focusEnd?.timeIntervalSinceReferenceDate, actions: figurePreview?.actions,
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
        let placement: FigurePlacement = FigurePlacement.scene(layout, at: position)
        let poseRequest: FigurePoseRequest = request(time: time, resumesHold: resumesHold)
        let box: CGRect = placement.rect(WatercolorArt.figureCanvas)
        let anchor: CGRect = placement.rect(FigurePartArt.restBounds)
        let source: any FigurePoseSource = self.source
        let pose: FigurePose = time == nil
            ? source.pose(for: poseRequest)
            : FigureSignposts.pose(parameters.posture.rawValue) { source.pose(for: poseRequest) }
        return WatercolorFigure(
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
        .overlay(alignment: .topLeading) {
            Color.clear
                .frame(width: anchor.width, height: anchor.height)
                .sceneFigureAnchor()
                .padding(.leading, anchor.minX - box.minX)
                .padding(.top, anchor.minY - box.minY)
                .allowsHitTesting(false)
        }
        .position(x: box.midX, y: box.midY)
    }
}

extension FigurePlacement {

    /// The figure in a scene: `WatercolorArt.figureHeightShare` of the layout's figure box tall, its ground point on the ground
    /// line at u (clamped to the line), or, where the family has no ground, the drawn figure's bounds centred in the layout's
    /// figure box.
    static func scene(_ layout: PlaceholderLayout, at position: Double) -> FigurePlacement {
        let height = Double(layout.figureSize * WatercolorArt.figureHeightShare)
        let unit: Double = FigurePartArt.figureHeight > 0 ? height / FigurePartArt.figureHeight : 0
        guard layout.showsGround else {
            let box: CGRect = layout.figureFrame(at: position)
            let bounds: RigRect = FigurePartArt.restBounds
            let center = CGPoint(x: bounds.x + bounds.width / 2, y: bounds.y + bounds.height / 2)
            return FigurePlacement(
                origin: CGPoint(x: Double(box.midX) - unit * center.x, y: Double(box.midY) - unit * center.y), pointsPerUnit: unit
            )
        }
        return FigurePlacement(origin: layout.groundPoint(at: position), pointsPerUnit: unit)
    }
}

extension PlaceholderLayout {
    /// The slope the pose source stands the figure on (degrees, rising to the right); level where there is no ground.
    var figureSlopeDegrees: Double {
        showsGround ? slopeRadians * 180 / .pi : 0
    }

    /// Everywhere the watercolor figure can draw while it stands at `position` or walks `travel` (this layout's coordinates): its
    /// canvas (`WatercolorArt.figureCanvas`, which the drawing never leaves) where it stands, or at the segment's two ends. The
    /// ground is a straight line, so every canvas on the way lies inside those two. Where there is no ground it does not travel.
    func figureReach(at position: Double, travel: SceneFocusTimer.Travel?) -> CGRect {
        let ends: [Double] = showsGround ? travel.map { [$0.from, $0.to] } ?? [position] : [position]
        return SceneViewport.enclosing(ends.map { FigurePlacement.scene(self, at: $0).rect(WatercolorArt.figureCanvas) })
    }
}
