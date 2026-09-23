import Foundation

/// 场景分层：默认两层一起画。widget 在着色模式下要把小人单独标成 `.widgetAccentable()`（规格 10.6「小人用
/// `.widgetAccentable()` 与坡分离」），而本包不 import WidgetKit（依赖边界），所以由调用方叠两个 `SceneView`：
/// 一个只画 `.backdrop`，一个只画 `.figure` 并加 `.widgetAccentable()`。两层坐标一致，叠起来与 `.all` 同一张画。
public struct SceneLayers: OptionSet, Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    /// 天空、天气、坡、投影虚线、专注计时细线。
    public static let backdrop = SceneLayers(rawValue: 1 << 0)
    /// 小人（含背包、拄杖等随身物）。
    public static let figure = SceneLayers(rawValue: 1 << 1)

    public static let all: SceneLayers = [.backdrop, .figure]
}
