import SceneEngine
import SwiftUI

extension EnvironmentValues {
    /// The part of the picture whose answer stands on the scene Home (`SceneHighlight`); nil, the default, everywhere else.
    public var sceneHighlight: ScenePart? {
        get { self[SceneHighlightKey.self] }
        set { self[SceneHighlightKey.self] = newValue }
    }
}

private struct SceneHighlightKey: EnvironmentKey {
    static let defaultValue: ScenePart? = nil
}
