import FocusSession
import Foundation
import SceneEngine
import SceneRendering
import Testing
import VitalsCore
@testable import WidgetCore

/// 阶段 5 copy-en：组件与 Live Activity 自己出的字两种语言齐全、无数字、不中禁用表；锁屏一行按 widget 的语言。
@Suite("组件文案：两种语言")
struct WidgetCopyTests {

    @Test("目录：两种语言齐全、占位符配对、三张禁用表都不中、无数字、无感叹号")
    func catalogIsComplete() {
        let catalog = WidgetCopy.catalog
        #expect(CopyRules.translationIssues(catalog).isEmpty, "\(CopyRules.translationIssues(catalog))")
        for entry in catalog {
            for language in CopyLanguage.allCases {
                let text = entry.copy.text(language)
                #expect(CopyRules.forbiddenHits(in: text, language: language, lists: CopyRules.allLists).isEmpty, "\(entry.key)")
                #expect(!CopyRules.containsDigitsOutsidePlaceholders(text), "\(entry.key)")
                #expect(!text.contains("!"), "\(entry.key)")
            }
        }
    }

    @Test("锁定句两种语言、无数字、过禁用表（目录测试逐条覆盖）；组件的字不点名夜间来源、不出现旧名")
    func lockedSentence() {
        #expect(WidgetCopy.locked.text(.en) == "Unlock in Longroad")
        #expect(WidgetCopy.locked.text(.zhHans) == "在 Longroad 里解锁")
        let inCatalog = WidgetCopy.catalog.contains(where: { $0.key == "widget.locked" && $0.copy == WidgetCopy.locked })
        #expect(inCatalog, "锁定句要进目录，上面的目录测试才核对得到")
        let keys = WidgetCopy.catalog.map { $0.key }
        #expect(Set(keys).count == keys.count, "目录键不重复")
        for language in CopyLanguage.allCases {
            #expect(SceneWidgetPlaceholder.locked.message(language: language) == WidgetCopy.locked.text(language))
        }
        // 只戴 Apple Watch 的人也会看到组件（阶段 6 附录 C R-P6-36）；产品名是 Longroad（R-P6-33）。
        for entry in WidgetCopy.catalog {
            for language in CopyLanguage.allCases {
                let text = entry.copy.text(language)
                #expect(!text.localizedCaseInsensitiveContains("WHOOP"), "\(entry.key)：\(text)")
                #expect(!text.localizedCaseInsensitiveContains("DualVitals"), "\(entry.key)：\(text)")
            }
        }
    }

    @Test("inline：锁定时是锁定句、无符号；占位（noScene）仍是「打开 Longroad」")
    func inlineLocked() {
        let locked = SceneWidgetEntry.locked(at: Fixture.at(hour: 10))
        #expect(SceneWidgetInline(entry: locked, language: .en) == SceneWidgetInline(entry: locked, language: .en))
        #expect(SceneWidgetInline(entry: locked, language: .en).text == "Unlock in Longroad")
        #expect(SceneWidgetInline(entry: locked, language: .en).symbol == nil, "锁屏一行锁定时没有天气符号，也不放锁")
        #expect(SceneWidgetInline(entry: locked, language: .zhHans).text == "在 Longroad 里解锁")
        let noScene = SceneWidgetEntry.placeholder(.noScene, at: Fixture.at(hour: 10))
        #expect(SceneWidgetInline(entry: noScene, language: .en).text == "Open Longroad")
        #expect(SceneWidgetInline(entry: noScene, language: .zhHans).text == "打开 Longroad")
        #expect(SceneWidgetInline(entry: noScene, language: .en).symbol == nil)
    }

    /// app 的两半：`AppLanguage.current = CopyLanguage.resolve(preferredLocalizations: Bundle.main.preferredLocalizations)`，
    /// 根视图 `\.locale = AppLanguage.current.displayLocale(region: Locale.current.region)`。组件经 `WidgetLocale` 走同一条链。
    @Test("WidgetLanguage.displayLocale 与 AppLanguage 同规则（同一组首选语言同一结果）")
    func localeMatchesApp() {
        let bundleLocalizations = CopyLanguage.allCases.map(\.rawValue)
        let preferences: [[String]] = [["en-US"], ["zh-Hans-CN"], ["fr", "zh-Hans"], ["zh-Hant-TW"], ["ja"], ["fr-FR", "en-GB"], ["zh-Hans-SG", "en"]]
        let regions: [Locale.Region?] = [.unitedStates, .chinaMainland, .unitedKingdom, .japan, .germany, nil]
        for preference in preferences {
            // 经 bundle 过滤后的首选本地化（`Bundle.main.preferredLocalizations` 的形状），与未过滤的原始偏好两种输入都核对。
            let filtered = Bundle.preferredLocalizations(from: bundleLocalizations, forPreferences: preference)
            for localizations in [filtered, preference] {
                let appLanguage = CopyLanguage.resolve(preferredLocalizations: localizations)
                #expect(WidgetLocale.language(preferredLocalizations: localizations) == appLanguage, "\(localizations)")
                for region in regions {
                    let widgetLocale = WidgetLocale.displayLocale(preferredLocalizations: localizations, region: region)
                    let appLocale = appLanguage.displayLocale(region: region)
                    #expect(widgetLocale.identifier == appLocale.identifier, "\(localizations) × \(String(describing: region))")
                    // 环境 locale 的语言与后端句子的语言是同一种：SwiftUI 查表与 `LocalizedCopy` 不分岔。
                    #expect(
                        CopyLanguage.resolve(preferredLocalizations: [widgetLocale.identifier]) == appLanguage,
                        "\(localizations) → \(widgetLocale.identifier)"
                    )
                    if let region {
                        #expect(widgetLocale.region == region, "地区取设备地区：\(widgetLocale.identifier)")
                    }
                }
            }
        }
    }

    @Test("实际注入的 locale 只换语言：与 app 同一个函数，24 小时制等偏好照旧")
    func localeKeepsPreferences() {
        let base = Locale(identifier: "en_US@hours=h23")
        for preference in [["zh-Hans-CN"], ["en-US"], ["ja"]] {
            let widget = WidgetLocale.displayLocale(preferredLocalizations: preference, preservingPreferencesOf: base)
            let app = CopyLanguage.resolve(preferredLocalizations: preference).displayLocale(preservingPreferencesOf: base)
            #expect(widget.identifier == app.identifier, "\(preference)")
            #expect(widget.hourCycle == base.hourCycle && widget.region == base.region, "\(widget.identifier)")
        }
    }

    @Test("锁屏一行：坡度词、坡还没定、占位句都按语言")
    func inlineLine() {
        let gallery = SceneWidgetEntry.gallery(at: Fixture.at(hour: 10))
        #expect(SceneWidgetInline(entry: gallery, language: .en).text == "Gentle slope")
        #expect(SceneWidgetInline(entry: gallery, language: .zhHans).text == "缓坡")
        let placeholder = SceneWidgetEntry.placeholder(.noScene, at: Fixture.at(hour: 10))
        #expect(SceneWidgetInline(entry: placeholder, language: .en).text == "Open Longroad")
        #expect(SceneWidgetInline(entry: placeholder, language: .en).symbol == nil)
        #expect(SceneWidgetPlaceholder.needsAppUpdate.message(language: .en) == "Open Longroad to update")
    }

    @Test("Live Activity 说明行：进行中按姿态、收尾是 app 渲染好的成本句（未到时「Focus ended」）")
    func activityCaption() {
        func ended(_ sentence: String?) -> LiveActivityContent {
            LiveActivityContent(
                current: nil, next: nil, staleDate: nil, posture: FocusConstants.Posture.standing, isEnded: true,
                costSentence: sentence, awaitingRating: true, upcomingWeather: []
            )
        }
        #expect(FocusActivityPresentation(content: ended(nil), isStale: false).caption(language: .en) == "Focus ended")
        #expect(FocusActivityPresentation(content: ended("Sat 30 min"), isStale: false).caption(language: .en) == "Sat 30 min")
        let reading = LiveActivityContent(
            current: Segment(kind: .reading, start: Fixture.at(hour: 10), end: Fixture.at(hour: 10.5)), next: nil,
            staleDate: Fixture.at(hour: 10.5), posture: FocusConstants.Posture.reading, isEnded: false, costSentence: nil,
            awaitingRating: false, upcomingWeather: []
        )
        #expect(FocusActivityPresentation(content: reading, isStale: false).caption(language: .en) == "Reading")
    }
}
