import SwiftUI

/// 界面控件的强调色（按钮、进度条、开关、链接）统一取色板的墨线，替代系统蓝。
///
/// 规格 10.8：珊瑚红全画面只出现一处，永远在人身上或人手里——所以控件不能用珊瑚红，也不能留系统蓝（色板外的颜色）。
/// 墨线在浅色下是深灰蓝墨色、深色下是暖白，两套都对纸色底 ≥ 4.5:1（`SceneThemeTests` 按 WCAG 相对亮度核对）。
/// 组件的根视图（`SceneWidget`）挂一次 `.sceneTint()`，下游控件经 `.tint` 环境继承。app 根视图改用钢笔蓝（`NotebookColor.pen`），
/// Live Activity 与灵动岛直接用 Field Notebook 的令牌（D-UI-9），都不再挂它。
public struct SceneTintModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    public init() {}

    public func body(content: Content) -> some View {
        content.tint(Self.tint(for: colorScheme).color)
    }

    /// 某配色方案下的强调色（供测试与非视图场景取值）。
    nonisolated public static func tint(for colorScheme: ColorScheme) -> SceneColor {
        SceneTheme.resolve(colorScheme).ink
    }
}

extension View {
    /// 控件强调色取色板墨线（见 `SceneTintModifier`）。
    public func sceneTint() -> some View {
        modifier(SceneTintModifier())
    }
}
