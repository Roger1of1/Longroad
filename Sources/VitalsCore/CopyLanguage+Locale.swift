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
}
