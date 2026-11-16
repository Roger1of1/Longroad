import AppPresentation
import SceneEngine
import SceneRendering
import SwiftUI

/// The scene Home's picture (product v3, 13 November 2026): the painting over the whole screen (`SceneRenderContext.appFullScreen`,
/// SceneRendering 3.21.0), drawn on the same schedule, with the same figure, light and clock as Home's framed picture
/// (`HomePicture`): `TimelineView(SceneSchedule)` takes the semantic parameters only at the snapshot's transitions and every minute,
/// the figure's own animation runs on the renderer's clock (the 30 fps cap and the pause under a sheet, in the background and under
/// the critical heat are the renderer's, unchanged), and the schedule's identity keeps the figure's clock across a refresh.
/// No frame, no torn edge, no recess: the washes run to every edge, under the status bar and the home indicator.
///
/// `scene.canvas` holds the picture's own description (the scene's `accessibilityLabel`), after the annotations in VoiceOver's order.
struct SceneHomePicture: View {
    let model: SceneScreenModel
    /// The screen, with its safe areas: the picture fills it.
    let size: CGSize

    #if DEBUG
    /// The launch arguments' figure preview, frame-pacing log and renderer, read once (as `HomePicture` reads them).
    private static let figurePreview: SceneFigurePreview? = DebugLaunchScreen.figurePreview
    private static let frameLog: SceneFrameLog? = DebugLaunchScreen.frameLog
    private static let figureRenderer: SceneFigureRenderer = DebugLaunchScreen.figureRenderer
    #endif

    /// The body drawn at `date`: DEBUG's `-DVFigureBody <id>` when given, else the day's age in the person's family (`DrawnFigure`).
    @MainActor
    static func figureBody(model: SceneScreenModel, parameters: SceneParameters, at date: Date) -> SceneFigureBody? {
        #if DEBUG
        if let chosen = DebugLaunchScreen.figureBody { return chosen }
        #endif
        return DrawnFigure.body(for: parameters, family: model.figureFamily, at: date, previews: true)
    }

    var body: some View {
        let drawn: SceneSnapshot? = model.drawnSnapshot
        TimelineView(SceneSchedule(snapshot: drawn)) { context in
            let date: Date = AppClock.shown(context.date)
            let chrome: SceneChromeState = model.chrome
            let parameters: SceneParameters = model.parameters(at: date, under: chrome)
            let focusTimer: SceneFocusTimer? = model.drawnSnapshot(under: chrome).flatMap {
                SceneFocusTimer.current(in: $0, at: date)
            }
            let daylight: SceneDaylight = SceneDaylight(at: date, calendar: .autoupdatingCurrent)
            SceneView(
                parameters: parameters,
                context: .appFullScreen(focusTimer: focusTimer, focusEnd: model.session?.end, daylight: daylight)
            )
            .frame(width: size.width, height: size.height)
            // The day's body (the daily age's phase 2): the drawn age in the person's figure family (`DrawnFigure`).
            .environment(\.sceneFigureBody, Self.figureBody(model: model, parameters: parameters, at: date))
        }
        .modifier(DrawnFigure.Refresh())
        // The drawn figure (D-UI-21's prototype): the beta builds' setting, DEBUG's `-DVFigureFrames on`; never in Release.
        .environment(\.sceneFigureFrames, FigureFrames.isOn)
        #if DEBUG
        .environment(\.sceneFigurePreview, Self.figurePreview)
        .environment(\.sceneFrameLog, Self.frameLog)
        .environment(\.sceneFigureRenderer, Self.figureRenderer)
        #endif
        .id(model.sceneScheduleIdentity(drawn: drawn))
        .frame(width: size.width, height: size.height)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Scene.canvas)
        .accessibilitySortPriority(50)
    }
}
