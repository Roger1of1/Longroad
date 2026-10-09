import SceneRendering
import SwiftUI
import VitalsCore

extension View {
    /// widget 进程里两套字同一种语言（阶段 5 R-P5-A3、阶段 6 R-P6-3）：`\.copyLanguage` 给场景旁白（`SceneView` 读它），
    /// `\.locale` 给 SwiftUI 查 String Catalog 与排日期（`Text(_:style:)`，如 Live Activity 的「Rain at 3:30 PM」）。
    /// 组件的根、Live Activity 锁屏视图与灵动岛的每个区域各挂一次（灵动岛的 `DynamicIsland` 不是视图，环境只能逐区注入）。
    func widgetLanguageEnvironment() -> some View {
        environment(\.copyLanguage, WidgetLanguage.current)
            .environment(\.locale, WidgetLanguage.displayLocale)
    }
}
