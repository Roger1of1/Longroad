import Foundation

extension CopyLanguage {
    /// 视图的环境 locale（阶段 6 裁定 R-P6-3）：语言取本值（en / zh-Hans），地区取设备地区（nil 时只有语言）。
    ///
    /// SwiftUI 的 `Text` 按环境 `\.locale` 查 String Catalog，后端句子按 `CopyLanguage` 渲染；设备首选语言不在 [en, zh-Hans] 里时
    /// 两者可能分岔，所以 app 与 widget 的根视图都注入它。日期与数字格式随地区。纯函数：不读 `Locale.current`。
    public func displayLocale(region: Locale.Region?) -> Locale {
        guard let region else { return Locale(identifier: rawValue) }
        return Locale(identifier: rawValue + "_" + region.identifier)
    }

    /// 同上，但在 `base`（根视图传 `Locale.current`）上**只换语言**：地区、日历与本人在系统里设的格式偏好（24 小时制、每周第一天、
    /// 度量衡）照旧。只按「语言 + 地区」新建 locale 会丢掉这些偏好——系统里开了 24 小时制的人会在 app 与组件里看到「3:30 PM」
    ///（阶段 6 收口跟进，2026-10-07）。app 与 widget 的根视图都注入它。纯函数：只读传入的 `base`。
    public func displayLocale(preservingPreferencesOf base: Locale) -> Locale {
        var components = Locale.Components(locale: base)
        // 地区在语言的那一组里（`languageComponents.region`），换语言时带过去。
        var language = Locale.Language.Components(identifier: rawValue)
        language.region = components.languageComponents.region ?? base.region
        components.languageComponents = language
        components.hourCycle = base.hourCycle
        components.firstDayOfWeek = base.firstDayOfWeek
        components.measurementSystem = base.measurementSystem
        return Locale(components: components)
    }
}
