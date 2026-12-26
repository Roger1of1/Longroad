import Foundation
import SceneRendering

/// The drawn figure's frames for the scene Home (D-UI-23, 1 December 2026; Roger: the figure in the app moves from the drawn
/// frames, not the rig): the packer's table and files (tools/drawn-home/pack.py, `App/DrawnHome/`), read once from the app's
/// bundle. Debug (the UI tests' scene Home), Internal and Beta carry them; Release leaves every `drawn-home*` file out
/// (project.yml, and the release harness refuses one there), so there `frames` is nil and the rig would draw the figure (Release
/// draws the classic Home, which never asks).
enum DrawnHome {
    /// The frames, or nil when the bundle carries none or they cannot be read (`SceneFigureFrames.load` says why in the console).
    static let frames: SceneFigureFrames? = {
        guard let table = Bundle.main.url(forResource: "drawn-home", withExtension: "json"),
              let frames = SceneFigureFrames.load(table: table)
        else { return nil }
        PictureMemory.lettingGo { frames.keepOnlyLast() }
        return frames
    }()
}
