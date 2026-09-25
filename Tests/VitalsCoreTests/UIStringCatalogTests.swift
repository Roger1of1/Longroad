import Foundation
import Testing
import VitalsCore

/// 阶段 6 Task 2（第 4 节「完整性测试」，裁定 R-P6-2）：视图字走 `Shared/Localizable.xcstrings` 的**语义键**。这里守六条：
/// 目录里语义键两种语言齐全且 en 显式、占位符成对、没有死键、过禁用表、无数字区域无数字、无感叹号与 emoji；
/// 源码里本地化初始化器的字面量都是目录里的语义键、字面量无中日韩字符（注释、`#Preview`、`App/Debug/`、Logger 消息与 legacy 清单除外）。
///
/// 棘轮：`tools/ui-strings-legacy.txt` 列着尚未重建的旧文件，豁免源码的两条；车道每重建一个文件删一行，收口闸要求清单为空。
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
    /// 值里除格式说明符外不许有数字的区域（第 4 节第 6 条；规格 10.6 无数字原则）。
    static let noDigitPrefixes = ["scene.", "focus.", "landing.", "widget.", "onboarding.tour."]
    /// 本地化初始化器（第 4 节第 3 条）：开引号前的代码以这些结尾。不带点的名字前面不许是标识符字符（`Link(` 不中 `NavigationLink(`）。
    static let localizedInitializers = [
        "Text(", "Button(", "Label(", "Toggle(", "Section(", "LabeledContent(", "NavigationLink(", "Link(", "TextField(", "SecureField(",
        "Picker(", "Stepper(", "ShareLink(", "ProgressView(", ".navigationTitle(", ".accessibilityLabel(", ".accessibilityHint(",
        ".accessibilityAction(named:", ".confirmationDialog(", ".alert(", "LocalizedStringKey(", "LocalizedStringResource(",
        "String(localized:", "FootnoteText(",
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

    @Test("目录：scene / focus / landing / widget / onboarding.tour 前缀除占位符外无数字")
    func noDigitsInNoNumberAreas() throws {
        for entry in try Self.catalog().semanticEntries where Self.noDigitPrefixes.contains(where: entry.key.hasPrefix) {
            for unit in [entry.en, entry.zhHans] {
                #expect(!CopyRules.containsDigitsOutsideFormatSpecifiers(unit?.value ?? ""), "\(entry.key)：「\(unit?.value ?? "")」有数字")
            }
        }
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

    @Test("源码：本地化初始化器的字面量都是目录里的语义键（legacy 清单豁免）")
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
        let legacy = Set(try RepositorySources.legacyPaths())
        for file in try RepositorySources.swiftFiles(in: Self.keySourceFolders)
        where !file.path.hasPrefix(Self.debugFolder) && !legacy.contains(file.path) {
            for literal in SwiftLiteralScanner.literals(in: file.source) where !literal.inPreview && Self.isLocalizedInitializer(literal.context) {
                let quoted = "\"" + literal.text + "\""
                let matches = semanticKeys.contains { key in
                    quoted.range(of: "^" + StringCatalogFile.sourceLiteralPattern(forKey: key) + "$", options: .regularExpression) != nil
                }
                #expect(matches, "\(file.path):\(literal.line)：「\(literal.text)」不是目录里的语义键")
            }
        }
    }

    @Test("源码：App / Widget / AppPresentation 字面量无中日韩字符（注释、#Preview、App/Debug、Logger 消息、legacy 清单除外）")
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

        let legacy = Set(try RepositorySources.legacyPaths())
        for file in try RepositorySources.swiftFiles(in: Self.cjkSourceFolders)
        where !file.path.hasPrefix(Self.debugFolder) && !legacy.contains(file.path) {
            for literal in SwiftLiteralScanner.literals(in: file.source)
            where !literal.inPreview && !literal.inLogMessage && Self.containsCJK(literal.text) {
                Issue.record("\(file.path):\(literal.line)：字面量里有中日韩字符「\(literal.text)」（重建成语义键，或暂列进 tools/ui-strings-legacy.txt）")
            }
        }
    }

    @Test("源码：legacy 清单里的每个路径都存在（删了文件要删行），且不重复、不列 App/Debug")
    func legacyPathsExist() throws {
        let paths = try RepositorySources.legacyPaths()
        #expect(Set(paths).count == paths.count, "legacy 清单有重复行")
        for path in paths {
            #expect(FileManager.default.fileExists(atPath: RepositorySources.root.appendingPathComponent(path).path), "legacy 清单里的 \(path) 不存在")
            #expect(!path.hasPrefix(Self.debugFolder), "调试页本来就豁免，不列：\(path)")
        }
    }
}
