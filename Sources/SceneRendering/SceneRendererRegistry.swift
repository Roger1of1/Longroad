import SceneEngine
import SwiftUI

/// ─────────────────────────────────────────────────────────────────────────────
/// 替换点（全包唯一）：规格 10.8 的分层手绘合成器就位后——
///   1. 新写一个 `struct LayeredRenderer: SceneRenderer`（资产选层叠加、相邻体型交叉淡入），
///   2. `SceneRendererKind` 加 `case layered`，
///   3. 把下面 `kind(for:)` 对应的尺寸族改成 `.layered`，`scene(...)` 的 `switch` 加一个分支。
/// `SceneView`、`SceneRenderContext` 与所有调用方（widget、app 屏）一行不改；可以按尺寸族逐个切换
///（例如主屏两族先上真美术，锁屏单色族暂留占位）。
/// ─────────────────────────────────────────────────────────────────────────────
enum SceneRendererRegistry {

    /// 每个尺寸族用哪个实现。
    static func kind(for canvas: SceneCanvas) -> SceneRendererKind {
        switch canvas {
        case .systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular, .appScreen:
            .placeholder
        }
    }

    @MainActor @ViewBuilder
    static func scene(for parameters: SceneParameters, in context: SceneRenderContext, theme: SceneTheme) -> some View {
        switch kind(for: context.canvas) {
        case .placeholder:
            PlaceholderRenderer().scene(for: parameters, in: context, theme: theme)
        }
    }
}
