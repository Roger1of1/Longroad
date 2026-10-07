import Foundation
import VitalsCore

/// widget 进程的文案语言与视图语言环境（阶段 5 R-P5-A3、阶段 6 R-P6-3），与 app 同一规则：
/// - 文案语言 = `CopyLanguage.resolve(preferredLocalizations:)`（app 的 `AppLanguage.current` 同一个调用）；
/// - 环境 `\.locale` = 该语言 + 设备地区（app 根视图注入的 `AppLanguage.current.displayLocale(region:)` 同一个函数）。
///
/// widget target 的 `WidgetLanguage` 只把 `Bundle.main.preferredLocalizations` 与 `Locale.current.region` 交给这里；规则放在包里，
/// `swift test` 才核对得到「同一组首选语言，组件与 app 得同一种语言、同一个 locale」。两边语言一致，SwiftUI 按 locale 查的
/// String Catalog 与按 `CopyLanguage` 渲染的后端句子（`WidgetCopy`、场景词汇）就不会一半中文一半英文。
public enum WidgetLocale {

    /// widget 自己出的字（占位句、锁定句、坡度词、按钮、旁白、Live Activity 说明）的语言。
    public static func language(preferredLocalizations: [String]) -> CopyLanguage {
        CopyLanguage.resolve(preferredLocalizations: preferredLocalizations)
    }

    /// 组件与 Live Activity 根视图注入的 `\.locale`：语言取 `language(preferredLocalizations:)`，地区取设备地区（日期与数字格式随地区）。
    public static func displayLocale(preferredLocalizations: [String], region: Locale.Region?) -> Locale {
        language(preferredLocalizations: preferredLocalizations).displayLocale(region: region)
    }

    /// 组件与 Live Activity 实际注入的 `\.locale`：在 `base`（`Locale.current`）上只换语言，地区与本人的格式偏好（24 小时制等）照旧——
    /// 与 app 根视图同一个函数（`CopyLanguage.displayLocale(preservingPreferencesOf:)`）。
    public static func displayLocale(preferredLocalizations: [String], preservingPreferencesOf base: Locale) -> Locale {
        language(preferredLocalizations: preferredLocalizations).displayLocale(preservingPreferencesOf: base)
    }
}
