import Foundation

/// 面向用户的文案语言（阶段 5 copy-en，裁定 R-P5-A3）。英文为主（美国 App Store），简体中文是完整的第二语言。
///
/// 语言是**显式输入**：每个进程只在边界上决定一次（app 的 `AppLanguage.current`、widget 的 `WidgetLanguage.current`，
/// 都是 `resolve(preferredLocalizations: Bundle.main.preferredLocalizations)`），之后作为参数一路传下去。纯包（动作、年龄、
/// 场景、会话、模型引擎）从不读 `Locale.current` 或 bundle 首选项——同一输入逐位同一输出。
///
/// `rawValue` 是 BCP 47 / `.lproj` 的语言标识符。
public enum CopyLanguage: String, Sendable, Codable, CaseIterable, Hashable {
    /// 美式英语（主语言，开发语言）。
    case en = "en"
    /// 简体中文。
    case zhHans = "zh-Hans"

    /// 认不出任何首选本地化时的语言：英文（美国首发，开发语言）。
    public static let fallback: CopyLanguage = .en

    /// 从首选本地化列表（`Bundle.main.preferredLocalizations`，按优先级）里取第一个认得的；都认不得 → `fallback`。
    ///
    /// 认法（大小写与 `_` / `-` 不敏感）：`en`、`en-*` → en；`zh-Hans`、`zh-Hans-*`、`zh-CN`、`zh-SG` → zhHans。
    /// 繁体（`zh-Hant`、`zh-TW`、`zh-HK`）不归到简体：bundle 里没有繁体，系统本来就不会把它排进首选本地化。
    public static func resolve(preferredLocalizations: [String]) -> CopyLanguage {
        for identifier in preferredLocalizations {
            if let language = recognized(identifier) { return language }
        }
        return fallback
    }

    /// 单个标识符 → 语言；认不得为 nil。
    static func recognized(_ identifier: String) -> CopyLanguage? {
        // 「@」之后是 locale 关键字（如 `zh-Hans_US@hours=h23`，`displayLocale(preservingPreferencesOf:)` 会带上），与语言无关。
        let base = identifier.split(separator: "@", maxSplits: 1).first.map(String.init) ?? identifier
        let normalized = base.lowercased().replacingOccurrences(of: "_", with: "-")
        if normalized == "en" || normalized.hasPrefix("en-") { return .en }
        if normalized == "zh-hans" || normalized.hasPrefix("zh-hans-") || normalized == "zh-cn" || normalized == "zh-sg" {
            return .zhHans
        }
        return nil
    }
}
