import SceneEngine
import SwiftUI

/// ─────────────────────────────────────────────────────────────────────────────
/// 替换点（全包唯一）。Since 24 October 2026 (D-UI-13) every family draws with `WatercolorRenderer`, the illustrator's figure
/// and the watercolor sky and hill. The placeholder renderer stays as its fallback: when the art cannot be read from the
/// package's resources (`WatercolorArt.isAvailable`), the picture is the placeholder rather than an empty frame.
/// `SceneView`、`SceneRenderContext` 与所有调用方（widget、app 屏）一行不改；可以按尺寸族逐个切换。
/// ─────────────────────────────────────────────────────────────────────────────
enum SceneRendererRegistry {

    /// 每个尺寸族用哪个实现。
    static func kind(for canvas: SceneCanvas) -> SceneRendererKind {
        switch canvas {
        case .systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular, .appScreen:
            .watercolor
        }
    }

    @MainActor @ViewBuilder
    static func scene(for parameters: SceneParameters, in context: SceneRenderContext, theme: SceneTheme) -> some View {
        switch kind(for: context.canvas) {
        case .watercolor where WatercolorArt.isAvailable:
            WatercolorRenderer().scene(for: parameters, in: context, theme: theme)
        case .placeholder, .watercolor:
            PlaceholderRenderer().scene(for: parameters, in: context, theme: theme)
        }
    }
}
