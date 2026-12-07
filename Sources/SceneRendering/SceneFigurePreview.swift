import FigureRig
import SwiftUI

/// Actions the app screen's figure plays instead of its posture, so any action can be seen in the real app (the figure-animation
/// handoff, backlog item 4), or a freeze of the postures' own clips for screenshots. Only the app's DEBUG launch arguments make
/// one (`DebugLaunchScreen.figurePreview`: `-DVFigureClip <clip>`, `-DVFigureDirector YES`, `-DVFigureTriggers YES`,
/// `-DVFigureAt <seconds>`, read under `#if DEBUG`) and put it on Home's picture (`.environment(\.sceneFigurePreview, …)`, also
/// under `#if DEBUG`); the watercolor figure passes it on in its pose requests (`FigurePoseRequest.actions`,
/// `FigurePoseRequest.postureFreezeAt`) and `RigPoseSource` plays it with a `FigureActionStage`. The type itself is in every
/// build (inert data, nil by default), so the app's DEBUG code does not depend on how a package is configured; a Release build
/// has no code that makes one.
public struct SceneFigurePreview: Sendable, Equatable {
    /// What plays instead of the posture, or nil: the posture.
    let actions: FigureActions?
    /// Seconds after a posture's clips start at which they stop, or nil.
    var postureFreezeAt: Double? = nil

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

    /// The product's standing table of the reference with no level at steady energy (`FigurePacks.product`, the young cell) as
    /// Home plays it on a standing figure, whatever the posture: the bundled standing posture's breathing hold with its seeded
    /// picks over it (or, if the bundled manifest draws standing, the table on the player's stand). Its cues need the app's
    /// moments, which a preview does not have.
    public static func triggers(freezeAt: Double? = nil) -> SceneFigurePreview {
        let cell = FigurePackCell(age: .young, energy: .steady)
        let table: FigureActionTriggers = FigurePacks.product.triggers(for: cell)?.table(for: "standing")
            ?? FigureActionTriggers(idleWait: 3...8, idle: [.init("deep_breath")])
        let program: FigureActionStage.Program
        if case .clips(let clips) = FigurePostures.bundled.plan("standing") {
            program = .posture(clips, triggers: table)
        } else {
            program = .triggers(table)
        }
        return SceneFigurePreview(actions: FigureActions(program: program, freezeAt: freezeAt))
    }

    /// No actions: each posture plays as the manifest says, but a posture's clips stop `freezeAt` seconds after they start (the
    /// UI tests' screenshots: a standing figure always shows the same frame). The walk and the drawn pose are unchanged.
    public static func postures(freezeAt: Double) -> SceneFigurePreview {
        SceneFigurePreview(actions: nil, postureFreezeAt: freezeAt.isFinite ? max(0, freezeAt) : 0)
    }

    /// The bundled clips' names, for the launch argument's help.
    public static var clipNames: [String] { FigureClipLibrary.bundled.names }
}

/// The environment's figure picture (`FigurePicture`), nil by default: the shared state.
struct SceneFigurePictureKey: EnvironmentKey {
    static let defaultValue: FigurePicture? = nil
}

extension EnvironmentValues {
    /// The picture the moving figure below is drawn in, whose posture state the pose source keeps apart from other pictures'
    /// (`FigurePicture`); nil for the state shared by every picture without one.
    public var sceneFigurePicture: FigurePicture? {
        get { self[SceneFigurePictureKey.self] }
        set { self[SceneFigurePictureKey.self] = newValue }
    }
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
