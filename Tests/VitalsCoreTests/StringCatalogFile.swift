import Foundation

/// 仓库里的一份 Xcode String Catalog（`.xcstrings`）按键读出两种语言的值与状态（阶段 6 `UIStringCatalogTests`）。
/// 不做任何回退：没给的语言就是 nil（语义键的 en 必须显式，裁定 R-P6-2）。
struct StringCatalogFile {

    struct Unit: Equatable {
        let value: String
        let state: String
    }

    struct Entry {
        let key: String
        let en: Unit?
        let zhHans: Unit?
        let shouldTranslate: Bool
    }

    let sourceLanguage: String
    let entries: [String: Entry]

    /// 语义键的前缀（按车道分区，第 2 节；`home` 与 `detail` 是 Field Notebook 的读数区与详情页，D-UI-10 第 18 条）与键的正则
    ///（Task 2 的规则；SwiftUI 插值生成的格式说明符跟在空格后，裁定 R-P6-27）。与 `tools/strings.py` 的 `PREFIXES` 同一张表
    ///（`UIStringCatalogTests.toolListsMatchGuards` 核对）。
    static let prefixes = [
        "common", "root", "onboarding", "paywall", "locked", "scene", "focus", "landing", "settings", "methods", "widget", "home", "detail",
    ]
    static let stemPattern = "(?:" + prefixes.joined(separator: "|") + ")(?:\\.[A-Za-z0-9]+)+"
    static let specifierPattern = "%(?:\\d+\\$)?[-+#0]*\\d*(?:\\.\\d+)?(?:hh|h|ll|l|q|L|z|t|j)?[@dDuUxXoOfFeEgGcCsSaAp]"

    /// 以语义前缀开头的键（后面是空格或结束）。
    static func isSemantic(_ key: String) -> Bool {
        key.range(of: "^" + stemPattern + "(?=$| )", options: .regularExpression) != nil
    }

    /// 语义键的完整规则：前缀 + 点分段，可跟若干个「空格 + 格式说明符」。
    static func isWellFormedSemanticKey(_ key: String) -> Bool {
        key.range(of: "^" + stemPattern + "(?: " + specifierPattern + ")*$", options: .regularExpression) != nil
    }

    init(path: String, root: URL) throws {
        let data = try Data(contentsOf: root.appendingPathComponent(path))
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let source = object["sourceLanguage"] as? String,
              let strings = object["strings"] as? [String: Any] else {
            throw CocoaError(.fileReadCorruptFile)
        }
        sourceLanguage = source
        var entries: [String: Entry] = [:]
        for (key, value) in strings {
            let entry = value as? [String: Any] ?? [:]
            let localizations = entry["localizations"] as? [String: Any] ?? [:]
            func unit(_ language: String) -> Unit? {
                let localization = localizations[language] as? [String: Any]
                guard let stringUnit = Self.stringUnit(of: localization),
                      let value = stringUnit["value"] as? String, let state = stringUnit["state"] as? String else { return nil }
                return Unit(value: value, state: state)
            }
            entries[key] = Entry(
                key: key, en: unit("en"), zhHans: unit("zh-Hans"), shouldTranslate: entry["shouldTranslate"] as? Bool ?? true
            )
        }
        self.entries = entries
    }

    /// A localization's string unit: its `stringUnit`, or for a value with plural forms (`variations.plural`, 3 November 2026)
    /// the `other` form, which every language has and which carries the same placeholders; the checks run on it.
    static func stringUnit(of localization: [String: Any]?) -> [String: Any]? {
        if let unit = localization?["stringUnit"] as? [String: Any] { return unit }
        let plural = (localization?["variations"] as? [String: Any])?["plural"] as? [String: Any]
        return (plural?["other"] as? [String: Any])?["stringUnit"] as? [String: Any]
    }

    var semanticEntries: [Entry] {
        entries.values.filter { Self.isSemantic($0.key) }.sorted { $0.key < $1.key }
    }

    /// 键在源码里的字面量形状（正则，含两端引号）：格式说明符（`%@`、`%lld`、`%1$@`……）↔ 插值 `\(…)`。
    /// `paywall.price %@` ↔ `"paywall.price \(offer.displayPrice)"`；没有说明符的键就是它自己加引号。
    static func sourceLiteralPattern(forKey key: String) -> String {
        let specifier = try? NSRegularExpression(pattern: "%%|" + specifierPattern)
        let whole = NSRange(key.startIndex..., in: key)
        var parts: [String] = []
        var cursor = key.startIndex
        for match in specifier?.matches(in: key, range: whole) ?? [] {
            guard let range = Range(match.range, in: key), key[range] != "%%" else { continue }
            parts.append(NSRegularExpression.escapedPattern(for: String(key[cursor..<range.lowerBound])))
            cursor = range.upperBound
        }
        parts.append(NSRegularExpression.escapedPattern(for: String(key[cursor...])))
        return "\"" + parts.joined(separator: "\\\\\\(.+?\\)") + "\""
    }

    /// 源码里有没有这个键的字面量（`sourceLiteralPattern`）。
    static func appears(_ key: String, in source: String) -> Bool {
        source.range(of: sourceLiteralPattern(forKey: key), options: .regularExpression) != nil
    }
}
