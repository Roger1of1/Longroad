import Foundation
import Testing
import VitalsCore

/// 阶段 5 copy-en：系统自己读的字符串走 Xcode 目录（app target 编译），这里直接解析仓库里的三份 `.xcstrings`：
/// 每个键两种语言都有、非空、已翻译；键与代码 / Info.plist 对得上；Siri 短语带 `${applicationName}`。
/// 后端文案（Swift 源码里的双语目录）由各区域的目录测试核对，不在这里。阶段 6 Task 2：`Shared/Localizable.xcstrings` 也放视图字的
/// 语义键（`UIStringCatalogTests` 另守六条）；语义键的 en 必须显式，不按源语言退回键本身。
@Suite("Xcode 目录（InfoPlist / AppShortcuts / Localizable）")
struct XcodeCatalogTests {

    static let catalogs = ["Shared/Localizable.xcstrings", "App/AppShortcuts.xcstrings", "App/InfoPlist.xcstrings"]

    /// 一份目录：键 → (en, zh-Hans)。句子键的 en 没有显式译文时按源语言取键本身；语义键不退回（缺就是缺）。
    static func load(_ path: String) throws -> (sourceLanguage: String, entries: [String: (en: String?, zhHans: String?)]) {
        let data = try Data(contentsOf: RepositorySources.root.appendingPathComponent(path))
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let source = try #require(object["sourceLanguage"] as? String)
        let strings = try #require(object["strings"] as? [String: Any])
        var entries: [String: (en: String?, zhHans: String?)] = [:]
        for (key, value) in strings {
            let entry = value as? [String: Any]
            if entry?["shouldTranslate"] as? Bool == false { continue }
            let localizations = entry?["localizations"] as? [String: Any] ?? [:]
            func unit(_ language: String) -> String? {
                let localization = localizations[language] as? [String: Any]
                let stringUnit = StringCatalogFile.stringUnit(of: localization)
                guard stringUnit?["state"] as? String == "translated" else { return nil }
                return stringUnit?["value"] as? String
            }
            entries[key] = (unit("en") ?? (source == "en" && !StringCatalogFile.isSemantic(key) ? key : nil), unit("zh-Hans"))
        }
        return (source, entries)
    }

    @Test("每个键两种语言都有、非空、已翻译（缺译或状态不是 translated 都算缺）；源语言是英文")
    func everyKeyHasBothLanguages() throws {
        for path in Self.catalogs {
            let catalog = try Self.load(path)
            #expect(catalog.sourceLanguage == "en", "\(path)")
            #expect(!catalog.entries.isEmpty, "\(path)")
            for (key, value) in catalog.entries {
                #expect(!(value.en ?? "").trimmingCharacters(in: .whitespaces).isEmpty, "\(path)：「\(key)」缺 en")
                #expect(!(value.zhHans ?? "").trimmingCharacters(in: .whitespaces).isEmpty, "\(path)：「\(key)」缺 zh-Hans")
            }
        }
    }

    @Test("Siri 短语：每条两种语言都带 ${applicationName}，且与 LongroadShortcuts.swift 里的英文短语一一对应")
    func shortcutPhrases() throws {
        let catalog = try Self.load("App/AppShortcuts.xcstrings")
        let source = try String(contentsOf: RepositorySources.root.appendingPathComponent("App/Intents/LongroadShortcuts.swift"), encoding: .utf8)
        for (key, value) in catalog.entries {
            #expect(key.contains("${applicationName}") && (value.zhHans ?? "").contains("${applicationName}"), "\(key)")
            let literal = "\"" + key.replacingOccurrences(of: "${applicationName}", with: "\\(.applicationName)") + "\""
            #expect(source.contains(literal), "代码里没有短语 \(literal)")
        }
        #expect(source.components(separatedBy: "\\(.applicationName)").count - 1 == catalog.entries.count, "代码里的短语都在目录里")
    }

    @Test("目录里的每个键都是 App / Shared / Widget / AppPresentation 里的一个英文字面量（含格式说明符的键按「%… ↔ \\(…)」对）")
    func localizableKeysExistInCode() throws {
        let catalog = try Self.load("Shared/Localizable.xcstrings")
        let sources = try RepositorySources.swiftFiles(in: UIStringCatalogTests.keySourceFolders).map(\.source).joined(separator: "\n")
        for key in catalog.entries.keys {
            let escaped = key.replacingOccurrences(of: "\"", with: "\\\"")
            let found = CopyRules.formatSpecifiers(in: key).isEmpty
                ? sources.contains("\"" + escaped + "\"") : StringCatalogFile.appears(key, in: sources)
            #expect(found, "代码里没有「\(key)」")
            #expect(!key.unicodeScalars.contains { (0x4E00...0x9FFF).contains($0.value) }, "键是英文源串：\(key)")
        }
    }

    @Test("XcodeCatalog：句子键含 %lld 时与源码里的 \\(…) 对得上（位置占位符、嵌套括号的插值也对；写死的数字不对）")
    func specifierKeysMatchInterpolation() {
        #expect(StringCatalogFile.appears("Rated %lld of five", in: #"Text("Rated \(value) of five")"#))
        #expect(StringCatalogFile.appears("Rated %lld of five", in: #"String(localized: "Rated \(Int(rating.rawValue)) of five")"#))
        #expect(StringCatalogFile.appears("%1$@ with %2$lld", in: #"Text("\(name) with \(count)")"#))
        #expect(StringCatalogFile.appears("paywall.price %@", in: #"Text("paywall.price \(offer.displayPrice)")"#))
        #expect(!StringCatalogFile.appears("Rated %lld of five", in: #"Text("Rated 3 of five")"#))
        #expect(!StringCatalogFile.appears("common.done", in: #"Text("common.doneLater")"#))
    }

    @Test("Info.plist：目录的英文与 Info.plist 里的源串逐字相同；两个 bundle 都声明 en 与 zh-Hans")
    func infoPlistMatches() throws {
        let catalog = try Self.load("App/InfoPlist.xcstrings")
        for plist in ["App/Info.plist", "Widget/Info.plist"] {
            let data = try Data(contentsOf: RepositorySources.root.appendingPathComponent(plist))
            let dictionary = try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
            #expect(dictionary["CFBundleLocalizations"] as? [String] == CopyLanguage.allCases.map(\.rawValue), "\(plist)")
            #expect(dictionary["CFBundleDevelopmentRegion"] as? String == "$(DEVELOPMENT_LANGUAGE)", "\(plist)")
            if plist == "App/Info.plist" {
                for (key, value) in catalog.entries {
                    #expect(dictionary[key] as? String == value.en, "\(key)：Info.plist 与目录的英文不一致")
                }
                // Read-only HealthKit (`toShare: []`), yet App Store Connect requires the update purpose string whenever the
                // code references `requestAuthorization(toShare:read:)` (upload of 1.0.0 (871), 26 October 2026): it must say
                // that nothing is written.
                let update = try #require(dictionary["NSHealthUpdateUsageDescription"] as? String, "the update purpose string is required")
                #expect(update.contains("doesn't save anything to Health"), "the update purpose string says nothing is written")
                // Export compliance: only the operating system's encryption, declared exempt (Roger, 27 October 2026).
                #expect(dictionary["ITSAppUsesNonExemptEncryption"] as? Bool == false, "the app declares exempt encryption only")
            }
        }
    }
}
