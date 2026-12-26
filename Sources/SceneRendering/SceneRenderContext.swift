import Foundation

/// 画一张画时，参数之外的「在哪儿画、能不能动」（规格 10.2「组件里不做肢体动画」、10.6 家族表）。
///
/// The time of day the painted picture is lit at is here (`daylight`, D-UI-17); the appearance is not: it only colours a full
/// sketch on the page and monochrome pictures.
/// 深浅色不在这里：`SceneView` 从 `@Environment(\.colorScheme)` 取；Reduce Motion 同样从环境取，
/// 开启时 `resolved(reduceMotion:)` 把肢体动画与连续位移一并关掉（规格 10.2「Reduce Motion 开启时 app 内也只画快照」）。
public struct SceneRenderContext: Sendable, Equatable {
    /// 显示尺寸族。
    public var canvas: SceneCanvas
    /// 是否允许肢体动画与走动段的连续位移：组件 false、app 满屏 true。为真时由渲染实现自己驱动动画时钟（阶段 6 裁定 R-P6-6）。
    public var animatesLimbs: Bool
    /// 专注中此刻所在段的计时区间（`SceneFocusTimer.current(in:at:)`）；不在会话里为 nil。
    public var focusTimer: SceneFocusTimer?
    /// When the focus session shown last ended (`FocusSessionState.end`); nil while one runs or when none has ended. With limb
    /// animation (the app screen), a walking figure stretches from that moment and then walks on (Roger, 30 October 2026; the
    /// watercolor renderer's `RigPoseSource`): the frames follow from this moment and the clock alone, so every view of the
    /// scene shows the same stretch. A moment long past is harmless (the figure only walks). Widgets and Reduce Motion draw the
    /// still and ignore it.
    public var focusEnd: Date?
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
    /// The light of the local time of day the picture is painted in (UI decision D-UI-17, 9 November 2026; `SceneDaylight`): the
    /// app passes its clock's moment (Home redraws each minute), a widget its entry's date. Default `.day`, the painting as
    /// painted (previews, the onboarding example).
    public var daylight: SceneDaylight
    /// How the app screen's picture is composed (product v3): `.framed`, the default, is Home's picture in its frame as it was;
    /// `.fullScreen` fills the screen, the close-ups head the pages behind it (`SceneComposition`). Ignored by every other family.
    public var composition: SceneComposition
    /// The screen's bottom safe-area inset (pt), for the full-screen composition only: the ground's low end keeps room over the
    /// foot, whose top follows from it and fixed metrics (`SceneLayoutMetrics.FullScreen.footTop`). Known before the first frame;
    /// never a measure taken at run time. Ignored by the framed picture and every widget family. Default 0.
    public var screenBottomInset: CGFloat

    public init(
        canvas: SceneCanvas,
        animatesLimbs: Bool,
        focusTimer: SceneFocusTimer? = nil,
        focusEnd: Date? = nil,
        monochrome: Bool = false,
        layers: SceneLayers = .all,
        layoutInsets: SceneLayoutInsets = .zero,
        sketchesOnPage: Bool = false,
        daylight: SceneDaylight = .day,
        composition: SceneComposition = .framed,
        screenBottomInset: CGFloat = 0
    ) {
        self.canvas = canvas
        self.animatesLimbs = animatesLimbs
        self.focusTimer = focusTimer
        self.focusEnd = focusEnd
        self.monochrome = monochrome
        self.layers = layers
        self.layoutInsets = layoutInsets
        self.sketchesOnPage = sketchesOnPage
        self.daylight = daylight
        self.composition = composition
        self.screenBottomInset = screenBottomInset
    }

    /// 组件：不做肢体动画。`daylight`: the light at the entry's date (D-UI-17). `composition`: `.living` for the widget in which he lives.
    public static func widget(
        _ canvas: SceneCanvas,
        focusTimer: SceneFocusTimer? = nil,
        monochrome: Bool = false,
        layers: SceneLayers = .all,
        daylight: SceneDaylight = .day,
        composition: SceneComposition = .framed
    ) -> SceneRenderContext {
        SceneRenderContext(
            canvas: canvas, animatesLimbs: false, focusTimer: focusTimer, monochrome: monochrome, layers: layers, daylight: daylight,
            composition: composition
        )
    }

    /// app 满屏：允许肢体动画（Reduce Motion 仍会关掉）。`focusEnd`: when the focus session shown last ended, for the stretch
    /// that follows it (`focusEnd`). `layoutInsets`: where the scene sits inside the picture's frame (Home's picture painted on
    /// the page, D-UI-14 P1). `sketchesOnPage`: a full sketch is drawn on the page behind the picture (Home). `daylight`: the
    /// light of the moment shown (D-UI-17).
    public static func appScreen(
        focusTimer: SceneFocusTimer? = nil, focusEnd: Date? = nil, layoutInsets: SceneLayoutInsets = .zero,
        sketchesOnPage: Bool = false, daylight: SceneDaylight = .day
    ) -> SceneRenderContext {
        SceneRenderContext(
            canvas: .appScreen, animatesLimbs: true, focusTimer: focusTimer, focusEnd: focusEnd, layoutInsets: layoutInsets,
            sketchesOnPage: sketchesOnPage, daylight: daylight
        )
    }

    /// The app screen's picture over the whole screen (the scene Home, product v3): limbs animate, nothing is inset, the washes
    /// run to every edge (`SceneComposition.fullScreen`). `focusEnd` and `daylight` as in `appScreen`. `screenBottomInset`: the
    /// screen's bottom safe-area inset (the picture and the host's geometry must be given the same).
    public static func appFullScreen(
        focusTimer: SceneFocusTimer? = nil, focusEnd: Date? = nil, daylight: SceneDaylight = .day, screenBottomInset: CGFloat = 0
    ) -> SceneRenderContext {
        SceneRenderContext(
            canvas: .appScreen, animatesLimbs: true, focusTimer: focusTimer, focusEnd: focusEnd, daylight: daylight,
            composition: .fullScreen, screenBottomInset: screenBottomInset
        )
    }

    /// A page's header (`SceneComposition.closeRoad` and its neighbours, D-UI-28): the app's picture close up, limbs moving.
    /// `layoutInsets`: the stretch of the day the sky's piece stands in the middle of (`SceneComposition.closeSky`). `sketchesOnPage` and
    /// `daylight` as in `appScreen`.
    public static func closeUp(
        _ composition: SceneComposition, layers: SceneLayers = .all, layoutInsets: SceneLayoutInsets = .zero, sketchesOnPage: Bool = false,
        daylight: SceneDaylight = .day
    ) -> SceneRenderContext {
        SceneRenderContext(
            canvas: .appScreen, animatesLimbs: true, layers: layers, layoutInsets: layoutInsets, sketchesOnPage: sketchesOnPage,
            daylight: daylight, composition: composition
        )
    }

    /// 实际是否单色：调用方要求，或锁屏家族。
    public var drawsMonochrome: Bool { monochrome || canvas.isAccessory }

    /// `SceneView` 读完环境后交给渲染实现的上下文：Reduce Motion 开启时不动。The device critically hot (`energy`, its frame
    /// rate `.still`) is the same: the settled still, drawn once. The reduced rate keeps the animation; the clock reads it.
    public func resolved(reduceMotion: Bool, energy: SceneEnergy = .normal) -> SceneRenderContext {
        var copy = self
        copy.animatesLimbs = animatesLimbs && !reduceMotion && energy.frameRate.animates
        return copy
    }
}
