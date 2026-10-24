import SwiftUI

/// 场景渲染包的命名空间（规格 10.2 / 10.6 / 10.8 / 13）。
///
/// 依赖边界：SwiftUI、SceneEngine、VitalsCore。视图只读 `SceneParameters` 画图，不做语义计算。
/// 对外入口只有 `SceneView(parameters:context:)`；渲染实现经 `SceneRenderer` 抽象选择（替换点见 `SceneRendererRegistry`）：
/// the watercolor renderer since 24 October 2026 (D-UI-13), the placeholder as its fallback.
///
/// 3.1.0（阶段 6）：旁白补位置与精神头（Task 2）；肢体动画时钟下沉到渲染层（Task 9，裁定 R-P6-6）——`LimbClock` 由 AppCore 迁入，
/// app 屏只按 `SceneSchedule` 取语义参数，`context.animatesLimbs` 为真时渲染实现自己驱动动画。
///
/// 3.2.0 (24 October 2026, D-UI-13): the watercolor renderer draws every family (the illustrator's figure, watercolor sky,
/// hill, sun, cloud and rain from the package's resources); the placeholder is its fallback.
public enum SceneRendering {
    public static let version = "3.2.0"
}
