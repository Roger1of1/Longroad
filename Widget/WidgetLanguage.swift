import Foundation
import VitalsCore
import WidgetCore

/// widget 进程的文案语言（阶段 5 copy-en，裁定 R-P5-A3）与视图语言环境（阶段 6 裁定 R-P6-3）：与 app 同一规则（`AppLanguage`
/// 与 app 根视图的 `\.locale`；规则在 `WidgetCore.WidgetLocale`，有测试），读扩展自己的 bundle。
/// 快照里的字（字幕、年龄行）由 app 按 app 的语言渲染；这里只管 widget 自己出的字（占位句、锁定句、坡度词、按钮、旁白、Live Activity 说明）
/// 与 SwiftUI 按环境 locale 查表、排日期的那一半。两个 bundle 声明同一组本地化（`CFBundleLocalizations`），「按 app 设语言」对
/// app 与它的扩展是同一个选择。组件与 Live Activity 的根经 `widgetLanguageEnvironment()` 一并注入两者。
enum WidgetLanguage {
    static let current: CopyLanguage = WidgetLocale.language(preferredLocalizations: Bundle.main.preferredLocalizations)

    /// 根视图注入的 `\.locale`：语言同 `current`，地区与本人的格式偏好（24 小时制等）取 `Locale.current`，每次现取，与 app 根视图相同。
    static var displayLocale: Locale {
        WidgetLocale.displayLocale(preferredLocalizations: Bundle.main.preferredLocalizations, preservingPreferencesOf: .current)
    }
}
