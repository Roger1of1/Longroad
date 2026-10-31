import SwiftUI

extension EnvironmentValues {
    /// The host holds the app screen's animation on its current frame (default false): Home sets it while a full-height sheet
    /// covers its picture, since SwiftUI keeps a view under a sheet on screen, and its clock running. When it is cleared the figure
    /// walks on from the clock's time. The renderer also stops by itself while the app is not active and while the figure is
    /// scrolled out of sight (`SceneAnimationClock`); widgets and Reduce Motion never animate.
    public var sceneAnimationPaused: Bool {
        get { self[SceneAnimationPausedKey.self] }
        set { self[SceneAnimationPausedKey.self] = newValue }
    }
}

private struct SceneAnimationPausedKey: EnvironmentKey {
    static let defaultValue: Bool = false
}
