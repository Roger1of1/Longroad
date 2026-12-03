import Foundation
import SceneRendering
import SwiftUI

/// The drawn figure's frames for the scene Home (D-UI-23, 1 December 2026; Roger: the figure in the app moves from the drawn
/// frames, not the rig): the packer's table and files (tools/drawn-home/pack.py, `App/DrawnHome/`), read once from the app's
/// bundle. Debug (the UI tests' scene Home), Internal and Beta carry them; Release leaves every `drawn-home*` file out
/// (project.yml, and the release harness refuses one there), so there `frames` is nil and the rig would draw the figure (Release
/// draws the classic Home, which never asks).
///
/// Since 3 December 2026 the frames are bent to the slope they stand on by the Metal function `standOnSlope`
/// (App/Home/Scene/StandOnSlope.metal), which Xcode compiles into the app's default shader library: Debug, Internal and Beta
/// carry it (`default.metallib`), Release leaves it out with the frames. Without it the frames stand as drawn, and the console
/// says so in a line starting `[drawn-home]`.
enum DrawnHome {
    /// The frames, or nil when the bundle carries none or they cannot be read (`SceneFigureFrames.load` says why in the console).
    static let frames: SceneFigureFrames? = Bundle.main.url(forResource: "drawn-home", withExtension: "json")
        .flatMap { SceneFigureFrames.load(table: $0, slopeShaders: slopeShaders) }

    /// The app's default shader library, which holds `standOnSlope`, when the bundle has it.
    private static var slopeShaders: ShaderLibrary? {
        guard Bundle.main.url(forResource: "default", withExtension: "metallib") != nil else {
            print("[drawn-home] the app has no default.metallib (App/Home/Scene/StandOnSlope.metal): the figure stands as drawn on a slope")
            return nil
        }
        return ShaderLibrary.default
    }
}
