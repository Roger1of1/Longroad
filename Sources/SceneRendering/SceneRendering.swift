import SwiftUI

/// 场景渲染包的命名空间（规格 10.2 / 10.6 / 10.8 / 13）。
///
/// 依赖边界：SwiftUI、SceneEngine、VitalsCore。视图只读 `SceneParameters` 画图，不做语义计算。
/// 对外入口只有 `SceneView(parameters:context:)`；渲染实现经 `SceneRenderer` 抽象选择，现在是占位渲染器，
/// 规格 10.8 的分层手绘合成器就位后只换实现（替换点见 `SceneRendererRegistry`）。
///
/// 3.1.0（阶段 6）：旁白补位置与精神头（Task 2）；肢体动画时钟下沉到渲染层（Task 9，裁定 R-P6-6）——`LimbClock` 由 AppCore 迁入，
/// app 屏只按 `SceneSchedule` 取语义参数，`context.animatesLimbs` 为真时渲染实现自己驱动动画。
public enum SceneRendering {
    public static let version = "3.1.0"
}
