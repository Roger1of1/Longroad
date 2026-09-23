import SwiftUI

/// 小人在场景里的外框（渲染实现用 `.sceneFigureAnchor()` 挂上，调用方用 `.sceneFigureOverlay` 取）。
/// 换渲染实现时小人画在哪由实现决定，点击区跟着走，调用方不必知道几何。
struct SceneFigureAnchorKey: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}

extension View {

    /// 渲染实现内部用：把这个视图的外框登记为「小人」。
    func sceneFigureAnchor() -> some View {
        anchorPreference(key: SceneFigureAnchorKey.self, value: .bounds) { $0 }
    }

    /// 在场景里小人所在的矩形上叠一层——点小人出年龄行的点击区（规格 10.2「点一下小人」）：
    ///
    ///     SceneView(parameters: p, context: .widget(.systemSmall))
    ///         .sceneFigureOverlay { _ in
    ///             Button(intent: ShowAgeLineIntent()) { Color.clear.contentShape(.rect) }
    ///                 .buttonStyle(.plain)
    ///         }
    ///
    /// 闭包拿到小人外框（本视图坐标系），返回的视图被放到这个外框上、尺寸与之相同。场景里没有小人层时不叠任何东西。
    public func sceneFigureOverlay<Overlay: View>(
        @ViewBuilder _ overlay: @escaping (CGRect) -> Overlay
    ) -> some View {
        overlayPreferenceValue(SceneFigureAnchorKey.self) { anchor in
            GeometryReader { proxy in
                if let anchor {
                    let rect = proxy[anchor]
                    overlay(rect)
                        .frame(width: rect.width, height: rect.height)
                        .position(x: rect.midX, y: rect.midY)
                }
            }
        }
    }
}
