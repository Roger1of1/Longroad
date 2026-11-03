import SwiftUI

/// Which renderer draws the app screen's moving figure (the GPU mesh plan, docs/research/2026-11-01-gpu-mesh-and-pacing-plan.md,
/// "Rollout", step 1; phase P2):
///
/// - `canvas` (the default, and all a Release build ever has): the strips in a `Canvas` on `SceneAnimationClock`'s
///   `TimelineView`, as since 28 October 2026.
/// - `metal`: the fixed meshes (`FigureMesh`) drawn with Metal into a `CAMetalLayer`, on a `CADisplayLink` at Roger's 30 fps
///   cap, posed at each frame's target time (`FigureMetalLayer`, `FigureMetalView`). Only the moving, opaque, coloured figure on
///   an iPhone or iPad with Metal (Home's walk, the stretch, the actions' stage, and the drawn pose until it holds); widgets,
///   Reduce Motion, sketches, silhouettes, the reading book and every still stay on `canvas`, and so does any device without
///   Metal. The `TimelineView` does not run while the display link draws.
///
/// Only the app's DEBUG launch argument sets `metal` (`-DVFigureRenderer metal`, `DebugLaunchScreen.figureRenderer`, read under
/// `#if DEBUG`, put on Home's picture with `.environment(\.sceneFigureRenderer, …)`). The type is in every build as inert data,
/// as `SceneFigurePreview` is, so the app's DEBUG code does not depend on how Xcode configures the package.
public enum SceneFigureRenderer: String, Sendable, CaseIterable {
    case canvas
    case metal
}

/// The environment's figure renderer, `canvas` by default.
struct SceneFigureRendererKey: EnvironmentKey {
    static let defaultValue: SceneFigureRenderer = .canvas
}

extension EnvironmentValues {
    /// Which renderer draws the app screen's moving figure (`SceneFigureRenderer`): `canvas` unless the app's DEBUG launch
    /// argument `-DVFigureRenderer metal` set it.
    public var sceneFigureRenderer: SceneFigureRenderer {
        get { self[SceneFigureRendererKey.self] }
        set { self[SceneFigureRendererKey.self] = newValue }
    }
}
