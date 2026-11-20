import Foundation
import Testing
import VitalsCore

/// 阶段 6 Task 2（第 4 节「完整性测试」，裁定 R-P6-2）：视图字走 `Shared/Localizable.xcstrings` 的**语义键**。这里守六条：
/// 目录里语义键两种语言齐全且 en 显式、占位符成对、没有死键、过禁用表、无数字区域无数字、无感叹号与 emoji；
/// 源码里本地化初始化器的字面量都是目录里的语义键、字面量无中日韩字符（注释、`#Preview`、`App/Debug/` 与 Logger 消息除外）。
///
/// 棘轮：阶段 6 期间 `tools/ui-strings-legacy.txt` 列着尚未重建的旧文件、豁免源码的两条；收口（T14，2026-10-07）时清单已空、文件删掉，
/// 此后没有任何豁免（`legacyListRemoved` 守着它不再回来）。
///
/// 已知盲区（源码两条只看字面量）：动态拼的键（`LocalizedStringKey(变量)`、返回 `LocalizedStringKey` 的计算属性与 `switch`、
/// 三元表达式里的第二个字面量）不经初始化器上下文，不查「是不是语义键」；它们的键仍受「没有死键」与目录规则约束。
@Suite("视图字串目录与源码守门")
struct UIStringCatalogTests {

    static let catalogPath = "Shared/Localizable.xcstrings"
    /// 「没有死键」扫的源码目录。
    static let keySourceFolders = ["App", "Shared", "Widget", "Sources/AppPresentation"]
    /// 「无中日韩字符」扫的源码目录（第 4 节第 4 条）。
    static let cjkSourceFolders = ["App", "Widget", "Sources/AppPresentation"]
    /// 调试页（DEBUG）中文允许（R-P6-2）。
    static let debugFolder = "App/Debug/"
    /// The drawn-figure widget prototype (D-UI-21): built into the Internal and Beta widgets only (project.yml excludes it from
    /// Release, the release harness checks), its names and diagnostic line in both languages in code by design, so Release's
    /// catalog carries none of them (the outside review's W-2 and A-38, 20 November 2026). Exempt from the CJK literal scan.
    static let prototypeFolder = "Widget/DrawnFigure/"
    /// 值里除格式说明符外不许有数字的区域（第 4 节第 6 条；规格 10.6 无数字原则）。
    static let noDigitPrefixes = ["scene.", "focus.", "landing.", "widget.", "onboarding.tour."]
    /// 英文句首大写（D-UI-10 第 18 条）的例外：跟在数后面的单位（显式清单，加单位键要同时加进 `tools/strings.py` 的 `LOWERCASE_START_KEYS`）
    /// 与以小写字母开头的专有名词。以占位符开头的值（句首是数或日期）另判。
    static let lowercaseStartKeys = [
        "detail.unit.bpm", "focus.endSheet.unit.bpm", "focus.endSheet.unit.minutes", "home.unit.hours", "home.unit.minutes", "home.unit.ms",
        "home.unit.steps", "home.unit.years", "paywall.price.once", "paywall.terms.daysUnit", "settings.rhythm.minUnit",
        "scene.why.clause.clearUntil %@", "scene.why.clause.clear", "scene.why.clause.fadingAfternoon", "scene.why.clause.fading", "scene.why.clause.low",
    ]
    static let lowercaseStartWords = ["iPhone"]
    /// 本地化初始化器（第 4 节第 3 条）：开引号前的代码以这些结尾。不带点的名字前面不许是标识符字符（`Link(` 不中 `NavigationLink(`）。
    static let localizedInitializers = [
        "Text(", "Button(", "Label(", "Toggle(", "Section(", "LabeledContent(", "NavigationLink(", "Link(", "TextField(", "SecureField(",
        "Picker(", "Stepper(", "ShareLink(", "ProgressView(", ".navigationTitle(", ".accessibilityLabel(", ".accessibilityHint(",
        ".accessibilityAction(named:", ".confirmationDialog(", ".alert(", "LocalizedStringKey(", "LocalizedStringResource(",
        "String(localized:",
    ]

    static func catalog() throws -> StringCatalogFile {
        try StringCatalogFile(path: catalogPath, root: RepositorySources.root)
    }

    /// 中日韩统一表意文字（含扩展 A、兼容）、假名、谚文、中日韩标点与全角形式。
    static func containsCJK(_ text: String) -> Bool {
        text.unicodeScalars.contains { scalar in
            switch scalar.value {
            case 0x3000...0x303F, 0x3040...0x30FF, 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xAC00...0xD7AF, 0xF900...0xFAFF, 0xFF00...0xFFEF: true
            default: false
            }
        }
    }

    static func hasEmoji(_ text: String) -> Bool {
        text.unicodeScalars.contains { $0.properties.isEmojiPresentation || $0.value == 0xFE0F }
    }

    /// 开引号前的代码是不是某个本地化初始化器。
    static func isLocalizedInitializer(_ context: String) -> Bool {
        localizedInitializers.contains { name in
            guard context.hasSuffix(name) else { return false }
            if name.hasPrefix(".") { return true }
            let before = context.dropLast(name.count).last
            return before.map { !($0.isLetter || $0.isNumber || $0 == "_") } ?? true
        }
    }

    // MARK: - 目录

    @Test("目录：语义键两种语言 translated 且 en 显式（en 缺时不许退回键本身）；键合规则")
    func semanticKeysAreTranslatedWithExplicitEnglish() throws {
        let catalog = try Self.catalog()
        #expect(catalog.sourceLanguage == "en")
        #expect(!catalog.semanticEntries.isEmpty, "目录里应当已有语义键（common.*、root.*）")
        for entry in catalog.semanticEntries {
            #expect(StringCatalogFile.isWellFormedSemanticKey(entry.key), "键不合规则：\(entry.key)")
            #expect(entry.shouldTranslate, "\(entry.key)：语义键都要翻译")
            for (language, unit) in [("en", entry.en), ("zh-Hans", entry.zhHans)] {
                #expect(unit?.state == "translated", "\(entry.key)：\(language) 缺或不是 translated")
                let value = (unit?.value ?? "").trimmingCharacters(in: .whitespaces)
                #expect(value.isEmpty == false, "\(entry.key)：\(language) 为空")
            }
        }
    }

    @Test("目录：占位符两种语言成对（%@、%lld、%1$@、%2$lld），且与键里的说明符同型")
    func placeholdersArePaired() throws {
        for entry in try Self.catalog().semanticEntries {
            let english = CopyRules.formatSpecifiers(in: entry.en?.value ?? "")
            let chinese = CopyRules.formatSpecifiers(in: entry.zhHans?.value ?? "")
            #expect(english.sorted() == chinese.sorted(), "\(entry.key)：en \(english) / zh-Hans \(chinese)")
            let unpositioned = { (specifiers: [String]) in
                specifiers.map { $0.replacingOccurrences(of: "^%\\d+\\$", with: "%", options: .regularExpression) }.sorted()
            }
            #expect(unpositioned(CopyRules.formatSpecifiers(in: entry.key)) == unpositioned(english), "\(entry.key)：键的说明符与值不同型")
        }
    }

    @Test("目录：没有死键（每个语义键都在 App / Shared / Widget / AppPresentation 源码里以字面量出现）")
    func noDeadKeys() throws {
        let source = try RepositorySources.swiftFiles(in: Self.keySourceFolders).map(\.source).joined(separator: "\n")
        for entry in try Self.catalog().semanticEntries {
            #expect(StringCatalogFile.appears(entry.key, in: source), "死键：\(entry.key)")
        }
    }

    @Test("目录：视图值过 wellness；tone 与 statistics 除 methods.* 外")
    func viewValuesPassForbiddenLists() throws {
        for entry in try Self.catalog().semanticEntries {
            let lists: [ForbiddenList] = entry.key.hasPrefix("methods.") ? [.wellness] : ForbiddenList.allCases
            for (language, unit) in [(CopyLanguage.en, entry.en), (CopyLanguage.zhHans, entry.zhHans)] {
                let hits = CopyRules.forbiddenHits(in: unit?.value ?? "", language: language, lists: lists)
                #expect(hits.isEmpty, "\(entry.key)（\(language.rawValue)）命中禁用词 \(hits)")
            }
        }
    }

    /// 英文值以小写字母开头、又不在例外里（单位键、占位符开头、小写开头的专有名词）。
    static func startsLowercase(key: String, english: String) -> Bool {
        let text = english.drop { $0.isWhitespace }
        guard let first = text.first, !lowercaseStartKeys.contains(key) else { return false }
        if String(text).range(of: "^" + StringCatalogFile.specifierPattern, options: .regularExpression) != nil { return false }
        if lowercaseStartWords.contains(where: { text.hasPrefix($0) }) { return false }
        return first.isLowercase
    }

    @Test("目录：英文值句首大写（D-UI-10 第 18 条）——小写开头的只有单位（显式清单）、占位符开头的值与 iPhone；含 App Intents 的句子键")
    func englishValuesStartUppercase() throws {
        // 判定有牙：小写开头报，单位键、占位符开头、iPhone、标点开头不报。
        #expect(Self.startsLowercase(key: "settings.x", english: "from Health"))
        #expect(!Self.startsLowercase(key: "home.unit.steps", english: "steps"))
        #expect(!Self.startsLowercase(key: "detail.x %lld", english: "%lld to go"))
        #expect(!Self.startsLowercase(key: "detail.x %1$@ %2$@", english: "%1$@ · %2$@"))
        #expect(!Self.startsLowercase(key: "detail.source.iPhone", english: "iPhone"))
        #expect(!Self.startsLowercase(key: "focus.walk.next", english: "· then back to the book"))

        for entry in try Self.catalog().entries.values.sorted(by: { $0.key < $1.key }) where entry.shouldTranslate {
            let english = entry.en?.value ?? entry.key
            #expect(!Self.startsLowercase(key: entry.key, english: english), "\(entry.key)：「\(english)」句首小写")
        }
    }

    @Test("目录：scene / focus / landing / widget / onboarding.tour 前缀除占位符外无数字")
    func noDigitsInNoNumberAreas() throws {
        for entry in try Self.catalog().semanticEntries where Self.noDigitPrefixes.contains(where: entry.key.hasPrefix) {
            for unit in [entry.en, entry.zhHans] {
                #expect(!CopyRules.containsDigitsOutsideFormatSpecifiers(unit?.value ?? ""), "\(entry.key)：「\(unit?.value ?? "")」有数字")
            }
        }
    }

    /// `tools/strings.py` 里一个字符串列表或元组常量（`NAME = [...]` 或 `NAME = (...)`，可跨行）的元素，按出现顺序；找不到为空。
    static func pythonStrings(named name: String, in source: String) -> [String] {
        guard let start = source.range(of: "\n" + name + " = ") else { return [] }
        let rest = source[start.upperBound...]
        guard let open = rest.first, open == "[" || open == "(" else { return [] }
        let close: Character = open == "[" ? "]" : ")"
        guard let end = rest.firstIndex(of: close) else { return [] }
        let body = rest[rest.index(after: rest.startIndex)..<end]
        let pieces = body.split(separator: "\"", omittingEmptySubsequences: false)
        return pieces.indices.filter { $0 % 2 == 1 }.map { String(pieces[$0]) }
    }

    @Test("工具与守门同一张表：tools/strings.py 的前缀、无数字区域、占位符数字区域、读数区、句首小写的例外与这里的一致（新前缀四处一起加）")
    func toolListsMatchGuards() throws {
        let tool = try String(contentsOf: RepositorySources.root.appendingPathComponent("tools/strings.py"), encoding: .utf8)
        #expect(Self.pythonStrings(named: "LANGUAGES", in: tool) == ["en", "zh-Hans"], "解析器有牙")
        #expect(Self.pythonStrings(named: "PREFIXES", in: tool) == StringCatalogFile.prefixes)
        #expect(Self.pythonStrings(named: "NO_DIGIT_PREFIXES", in: tool) == Self.noDigitPrefixes)
        #expect(Self.pythonStrings(named: "READOUT_PREFIXES", in: tool) == ReadoutCatalogTests.readoutPrefixes)
        #expect(Self.pythonStrings(named: "LOWERCASE_START_KEYS", in: tool) == Self.lowercaseStartKeys, "单位键两边同一张表")
        #expect(Self.pythonStrings(named: "LOWERCASE_START_WORDS", in: tool) == Self.lowercaseStartWords)
        let placeholderDigits = Set(Self.pythonStrings(named: "PLACEHOLDER_DIGIT_PREFIXES", in: tool))
        #expect(placeholderDigits == Set(ReadoutCatalogTests.readoutPrefixes + ["paywall.", "locked."]), "读数区 + 付费墙与锁定（PaywallCatalogTests）")
        #expect(tool.contains("READOUT_SOURCE_PREFIX = \"\(ReadoutCatalogTests.sourcePrefix)\""))
    }

    @Test("目录：无感叹号、无 emoji（全部值，含 App Intents 的句子键）")
    func noExclamationOrEmoji() throws {
        for entry in try Self.catalog().entries.values {
            for unit in [entry.en, entry.zhHans] {
                let value = unit?.value ?? ""
                #expect(!value.contains("!") && !value.contains("！"), "\(entry.key)：「\(value)」有感叹号")
                #expect(!Self.hasEmoji(value), "\(entry.key)：「\(value)」有 emoji")
            }
        }
    }

    // MARK: - 源码

    @Test("源码：本地化初始化器的字面量都是目录里的语义键")
    func localizedInitializerLiteralsAreKeys() throws {
        // 词法器与上下文判定有牙：注释、预览、`Text(verbatim:)` 不算，`NavigationLink(` 不被当成 `Link(`。
        let probe = SwiftLiteralScanner.literals(in: """
            // Text("comment")
            let a = Text("common.done")
            let b = Text(verbatim: "Plain")
            let c = NavigationLink("settings.x") { EmptyView() }
            #Preview { Text("Preview only") }
            """).filter { !$0.inPreview && Self.isLocalizedInitializer($0.context) }
        #expect(probe.map(\.text) == ["common.done", "settings.x"])

        let catalog = try Self.catalog()
        let semanticKeys = catalog.semanticEntries.map(\.key)
        for file in try RepositorySources.swiftFiles(in: Self.keySourceFolders) where !file.path.hasPrefix(Self.debugFolder) {
            for literal in SwiftLiteralScanner.literals(in: file.source) where !literal.inPreview && Self.isLocalizedInitializer(literal.context) {
                let quoted = "\"" + literal.text + "\""
                let matches = semanticKeys.contains { key in
                    quoted.range(of: "^" + StringCatalogFile.sourceLiteralPattern(forKey: key) + "$", options: .regularExpression) != nil
                }
                #expect(matches, "\(file.path):\(literal.line)：「\(literal.text)」不是目录里的语义键")
            }
        }
    }

    @Test("源码：App / Widget / AppPresentation 字面量无中日韩字符（注释、#Preview、App/Debug、Logger 消息除外）")
    func noCJKLiterals() throws {
        // 词法器有牙：注释、预览、Logger 消息（含它插值里嵌的字面量）不算，普通字面量算。
        let probe = SwiftLiteralScanner.literals(in: """
            // 注释里的 "中文"
            /* 块注释 /* 嵌套 */ "也不算" */
            logger.error("日志：\\(flag ? "嵌套一" : "嵌套二", privacy: .public)")
            Logger(subsystem: "s", category: "c")
                .notice("跨行的日志")
            let a = Text("界面字")
            #Preview("预览标题") { Text("预览里的字") }
            let b = "之后的字"
            """).filter { !$0.inPreview && !$0.inLogMessage && Self.containsCJK($0.text) }
        #expect(probe.map(\.text) == ["界面字", "之后的字"])

        for file in try RepositorySources.swiftFiles(in: Self.cjkSourceFolders)
        where !file.path.hasPrefix(Self.debugFolder) && !file.path.hasPrefix(Self.prototypeFolder) {
            for literal in SwiftLiteralScanner.literals(in: file.source)
            where !literal.inPreview && !literal.inLogMessage && Self.containsCJK(literal.text) {
                Issue.record("\(file.path):\(literal.line)：字面量里有中日韩字符「\(literal.text)」（换成目录里的语义键）")
            }
        }
    }

    @Test("收口：棘轮清单已清空并删掉，不许再加回来（阶段 6 T14）")
    func legacyListRemoved() {
        let path = RepositorySources.root.appendingPathComponent("tools/ui-strings-legacy.txt").path
        #expect(!FileManager.default.fileExists(atPath: path), "tools/ui-strings-legacy.txt 不该再存在：新文件直接写语义键")
    }
}
