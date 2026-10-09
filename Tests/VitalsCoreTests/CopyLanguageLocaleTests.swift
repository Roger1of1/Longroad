import Foundation
import Testing
import VitalsCore

/// 视图的环境 locale（阶段 6 裁定 R-P6-3）：语言取 `CopyLanguage`，地区取设备地区。SwiftUI 的 `Text` 按它查 String Catalog，
/// 后端句子按 `CopyLanguage` 渲染——两者必须是同一种语言。
@Suite("视图语言环境（displayLocale）")
struct CopyLanguageLocaleTests {

    static let regions: [Locale.Region] = [.unitedStates, .chinaMainland, .unitedKingdom, .japan, .germany]

    @Test("en + US 地区 → en_US；zh-Hans + US 地区 → zh-Hans_US；地区 nil → 只有语言")
    func identifiers() {
        #expect(CopyLanguage.en.displayLocale(region: .unitedStates).identifier == "en_US")
        #expect(CopyLanguage.zhHans.displayLocale(region: .unitedStates).identifier == "zh-Hans_US")
        #expect(CopyLanguage.en.displayLocale(region: nil).identifier == "en")
        #expect(CopyLanguage.zhHans.displayLocale(region: nil).identifier == "zh-Hans")
        #expect(CopyLanguage.zhHans.displayLocale(region: .japan).language.script == .hanSimplified)
        #expect(CopyLanguage.en.displayLocale(region: .germany).region == .germany)
    }

    @Test("往返：CopyLanguage.resolve([displayLocale.identifier]) 得回同一语言（两种语言 × 五个地区）")
    func roundTrip() {
        for language in CopyLanguage.allCases {
            for region in Self.regions + [nil] {
                let locale = language.displayLocale(region: region)
                #expect(CopyLanguage.resolve(preferredLocalizations: [locale.identifier]) == language, "\(locale.identifier)")
            }
        }
    }

    /// 钉住「按 bundle 首选本地化决定语言、再注入环境」这条链：不钉系统具体选哪种（那是 Foundation 的事），只钉链两头一致。
    @Test("一组首选语言经 Bundle.preferredLocalizations(from: [en, zh-Hans]) 再 resolve，与 displayLocale 的语言一致")
    func preferenceChain() {
        let preferences: [[String]] = [["en-US"], ["zh-Hans-CN"], ["fr", "zh-Hans"], ["zh-Hant-TW"], ["ja"]]
        for preference in preferences {
            let localizations = Bundle.preferredLocalizations(from: CopyLanguage.allCases.map(\.rawValue), forPreferences: preference)
            let language = CopyLanguage.resolve(preferredLocalizations: localizations)
            for region in Self.regions {
                let locale = language.displayLocale(region: region)
                #expect(CopyLanguage.resolve(preferredLocalizations: [locale.identifier]) == language, "\(preference) → \(locale.identifier)")
                #expect(locale.language.languageCode?.identifier == (language == .en ? "en" : "zh"), "\(preference)")
            }
        }
    }

    @Test("只换语言：地区与本人的格式偏好（24 小时制、每周第一天、度量衡）照旧，往返得回同一语言")
    func preservesPreferences() {
        let bases = [
            Locale(identifier: "en_US@hours=h23"), Locale(identifier: "en_GB"), Locale(identifier: "zh_CN@hours=h12"),
            Locale(identifier: "fr_FR@fw=sun"), Locale(identifier: "ja_JP"), Locale(identifier: "en"),
        ]
        for base in bases {
            for language in CopyLanguage.allCases {
                let locale = language.displayLocale(preservingPreferencesOf: base)
                #expect(CopyLanguage.resolve(preferredLocalizations: [locale.identifier]) == language, "\(base.identifier) → \(locale.identifier)")
                #expect(locale.language.languageCode?.identifier == (language == .en ? "en" : "zh"), "\(locale.identifier)")
                #expect(locale.region == base.region, "\(locale.identifier)")
                #expect(locale.hourCycle == base.hourCycle, "\(locale.identifier)")
                #expect(locale.firstDayOfWeek == base.firstDayOfWeek, "\(locale.identifier)")
                #expect(locale.measurementSystem == base.measurementSystem, "\(locale.identifier)")
            }
        }
        // 开了 24 小时制的美国用户：英文界面照样排「15:30」，不排「3:30 PM」。
        let afternoon = Date(timeIntervalSince1970: 15.5 * 3600)
        let style = Date.FormatStyle(date: .omitted, time: .shortened, timeZone: TimeZone(identifier: "UTC") ?? .gmt)
        let h23 = CopyLanguage.en.displayLocale(preservingPreferencesOf: Locale(identifier: "en_US@hours=h23"))
        #expect(afternoon.formatted(style.locale(h23)).hasPrefix("15:30"))
        let h12 = CopyLanguage.en.displayLocale(preservingPreferencesOf: Locale(identifier: "en_US"))
        #expect(afternoon.formatted(style.locale(h12)).contains("PM"))
    }

    @Test("resolve 认得带 locale 关键字的标识符（「@」之后不看）")
    func keywordsIgnored() {
        #expect(CopyLanguage.resolve(preferredLocalizations: ["zh-Hans@hours=h23"]) == .zhHans)
        #expect(CopyLanguage.resolve(preferredLocalizations: ["en@hours=h12"]) == .en)
        #expect(CopyLanguage.resolve(preferredLocalizations: ["zh-Hans_US@hours=h23;fw=mon"]) == .zhHans)
    }
}
