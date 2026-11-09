import SceneEngine
import SwiftUI

/// 占位渲染器：SF Symbols + 几何线条，**诚实表达六个参数，不假装是成品美术**（Task 13 占位版，2026-09-23）。
///
/// - 坡度：坡线按 `SlopeTier.degrees` 的真实屏幕角度画，四档可分辨（`PlaceholderLayout`）。
/// - 位置：小人脚踩在坡线上 u 处；前方一条淡虚线到投影终点 û。
/// - 姿态：五个不同的 SF Symbol（`SceneTheme.Placeholder.figureSymbol`）。
/// - 体型与精神头：符号的缩放、倾斜、不透明度粗略表达（`PlaceholderFigureStyle`，占位）。
/// - 天气：晴 / 多云 / 雨三个 SF Symbol 放在天空右上角；天空空白时不画。
/// - 线稿态：坡面虚线且不填色、天空空白、小人淡而只画一半。
/// - 肢体动画（阶段 6 裁定 R-P6-6）：`context.animatesLimbs` 为真时自己驱动——小人层用 `TimelineView(.animation)` 按时刻取
///   `LimbClock` 的相位与走动段的连续位移；屏幕只给语义参数（`keyframePhase` 恒 0）。Reduce Motion 已由 `SceneView` 的
///   `context.resolved(reduceMotion:)` 关掉，组件的上下文本来就不动。
///
/// Since 24 October 2026 (D-UI-13) the watercolor renderer draws every family; this one is its fallback when the art cannot
/// be read, and `PlaceholderLayout` and `PlaceholderPalette` are the geometry and colour decisions both renderers share
/// (替换点见 `SceneRendererRegistry`).
struct PlaceholderRenderer: SceneRenderer {
    var kind: SceneRendererKind { .placeholder }

    /// 这一张画是否由占位渲染器自己的时钟驱动（肢体相位与走动段位移）：只看上下文的标志——app 满屏为真，组件与 Reduce Motion
    ///（`resolved(reduceMotion: true)` 之后）为假。
    static func drivesLimbClock(in context: SceneRenderContext) -> Bool {
        context.animatesLimbs
    }

    /// A painted picture is drawn in the time of day's theme, as the watercolor renderer's is (`SceneTheme.picture`, D-UI-17).
    @MainActor
    func scene(for parameters: SceneParameters, in context: SceneRenderContext, theme: SceneTheme) -> PlaceholderSceneView {
        let picture: SceneTheme = SceneTheme.picture(
            theme, parameters: parameters, monochrome: context.drawsMonochrome, daylight: context.daylight
        )
        return PlaceholderSceneView(parameters: parameters, context: context, theme: picture)
    }
}
