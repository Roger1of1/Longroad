import Foundation

/// 一句面向用户的话的两种语言（阶段 5 copy-en，裁定 R-P5-A2）。
///
/// 后端文案的唯一载体：只有这一个构造器，两种语言必须同时给出（漏一种是编译错误）；空串与占位符不配对由各区域的目录测试
///（`CopyRules.translationIssues`）兜住。模板里的占位符写作 `{名字}`（如 `{N}`），两种语言的占位符集合必须相同。
public struct LocalizedCopy: Sendable, Hashable {
    /// 美式英语。
    public let en: String
    /// 简体中文。
    public let zhHans: String

    public init(en: String, zhHans: String) {
        self.en = en
        self.zhHans = zhHans
    }

    /// 这一句在 `language` 下的文字。
    public func text(_ language: CopyLanguage) -> String {
        switch language {
        case .en: en
        case .zhHans: zhHans
        }
    }

    /// 代入占位符：`values` 的键是占位符名（不带花括号），如 `["N": "25"]`。没给的占位符原样保留（测试会查出来）。
    public func text(_ language: CopyLanguage, _ values: [String: String]) -> String {
        var result = text(language)
        for (name, value) in values.sorted(by: { $0.key < $1.key }) {
            result = result.replacingOccurrences(of: "{" + name + "}", with: value)
        }
        return result
    }
}
