import Foundation

/// How the app screen's picture is composed in its canvas (product v3, 13 November 2026). Only `SceneCanvas.appScreen` has more
/// than one: every widget family is composed as it always was, whatever this says.
public enum SceneComposition: String, Sendable, CaseIterable {
    /// Home's picture in its torn-edge frame (386 x 428 pt), the scene laid out inside `SceneLayoutInsets`: the picture of
    /// 3.20.0, drawn exactly as before.
    case framed
    /// The picture fills the screen (the scene Home): the washes run to every edge, the ground line sits at 0.75 of the
    /// height (0.707 until 3.27.0; higher where it keeps its room over the foot), the child stands 0.224 of the height tall, and
    /// the top 0.29 of the height is left to the sentence the host sets on the sky (`SceneLayoutMetrics.FullScreen`). The host
    /// reads where things are from `SceneGeometry`.
    case fullScreen
}
