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

    @Test("锁屏一行：坡度词、坡还没定、占位句都按语言")
    func inlineLine() {
        let gallery = SceneWidgetEntry.gallery(at: Fixture.at(hour: 10))
        #expect(SceneWidgetInline(entry: gallery, language: .en).text == "Gentle slope")
        #expect(SceneWidgetInline(entry: gallery, language: .zhHans).text == "缓坡")
        let placeholder = SceneWidgetEntry.placeholder(.noScene, at: Fixture.at(hour: 10))
        #expect(SceneWidgetInline(entry: placeholder, language: .en).text == "Open DualVitals")
        #expect(SceneWidgetInline(entry: placeholder, language: .en).symbol == nil)
        #expect(SceneWidgetPlaceholder.needsAppUpdate.message(language: .en) == "Open DualVitals to update")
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
