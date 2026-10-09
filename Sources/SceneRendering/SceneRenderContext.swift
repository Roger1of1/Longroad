import Foundation

/// 画一张画时，参数之外的「在哪儿画、能不能动」（规格 10.2「组件里不做肢体动画」、10.6 家族表）。
///
/// 深浅色不在这里：`SceneView` 从 `@Environment(\.colorScheme)` 取；Reduce Motion 同样从环境取，
/// 开启时 `resolved(reduceMotion:)` 把肢体动画与连续位移一并关掉（规格 10.2「Reduce Motion 开启时 app 内也只画快照」）。
public struct SceneRenderContext: Sendable, Equatable {
    /// 显示尺寸族。
    public var canvas: SceneCanvas
    /// 是否允许肢体动画与走动段的连续位移：组件 false、app 满屏 true。为真时由渲染实现自己驱动动画时钟（阶段 6 裁定 R-P6-6）。
    public var animatesLimbs: Bool
    /// 专注中此刻所在段的计时区间（`SceneFocusTimer.current(in:at:)`）；不在会话里为 nil。
    public var focusTimer: SceneFocusTimer?
    /// 着色模式（accented）或其它只允许单色的场合由调用方置 true；锁屏家族无论如何都单色。
    public var monochrome: Bool
    /// 画哪几层（默认全部）；见 `SceneLayers`。
    public var layers: SceneLayers

    public init(
        canvas: SceneCanvas,
        animatesLimbs: Bool,
        focusTimer: SceneFocusTimer? = nil,
        monochrome: Bool = false,
        layers: SceneLayers = .all
    ) {
        self.canvas = canvas
        self.animatesLimbs = animatesLimbs
        self.focusTimer = focusTimer
        self.monochrome = monochrome
        self.layers = layers
    }

    /// 组件：不做肢体动画。
    public static func widget(
        _ canvas: SceneCanvas,
        focusTimer: SceneFocusTimer? = nil,
        monochrome: Bool = false,
        layers: SceneLayers = .all
    ) -> SceneRenderContext {
        SceneRenderContext(canvas: canvas, animatesLimbs: false, focusTimer: focusTimer, monochrome: monochrome, layers: layers)
    }

    /// app 满屏：允许肢体动画（Reduce Motion 仍会关掉）。
    public static func appScreen(focusTimer: SceneFocusTimer? = nil) -> SceneRenderContext {
        SceneRenderContext(canvas: .appScreen, animatesLimbs: true, focusTimer: focusTimer)
    }

    /// 实际是否单色：调用方要求，或锁屏家族。
    public var drawsMonochrome: Bool { monochrome || canvas.isAccessory }

    /// `SceneView` 读完环境后交给渲染实现的上下文：Reduce Motion 开启时不动。
    public func resolved(reduceMotion: Bool) -> SceneRenderContext {
        var copy = self
        copy.animatesLimbs = animatesLimbs && !reduceMotion
        return copy
    }
}
