import SwiftUI

/// 场景渲染包的命名空间（规格 10.2 / 10.6 / 13）。
///
/// 依赖边界：SwiftUI、SceneEngine、VitalsCore。视图只读 `SceneParameters` 画图，不做语义计算。
/// 本任务只立包，主题令牌、骨架、Canvas 渲染由 Task 13 填。
public enum SceneRendering {
    public static let version = "3.0.0"
}
