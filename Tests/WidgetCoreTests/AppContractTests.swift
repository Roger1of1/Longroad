import AppCore
import Foundation
import Insights
import SceneEngine
import Testing
import VitalsCore
@testable import WidgetCore

/// 组件与主 app 之间只靠字面量对上的约定（两边不互相链接，由这里核对）。
@Suite("组件与主 app 的约定")
struct AppContractTests {

    @Test("组件的唯一深链落在 app 的「回到场景屏」")
    func deepLinkLandsOnScene() throws {
        #expect(WidgetCoreConstants.sceneURLString == AppCoreConstants.Links.scene)
        let url = try #require(WidgetCoreConstants.sceneURL)
        #expect(AppLink.parse(url) == .scene)
    }

    @Test("The hill is read over as many nights in the widget's words as in Home's (\"7-night recovery\")")
    func theHillsNights() {
        #expect(WidgetFacts.hillNights == InsightsConstants.Series.rolling7Days)
    }

    @Test("The app's no-op reload check ends the widget's timeline at the hour the widget does (30 October 2026)")
    func widgetHorizonMatchesTheApp() {
        #expect(WidgetCoreConstants.horizonHour == AppCoreConstants.Reload.widgetHorizonHour)
    }

    @Test("When the person got up is told from how long the app takes a night for last night (2 January 2027)")
    func lastNightMatchesTheApp() {
        #expect(WidgetCoreConstants.lastNightLasts == AppCoreConstants.Scene.maximumAwakeSpan)
    }

    @Test("Live Activity 的标签与 app 的会话条目同一套词（SessionProgress：专注中、起身走走、在运动）")
    func sessionWordsMatchTheApp() {
        let interval = Fixture.at(hour: 10)...Fixture.at(hour: 10.5)
        let pairs: [(SessionProgress.Stage, LocalizedCopy)] = [
            (.reading, WidgetCopy.focusing), (.walking, WidgetCopy.walkBreak), (.exercising, WidgetCopy.exercising),
        ]
        for (stage, copy) in pairs {
            let progress = SessionProgress(stage: stage, interval: interval, countsDown: false)
            for language in CopyLanguage.allCases {
                #expect(progress.title(language) == copy.text(language), "\(stage)：\(language)")
            }
        }
    }
}
