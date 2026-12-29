import Foundation
import SceneRendering

/// The drawn figure's frames for the scene Home (D-UI-23, 1 December 2026; Roger: the figure in the app moves from the drawn
/// frames, not the rig): the packer's table and files (tools/drawn-home/pack.py, `App/DrawnHome/`), read once from the app's
/// bundle. Every configuration carries them (Release since 28 December 2026, D-UI-34; the release harness asks for each file in every
/// shipping build). Without them `frames` is nil and the rig draws the figure.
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
