import Foundation

/// 文案规则的判定函数（阶段 5 copy-en）：各区域的目录测试共用同一套口径，产品代码不调用它们。纯函数。
///
/// - 禁用词：`ForbiddenList` 三张表；英文按**整词**（含多词词组）不分大小写匹配——`treatment` 命中「treatment」，`retreat` 不中「treat」；
///   中文按子串。
/// - 翻译齐全：两种语言都非空、占位符集合相同（`translationIssues`）。
/// - 数字：模板去掉占位符后不含数字（规格 10.6「无数字原则」；数字只来自占位符代入的参数，裁定 R-P5-A9）。
public enum CopyRules {

    /// `text` 里命中的禁用词（按 `lists` 的顺序、表内顺序）；没有为空。
    public static func forbiddenHits(in text: String, language: CopyLanguage, lists: [ForbiddenList]) -> [String] {
        lists.flatMap { list in
            list.terms(language).filter { term in contains(term, in: text, language: language) }
        }
    }

    /// 三张表全部（动作、通知、字幕等「处处都禁」的文案用）。
    public static let allLists: [ForbiddenList] = ForbiddenList.allCases

    /// 模板里的占位符名（`{N}` → `N`），去重后升序。
    public static func placeholders(in template: String) -> [String] {
        var names = Set<String>()
        var current: String?
        for character in template {
            if character == "{" {
                current = ""
            } else if character == "}" {
                if let name = current, !name.isEmpty { names.insert(name) }
                current = nil
            } else if current != nil {
                current?.append(character)
            }
        }
        return names.sorted()
    }

    /// 目录里有问题的条目：某种语言为空（只含空白也算），或两种语言的占位符集合不同（占位符没翻过去等于参数丢了）。
    /// 返回「键: 原因」，没有问题为空。
    public static func translationIssues(_ entries: [CopyEntry]) -> [String] {
        var issues: [String] = []
        for entry in entries {
            for language in CopyLanguage.allCases where entry.copy.text(language).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                issues.append(entry.key + ": " + language.rawValue + " 为空")
            }
            let english = placeholders(in: entry.copy.en)
            let chinese = placeholders(in: entry.copy.zhHans)
            if english != chinese {
                issues.append(entry.key + ": 占位符不配对 en " + english.joined(separator: ",") + " / zh-Hans " + chinese.joined(separator: ","))
            }
        }
        let keys = entries.map(\.key)
        for key in Set(keys) where keys.filter({ $0 == key }).count > 1 {
            issues.append(key + ": 键重复")
        }
        return issues.sorted()
    }

    /// 去掉所有 `{…}` 占位符之后是否还含数字（十进制数字，Unicode Nd；汉字数词「一」「两」不算——它们是词，不是度量）。
    public static func containsDigitsOutsidePlaceholders(_ template: String) -> Bool {
        var inside = false
        for scalar in template.unicodeScalars {
            if scalar == "{" {
                inside = true
            } else if scalar == "}" {
                inside = false
            } else if !inside, CharacterSet.decimalDigits.contains(scalar) {
                return true
            }
        }
        return false
    }

    // MARK: - 视图字（String Catalog，阶段 6 Task 2）

    /// 值里的 printf 式格式说明符（`%@`、`%lld`、`%1$@`、`%2$lld`、`%.1f`……；`%%` 是字面百分号，不算），按出现顺序。
    /// SwiftUI 的插值 `Text("key \(x)")` 在目录里就是这种占位符（裁定 R-P6-27）。
    public static func formatSpecifiers(in text: String) -> [String] {
        text.matches(of: formatSpecifierPattern).map { String($0.output) }.filter { $0 != "%%" }
    }

    /// 去掉所有格式说明符（与字面 `%%`）之后是否还含数字（十进制数字，Unicode Nd）——视图字的无数字区域（`scene.*`、`focus.*`……）用：
    /// 「%lld min」不算有数字，「25 min」算；`%1$@` 里的 1 是位置，不是度量。与 `containsDigitsOutsidePlaceholders`（后端 `{N}` 模板）并列。
    public static func containsDigitsOutsideFormatSpecifiers(_ text: String) -> Bool {
        text.replacing(formatSpecifierPattern, with: "").unicodeScalars.contains { CharacterSet.decimalDigits.contains($0) }
    }

    /// printf 式说明符：可选位置（`n$`）、标志、宽度、精度、长度修饰、转换字符；或字面 `%%`。
    private static var formatSpecifierPattern: Regex<Substring> {
        /%%|%(?:\d+\$)?[-+#0]*\d*(?:\.\d+)?(?:hh|h|ll|l|q|L|z|t|j)?[@dDuUxXoOfFeEgGcCsSaAp]/
    }

    // MARK: - 内部

    private static func contains(_ term: String, in text: String, language: CopyLanguage) -> Bool {
        switch language {
        case .zhHans:
            // 中文句子里夹的拉丁缩写（ARL）不分大小写；`lowercased()` 不看区域设置。
            return text.lowercased().contains(term.lowercased())
        case .en:
            let haystack = words(of: text)
            let needle = words(of: term)
            guard !needle.isEmpty, haystack.count >= needle.count else { return false }
            for start in 0...(haystack.count - needle.count) where Array(haystack[start..<(start + needle.count)]) == needle {
                return true
            }
            return false
        }
    }

    /// 小写的词序列：字母与数字连成词，其余一律是分隔（撇号也是：「I'll」→「i」「ll」，不会命中「ill」）。
    private static func words(of text: String) -> [String] {
        var result: [String] = []
        var current = ""
        for character in text.lowercased() {
            if character.isLetter || character.isNumber {
                current.append(character)
            } else if !current.isEmpty {
                result.append(current)
                current = ""
            }
        }
        if !current.isEmpty { result.append(current) }
        return result
    }
}
