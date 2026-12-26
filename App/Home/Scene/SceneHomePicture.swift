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
/// Since 1 December 2026 (D-UI-23) the figure is drawn from the drawn frames (`DrawnHome.frames`, `SceneFigureFrames`), moving
/// and still, not from the rig; the classic Home and the widgets keep theirs. Since 25 December 2026 (D-UI-27) he walks along the
/// coast (`HomeCoast.coast`), and the road goes back under him by what his shoes cover.
///
/// `scene.canvas` holds the picture's own description (the scene's `accessibilityLabel`), after the verdict in VoiceOver's order.
struct SceneHomePicture: View {
    let model: SceneScreenModel
    /// The screen, with its safe areas: the picture fills it.
    let size: CGSize
    /// The screen's bottom safe-area inset: the ground keeps its room over the foot (`SceneRenderContext.screenBottomInset`, from
    /// SceneRendering 3.27.0). `SceneHomeOverlay` gives its `SceneGeometry` the same, so the handle and the picture's touches stand
    /// where the picture is.
    let bottomInset: CGFloat
    /// The moment the picture stands at, instead of the schedule's (a sample day, `HomeScenePage.fixedTime`; only the figure's own
    /// animation moves). Nil on the person's own Home.
    var fixedTime: Date? = nil
    /// What the figure plays and how far the road has gone under him. Kept here, for the schedule below starts anew whenever the day's
    /// snapshot changes, and the road goes on from where it is.
    @State private var player = SceneFigurePlayer()

    /// The body drawn at `date` (`HomeFigure.body`, as the framed picture draws it). `isSample`: the figure of a sample day, which a
    /// beta build's figure preview does not touch (as the example's).
    @MainActor
    static func figureBody(model: SceneScreenModel, parameters: SceneParameters, at date: Date, isSample: Bool) -> SceneFigureBody? {
        HomeFigure.body(model: model, parameters: parameters, at: date, previews: !isSample)
    }

    /// What the scene Home draws at `date`: the model's parameters, as a picture to live with (D-UI-25, 25 December 2026). By day he
    /// walks where he would stand or read, unless a focus session runs, he is recovering or his energy is low
    /// (`walkingByDay`, the rule the Home Screen widgets draw by), and the road has no mark of where the day is heading, which nothing
    /// here explains (the Steps page keeps it). The one place that says so: `SceneHomeOverlay`'s geometry is made from the same, so
    /// that the words and the touches are where he is.
    @MainActor
    static func parameters(model: SceneScreenModel, at date: Date, under chrome: SceneChromeState) -> SceneParameters {
        model.parameters(at: date, under: chrome).walkingByDay(focusActive: model.isSessionActive).withoutProjectedPosition
    }

    /// The full-screen composition; a full sketch is drawn on the page (`sketchesOnPage`: its blank sky left clear, its pencil
    /// the appearance's), as the classic Home's framed sketch is, over the paper `HomeScenePage` lays under the picture. A painted
    /// picture is drawn exactly as before.
    static func context(
        focusTimer: SceneFocusTimer?, focusEnd: Date?, daylight: SceneDaylight, bottomInset: CGFloat, paints: Bool
    ) -> SceneRenderContext {
        var context: SceneRenderContext = .appFullScreen(
            focusTimer: focusTimer, focusEnd: focusEnd, daylight: daylight, screenBottomInset: bottomInset
        )
        context.sketchesOnPage = !paints
        return context
    }

    /// What the scene Home draws at `date` (`SceneHomeSketch`): from the chrome, whether there is a settled picture yet (the first
    /// run is its absence, whatever the verdict's line says) and whether the picture paints anything.
    @MainActor
    static func plan(model: SceneScreenModel, at date: Date) -> SceneHomeSketch.Plan {
        let chrome: SceneChromeState = model.chrome
        let paints: Bool = model.parameters(at: date, under: chrome).paintsWash
        return SceneHomeSketch.plan(chrome: chrome, hasSettledSnapshot: model.hasSettledSnapshot, paintsWash: paints)
    }

    var body: some View {
        let drawn: SceneSnapshot? = model.drawnSnapshot
        TimelineView(SceneSchedule(snapshot: drawn)) { context in
            let date: Date = fixedTime ?? AppClock.shown(context.date)
            let chrome: SceneChromeState = model.chrome
            let parameters: SceneParameters = Self.parameters(model: model, at: date, under: chrome)
            let focusTimer: SceneFocusTimer? = model.drawnSnapshot(under: chrome).flatMap {
                SceneFocusTimer.current(in: $0, at: date)
            }
            let daylight: SceneDaylight = SceneDaylight(at: date, calendar: .autoupdatingCurrent)
            let paints: Bool = parameters.paintsWash
            let sceneContext: SceneRenderContext = Self.context(
                focusTimer: focusTimer, focusEnd: model.session?.end, daylight: daylight, bottomInset: bottomInset, paints: paints
            )
            SceneView(parameters: parameters, context: sceneContext)
            .frame(width: size.width, height: size.height)
            // The day's body (the daily age's phase 2): the drawn age in the person's figure family (`DrawnFigure`).
            .environment(
                \.sceneFigureBody, Self.figureBody(model: model, parameters: parameters, at: date, isSample: fixedTime != nil)
            )
            // The figure drawn from the drawn frames, not the rig (D-UI-23, 1 December 2026): that body's drawings, or the
            // child's for a body that has none.
            .environment(\.sceneFigureFrames, DrawnHome.frames)
            .environment(\.sceneFigurePlayer, player)
            // The coast he walks along, in place of the painted sky and hill (D-UI-27, 25 December 2026).
            .environment(\.sceneCoast, HomeCoast.coast)
        }
        .modifier(HomeFigure.Wiring())
        .id(model.sceneScheduleIdentity(drawn: drawn))
        .frame(width: size.width, height: size.height)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Scene.canvas)
        .accessibilitySortPriority(50)
    }
}

/// How both Home pictures, the framed one (`HomePicture`) and the full-screen one (`SceneHomePicture`), wire their figure: one
/// copy, where there were two that had begun to differ (outside review A-14, 20 November 2026: one read `-DVFigureBody` once, the
/// other at every frame). On the main actor, as the pictures' own statics were.
@MainActor
enum HomeFigure {
    #if DEBUG
    /// The launch arguments' figure preview, frame-pacing log, renderer and body, read once.
    static let figurePreview: SceneFigurePreview? = DebugLaunchScreen.figurePreview
    static let frameLog: SceneFrameLog? = DebugLaunchScreen.frameLog
    static let figureRenderer: SceneFigureRenderer = DebugLaunchScreen.figureRenderer
    static let chosenBody: SceneFigureBody? = DebugLaunchScreen.figureBody
    #endif

    /// The body drawn at `date`: DEBUG's `-DVFigureBody <id>` when given, else the day's age in the person's family
    /// (`DrawnFigure.body`; `previews`: false for the example, whose snapshot has no age).
    static func body(model: SceneScreenModel, parameters: SceneParameters, at date: Date, previews: Bool) -> SceneFigureBody? {
        #if DEBUG
        if let chosenBody { return chosenBody }
        #endif
        return DrawnFigure.body(for: parameters, family: model.figureFamily, at: date, previews: previews)
    }

    /// The figure's refresh and, in DEBUG, the launch arguments' preview (`-DVFigureClip`, `-DVFigureDirector`,
    /// `-DVFigureTriggers`), frame log (`-DVFrameLog`) and renderer (`-DVFigureRenderer metal`).
    struct Wiring: ViewModifier {
        func body(content: Content) -> some View {
            content
                .modifier(DrawnFigure.Refresh())
                #if DEBUG
                .environment(\.sceneFigurePreview, HomeFigure.figurePreview)
                .environment(\.sceneFrameLog, HomeFigure.frameLog)
                .environment(\.sceneFigureRenderer, HomeFigure.figureRenderer)
                #endif
        }
    }
}
