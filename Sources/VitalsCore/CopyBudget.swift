import Foundation

/// 文案长度上限（规格 10.6、10.5；阶段 5 copy-en，裁定 R-P5-A1）。
///
/// 中文沿用规格：字幕小号 ≤ 12 字、中号 ≤ 20 字（按字素数，空格与数字都算）；成本句 ≤ 20 字（只数字母与数字）。
/// 英文按同一宽度换算：12 个汉字在字幕字体（SF Pro Bold 11 pt，`caption2` + `.bold()`）下宽 131.2 pt、20 个 218.8 pt；
/// 英文句子式文本实测 5.3–6.3 pt / 字符（中位约 5.9）→ 小号 ≤ 22、中号 ≤ 36 字符（含空格）。成本句只数字母与数字，
/// 拉丁字母约半个汉字宽 → ≤ 40。字幕模板另有宽度测试（CoreText 实测 ≤ 12 个汉字的宽度），字符数是运行时截断用的代理。
/// 实机核对见 `docs/field-validation.md`。
public enum CopyBudget: String, Sendable, CaseIterable {
    /// 字幕行 systemSmall（规格 10.6「≤ 12 字」）。动作、巩固句、系统状态句都按它写。
    case subtitleSmall
    /// 字幕行 systemMedium（规格 10.6「中号 ≤ 20 字」、8.5「≤ 20 汉字」）。周动作 W（周报正文，不上字幕行）按它写。
    case subtitleMedium
    /// 会话结束的成本句（规格 10.5「≤ 20 字」；只数字母与数字）。
    case costSentence

    /// 上限。
    public func limit(_ language: CopyLanguage) -> Int {
        switch (self, language) {
        case (.subtitleSmall, .zhHans): 12
        case (.subtitleSmall, .en): 22
        case (.subtitleMedium, .zhHans): 20
        case (.subtitleMedium, .en): 36
        case (.costSentence, .zhHans): 20
        case (.costSentence, .en): 40
        }
    }

    /// 按这一档的数法量长度：字幕按字素数（与组件截断同一数法）；成本句只数字母与数字（标点与空格不算）。
    public func length(of text: String) -> Int {
        switch self {
        case .subtitleSmall, .subtitleMedium:
            text.count
        case .costSentence:
            text.reduce(0) { count, character in count + ((character.isLetter || character.isNumber) ? 1 : 0) }
        }
    }

    /// `text` 在 `language` 下是否不超上限。
    public func fits(_ text: String, _ language: CopyLanguage) -> Bool {
        length(of: text) <= limit(language)
    }
}
