import SceneEngine
import SwiftUI

/// 场景渲染实现的抽象。`SceneView` 是唯一的对外入口，它经 `SceneRendererRegistry` 选一个实现、把参数交给它画。
///
/// 实现的契约（占位渲染器与以后的分层合成器都要守）：
/// - **只读** `SceneParameters` 画图，不做任何语义计算（阶段 3 计划 Global Constraints「UI 只读」）：
///   坡度、位置、投影、天气、体型、精神头、姿态、线稿态、不透明度一律来自参数；允许的计算只有几何插值。
/// - 不读时钟。唯一的例外是 `context.animatesLimbs` 为真（app 满屏、没开 Reduce Motion）：动画时钟归渲染器（阶段 6 裁定 R-P6-6，
///   美术接缝）——屏幕只按 `SceneSchedule` 取语义参数（`keyframePhase` 恒 0），肢体相位与走动段的连续位移
///  （`context.focusTimer?.travel` 的 `Travel.position(at:)`）由实现自己按时刻驱动。占位渲染器用 `TimelineView(.animation)` +
///   `LimbClock`；自带动画时钟与状态机的渲染器（骨骼动画类）用自己的，屏幕一行不改。`animatesLimbs` 为假时一帧不动。
/// - 计时进度只用 `ProgressView(timerInterval:countsDown:)`，**不显示任何数字**（规格 10.6「无数字原则」）。
/// - 按 `context.layers` 只画要求的层；`context.drawsMonochrome` 时整张画只用墨线一色，信息全靠形状。
/// - 小人视图挂 `.sceneFigureAnchor()`，调用方才能用 `.sceneFigureOverlay` 在小人身上放点击区。
/// - 画布铺满容器给的尺寸，天空画在场景内（StandBy 会移除容器背景，规格 10.6）。
public protocol SceneRenderer: Sendable {
    associatedtype Scene: View

    var kind: SceneRendererKind { get }

    @MainActor @ViewBuilder
    func scene(for parameters: SceneParameters, in context: SceneRenderContext, theme: SceneTheme) -> Scene
}
