import ActionEngine
import AgeEngine
import FocusSession
import Foundation
import Testing
import TestSupport
import VitalsCore
@testable import AppCore

/// 阶段 5 copy-en：AppCore 出的每句话两种语言齐全（目录）、不中禁用表、不超长度预算；英文的具体写法。
@Suite("AppCore 文案：两种语言")
struct AppCopyLanguageTests {

    /// AppCore 自己的全部目录（通知与方法页各有自己的测试）。
    static var catalog: [CopyEntry] {
        SubtitleComposer.catalog + NotificationPlan.catalog + FocusIntentReply.catalog + SessionProgress.catalog + AgeLineSpeech.catalog
    }

    @Test("目录：两种语言齐全、占位符配对、三张禁用表都不中、除占位符外无数字")
    func catalogIsComplete() {
        #expect(CopyRules.translationIssues(Self.catalog).isEmpty, "\(CopyRules.translationIssues(Self.catalog))")
        for entry in Self.catalog where entry.key != "ageLineSpeech.zero" {
            for language in CopyLanguage.allCases {
                let text = entry.copy.text(language)
                #expect(CopyRules.forbiddenHits(in: text, language: language, lists: CopyRules.allLists).isEmpty, "\(entry.key)")
                #expect(!CopyRules.containsDigitsOutsidePlaceholders(text), "\(entry.key)")
                #expect(!text.contains("!"), "\(entry.key)")
            }
        }
    }

    @Test("系统状态句（字幕行）：两种语言都在小号预算内、字幕字体下不宽于 12 个汉字；需要重连优先于等待打分")
    func systemStateLines() throws {
        #expect(SubtitleComposer.systemState(isProvisional: true, needsReauth: false, language: .en) == "Awaiting WHOOP score")
        #expect(SubtitleComposer.systemState(isProvisional: true, needsReauth: true, language: .en) == "Reconnect WHOOP")
        #expect(SubtitleComposer.systemState(isProvisional: false, needsReauth: false, language: .en) == nil)
        #expect(SubtitleComposer.subtitle(isProvisional: false, needsReauth: false, action: "Walk 25 min today", language: .en) == "Walk 25 min today")
        #expect(SubtitleComposer.hasSystemState(isProvisional: true, needsReauth: false) && !SubtitleComposer.hasSystemState(isProvisional: false, needsReauth: false))
        // 只戴 Apple Watch 的夜：等待打分那一句不点名设备；需要重连仍优先；不临时时仍没有系统状态句。
        #expect(SubtitleComposer.systemState(isProvisional: true, needsReauth: false, appleNight: true, language: .en) == "Waiting on sleep data")
        #expect(SubtitleComposer.systemState(isProvisional: true, needsReauth: false, appleNight: true, language: .zhHans) == "等待昨晚的数据")
        #expect(SubtitleComposer.systemState(isProvisional: true, needsReauth: true, appleNight: true, language: .en) == "Reconnect WHOOP")
        #expect(SubtitleComposer.systemState(isProvisional: false, needsReauth: false, appleNight: true, language: .en) == nil)
        #expect(!AppCoreConstants.Subtitle.awaitingNightData.text(.en).contains("WHOOP"))
        #expect(!AppCoreConstants.Subtitle.awaitingNightData.text(.zhHans).contains("WHOOP"))
        for entry in SubtitleComposer.catalog {
            for language in CopyLanguage.allCases {
                #expect(CopyBudget.subtitleSmall.fits(entry.copy.text(language), language), "\(entry.copy.text(language))")
            }
        }
        #if canImport(CoreText)
        let reference = try #require(SubtitleWidth.width(of: String(repeating: "今", count: 12)))
        for entry in SubtitleComposer.catalog {
            for language in CopyLanguage.allCases {
                let width = try #require(SubtitleWidth.width(of: entry.copy.text(language)))
                #expect(width <= reference + 0.5, "\(entry.copy.text(language))：\(width) pt")
            }
        }
        #endif
    }

    @Test("年龄行进快照：结算存的存储形按语言渲染（英文 Your age −3 yrs (35–39)、校准中 → Calibrating）")
    func ageLineInSceneFacts() throws {
        let settlement = try Fixture.settlement()
        #expect(SceneInputsBuilder.facts(settlement: settlement, freshness: .current, language: .zhHans).ageLine == "比实际 −3 岁 (35–39)")
        #expect(SceneInputsBuilder.facts(settlement: settlement, freshness: .current, language: .en).ageLine == "Your age −3 yrs (35–39)")
        let calibrating = try Fixture.settlement(isCalibrating: true)
        #expect(SceneInputsBuilder.facts(settlement: calibrating, freshness: .current, language: .en).ageLine == "Calibrating")
    }

    @Test("年龄行读屏：英文说成一句，中文与阶段 3 逐字相同；认不出的英文行原样读")
    func ageLineSpeech() {
        #expect(AgeLineSpeech.spoken("Your age −3 yrs (35–39)", language: .en) == "Your age minus 3 years, range 35 to 39")
        #expect(AgeLineSpeech.spoken("Your age +2 yrs (40–45)", language: .en) == "Your age plus 2 years, range 40 to 45")
        #expect(AgeLineSpeech.spoken("Your age ±0 yrs (37–39)", language: .en) == "Your age plus or minus 0 years, range 37 to 39")
        #expect(AgeLineSpeech.spoken("Calibrating", language: .en) == "Calibrating")
        #expect(AgeLineSpeech.spoken("比实际 −3 岁 (35–39)", language: .en) == "Your age minus 3 years, range 35 to 39", "按结构读，不按显示的语言")
        #expect(AgeLineSpeech.spoken("Your age −3 yrs (35–39)", language: .zhHans) == "比实际负3岁，区间35到39岁")
        #expect(AgeLineSpeech.spoken("something else", language: .en) == "something else")
        #expect(AgeLineSpeech.announcement(ageLine: "Your age −3 yrs (35–39)", hidden: false, language: .en)
            == "Age line: Your age minus 3 years, range 35 to 39")
        #expect(AgeLineSpeech.announcement(ageLine: "", hidden: false, language: .en) == "No age line yet")
        #expect(AgeLineSpeech.announcement(ageLine: "x", hidden: true, language: .en) == "The age line is hidden in Settings")
    }

    @Test("走动通知与会话条：英文「Time for a walk / Walk 5 min」「Reading / Walk break / Exercising」")
    func sessionCopy() throws {
        let start = Fixture.at(day: 0, hour: 9)
        let state = FocusSessionMachine.start(
            kind: .reading, at: start, statusTier: .steady, rhythms: [Rhythm(readingMinutes: 40, walkingMinutes: 5)], id: UUID(),
            experimentTag: nil
        )
        let english = NotificationPlan.requests(for: state, language: .en)
        let chinese = NotificationPlan.requests(for: state, language: .zhHans)
        #expect(!english.isEmpty && english.count == chinese.count)
        #expect(english.allSatisfy { $0.title == "Time for a walk" && $0.body == "Walk 5 min" })
        #expect(chinese.allSatisfy { $0.title == "起身走走" && $0.body == "走 5 分钟" })
        #expect(english.map(\.id) == chinese.map(\.id) && english.map(\.id) == NotificationPlan.ids(for: state), "id 与语言无关")
        #expect(SessionProgress.Stage.allCases.map { SessionProgress(stage: $0, interval: start...start, countsDown: false).title(.en) }
            == ["Reading", "Walk break", "Exercising"])
        let cost = FocusCost(elevationBPM: 10, slopePer10Min: 0, recoveryMinutes: 3, seatedMinutes: 95, hrCoverage: 1)
        let ended = FocusSessionState(
            id: state.id, kind: .reading, start: start, rhythm: state.rhythm, statusTier: .steady, plannedSegments: state.plannedSegments,
            end: start.addingTimeInterval(5_700), endReason: .user, selfRating: nil, experimentArm: nil, cost: cost
        )
        #expect(SessionEndSummary.make(state: ended, cost: cost, selfRatingEnabled: true, language: .en).sentence
            == "Sat 95 min, HR a bit high, fast drop after walks")
    }
}
