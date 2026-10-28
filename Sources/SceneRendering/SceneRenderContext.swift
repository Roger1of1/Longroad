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
    /// Where the scene is laid out inside the canvas (default: the whole canvas; Home's picture insets it, D-UI-14 P1). See
    /// `SceneLayoutInsets`.
    public var layoutInsets: SceneLayoutInsets
    /// The picture lies on a page that may show through it (Home's picture on the pad, D-UI-15): when nothing in it is painted
    /// (a full sketch, `SceneParameters.paintsWash` false), its blank sky is left clear, so the pencil is drawn on the page
    /// itself instead of on a block of the theme's paper. Default false: a widget keeps its sky in the picture, since StandBy
    /// and tinted modes remove the container background (spec 10.6).
    public var sketchesOnPage: Bool

    public init(
        canvas: SceneCanvas,
        animatesLimbs: Bool,
        focusTimer: SceneFocusTimer? = nil,
        monochrome: Bool = false,
        layers: SceneLayers = .all,
        layoutInsets: SceneLayoutInsets = .zero,
        sketchesOnPage: Bool = false
    ) {
        self.canvas = canvas
        self.animatesLimbs = animatesLimbs
        self.focusTimer = focusTimer
        self.monochrome = monochrome
        self.layers = layers
        self.layoutInsets = layoutInsets
        self.sketchesOnPage = sketchesOnPage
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

    /// app 满屏：允许肢体动画（Reduce Motion 仍会关掉）。`layoutInsets`: where the scene sits inside the picture's frame (Home's
    /// picture painted on the page, D-UI-14 P1). `sketchesOnPage`: a full sketch is drawn on the page behind the picture (Home).
    public static func appScreen(
        focusTimer: SceneFocusTimer? = nil, layoutInsets: SceneLayoutInsets = .zero, sketchesOnPage: Bool = false
    ) -> SceneRenderContext {
        SceneRenderContext(
            canvas: .appScreen, animatesLimbs: true, focusTimer: focusTimer, layoutInsets: layoutInsets, sketchesOnPage: sketchesOnPage
        )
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
