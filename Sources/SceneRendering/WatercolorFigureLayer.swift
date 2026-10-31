import FigureRig
import SceneEngine
import SwiftUI

/// Puts the watercolor figure on the hill: its ground point on the ground line at u, the pose stood on the line's slope by the
/// pose source (`FigurePlacement`). Where there is no ground (the circular family) the drawn figure stands centred in the
/// layout's figure box.
///
/// On the app screen (`drivesLimbClock`, ruling R-P6-6) this layer drives its own clock: `TimelineView(.animation)` at 30 frames
/// a second at most (`SceneRenderingConstants.Animation.minimumFrameInterval`, Roger's cap) asks the pose source for each frame,
/// and a walking segment moves on along the line (`Travel.position(at:)`); the clock pauses while the app is not active. Widgets,
/// the onboarding example and Reduce Motion (the context has already turned the clock off) ask once, for the settled still pose.
/// Each moving request says whether a focus session runs (the trigger table's cue) and carries the environment's figure
/// preview (`SceneFigurePreview`: actions instead of the walk; only the app's DEBUG launch arguments set one).
struct WatercolorFigureLayer: View {
    let parameters: SceneParameters
    let drivesLimbClock: Bool
    let travel: SceneFocusTimer.Travel?
    /// A focus session runs (the context has a focus timer).
    var focusActive: Bool = false
    let layout: PlaceholderLayout
    let theme: SceneTheme
    let silhouette: SceneColor?
    let poseSource: any FigurePoseSource

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.sceneFigurePreview) private var figurePreview

    var body: some View {
        if drivesLimbClock {
            TimelineView(
                .animation(minimumInterval: SceneRenderingConstants.Animation.minimumFrameInterval, paused: scenePhase != .active)
            ) { timeline in
                figure(at: position(at: timeline.date), time: timeline.date.timeIntervalSinceReferenceDate)
            }
        } else {
            figure(at: parameters.position, time: nil)
        }
    }

    /// A walking segment's continuous position along the line (families with a ground line only).
    private func position(at date: Date) -> Double {
        guard layout.showsGround, let travel else { return parameters.position }
        return travel.position(at: date)
    }

    /// The figure at `position`: its canvas (`WatercolorArt.figureCanvas` placed in the scene) and, over the drawn figure's
    /// own bounds, the figure's anchor (the widget's tap target, `.sceneFigureOverlay`).
    private func figure(at position: Double, time: TimeInterval?) -> some View {
        let placement: FigurePlacement = FigurePlacement.scene(layout, at: position)
        var request = FigurePoseRequest(parameters: parameters, slopeDegrees: layout.figureSlopeDegrees, time: time)
        request.focusActive = focusActive
        request.actions = figurePreview?.actions
        let box: CGRect = placement.rect(WatercolorArt.figureCanvas)
        let anchor: CGRect = placement.rect(FigurePartArt.restBounds)
        return WatercolorFigure(
            pose: poseSource.pose(for: request),
            style: WatercolorFigureStyle(parameters: parameters),
            placement: placement.relative(to: box.origin),
            size: box.size,
            theme: theme,
            silhouette: silhouette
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
}
