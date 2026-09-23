import CoreGraphics

/// 场景的显示尺寸族（规格 10.6「家族」表）：同一 `SceneParameters` 在每一族画出同一张画，只是构图不同。
///
/// `accessoryInline` 不在这里：它只能放一个 SF Symbol 加一行字（天气符号 + 坡度词），不画场景，
/// 由 widget 直接用 `SceneSymbols.weather(_:)` 与 `SceneVocabulary.slopeWord(_:)` 拼。
public enum SceneCanvas: String, Sendable, CaseIterable {
    /// 主屏小号：整个场景（坡、小人、天空、虚线）；StandBy 沿用它。
    case systemSmall
    /// 主屏中号：同一场景横向拉宽，路径更长、虚线投影完整。
    case systemMedium
    /// 锁屏矩形：坡 + 小人姿态快照 + 天气符号，单色。
    case accessoryRectangular
    /// 锁屏圆形：小人（精神头可读）+ 天气符号，单色。
    case accessoryCircular
    /// app 满屏：唯一有肢体动画、走动段连续位移的地方。
    case appScreen

    /// 锁屏家族：系统按 vibrant 单色渲染，画面只靠形状读（规格 10.6「着色模式与锁屏单色」）。
    public var isAccessory: Bool {
        switch self {
        case .accessoryRectangular, .accessoryCircular: true
        case .systemSmall, .systemMedium, .appScreen: false
        }
    }

    /// 参考尺寸（pt），只给 #Preview 与冒烟渲染用；实际尺寸由容器给，渲染按容器尺寸排版。
    /// 取 402 × 874 pt 机型（iPhone 17 Pro）在 HIG「Widgets」尺寸表里的值；appScreen 取整屏。
    public var referenceSize: CGSize {
        switch self {
        case .systemSmall: CGSize(width: 170, height: 170)
        case .systemMedium: CGSize(width: 364, height: 170)
        case .accessoryRectangular: CGSize(width: 172, height: 76)
        case .accessoryCircular: CGSize(width: 76, height: 76)
        case .appScreen: CGSize(width: 402, height: 874)
        }
    }
}
