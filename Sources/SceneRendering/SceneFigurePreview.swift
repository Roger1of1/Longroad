import FigureRig
import SwiftUI

/// Actions the app screen's figure plays instead of the walk and the drawn pose, so the actions can be seen in the real app
/// before Roger decides when they play (the figure-animation handoff, backlog item 4 and open question 2). Only the app's DEBUG
/// launch arguments make one (`DebugLaunchScreen.figurePreview`: `-DVFigureClip <clip>`, `-DVFigureDirector YES`,
/// `-DVFigureTriggers YES`, `-DVFigureAt <seconds>`, read under `#if DEBUG`) and put it on Home's picture
/// (`.environment(\.sceneFigurePreview, …)`, also under `#if DEBUG`); the watercolor figure passes it on in its pose requests
/// (`FigurePoseRequest.actions`) and `RigPoseSource` plays it with a `FigureActionStage`. The type itself is in every build
/// (inert data, nil by default), so the app's DEBUG code does not depend on how a package is configured; a Release build has
/// no code that makes one.
public struct SceneFigurePreview: Sendable, Equatable {
    let actions: FigureActions

    /// One bundled clip, again and again through its chain (a seated clip sits down first and stands up after), or nil when
    /// no bundled clip has that name. `freezeAt`: the figure stops that many seconds after it starts (a still for screenshots).
    public static func clip(_ name: String, freezeAt: Double? = nil) -> SceneFigurePreview? {
        guard FigureClipLibrary.bundled[name] != nil else { return nil }
        return SceneFigurePreview(actions: FigureActions(program: .clip(name), freezeAt: freezeAt))
    }

    /// The bundled state table (`clips/states.json`) on a director, its triggers fired in turn after seeded waits (stop, idle
    /// twice, sit, rise, idle, go); the table's `idle` trigger draws a head scratch or a stretch by weight, seeded. Nil when the
    /// table is not in the bundle.
    public static func director(freezeAt: Double? = nil) -> SceneFigurePreview? {
        guard FigureStates.bundled != nil else { return nil }
        return SceneFigurePreview(actions: FigureActions(program: .director, freezeAt: freezeAt))
    }

    /// The recommended trigger table (`FigureActionTriggers.recommended`) as Home would play it on a standing figure: a seeded
    /// idle pick every 20–40 s. Its cues need the app's moments, which a preview does not have.
    public static func triggers(freezeAt: Double? = nil) -> SceneFigurePreview {
        SceneFigurePreview(actions: FigureActions(program: .triggers(.recommended), freezeAt: freezeAt))
    }

    /// The bundled clips' names, for the launch argument's help.
    public static var clipNames: [String] { FigureClipLibrary.bundled.names }
}

/// The environment's figure preview, nil by default (only the app's DEBUG launch arguments set it).
struct SceneFigurePreviewKey: EnvironmentKey {
    static let defaultValue: SceneFigurePreview? = nil
}

extension EnvironmentValues {
    /// Actions for the app screen's figure (`SceneFigurePreview`, set by the app's DEBUG launch arguments only), nil for the
    /// walk and the drawn pose.
    public var sceneFigurePreview: SceneFigurePreview? {
        get { self[SceneFigurePreviewKey.self] }
        set { self[SceneFigurePreviewKey.self] = newValue }
    }
}
