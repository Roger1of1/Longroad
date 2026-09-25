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
}
