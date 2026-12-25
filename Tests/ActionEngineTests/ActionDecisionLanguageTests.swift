import Foundation
import Testing
import VitalsCore
@testable import ActionEngine

private typealias S = SelectionFixtures

/// 决定的语言中立（阶段 5 copy-en，裁定 R-P5-A4；ActionEngine 1.1.0）：选择器只输出一行（动作 + 措辞序号 + 参数，或巩固对象），
/// 文字在显示时按语言渲染；1.0.0 的旧事件（存着中文 `text`）照常解码，库标签相同则重渲染，不同则显示旧文字。
@Suite("决定的语言中立与旧事件")
struct ActionDecisionLanguageTests {

    /// 一条 B（早窗 + 晚窗）、一条 A、一条 E 巩固句、一条 E 空行。
    static func decisions() -> [DailyActionDecision] {
        let history = S.with([.sleepDebt], through: S.t - 1)
        let yesterday = S.decide(history)
        let consolidation = S.decide(
            history + S.quiet(from: S.t, through: S.t), issued: [yesterday].compactMap(\.issued), yesterday: yesterday, adoption: .adopted
        )
        return [S.decide(S.with([.lateOnset])), S.decide(S.with([.stepsDrift])), consolidation, S.decide(S.quiet())]
    }

    /// 把当前的 detail 改成 1.0.0 的形状：顶层与两个时窗里都带 `"text"`，版本号 1.0.0、库标签缺省 `actions-v1`。
    static func legacyJSON(_ decision: DailyActionDecision, text: String?, libraryTag: String = ActionEngine.legacyLibraryTagV1) throws -> Data {
        var object = try #require(try JSONSerialization.jsonObject(with: S.canonicalJSON(decision)) as? [String: Any])
        object["engineVersion"] = "1.0.0"
        object["libraryTag"] = libraryTag
        if let text {
            object["text"] = text
            for key in ["morning", "evening"] {
                if var window = object[key] as? [String: Any] {
                    window["text"] = text
                    object[key] = window
                }
            }
        }
        return try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
    }

    @Test("新决定不存文字：detail 顶层与时窗里都没有 \"text\"；有没有一行（时窗）与语言无关")
    func decisionsCarryNoText() throws {
        #expect(ActionEngine.version == "1.2.0" && ActionEngine.libraryTag == "actions-v2")
        for decision in Self.decisions() {
            let json = String(decoding: try S.canonicalJSON(decision), as: UTF8.self)
            #expect(!json.contains("\"text\""), "\(json)")
            #expect(decision.legacyText == nil)
            #expect((decision.line != nil) == (decision.morning != nil || decision.evening != nil))
            for language in CopyLanguage.allCases {
                #expect((decision.text(language) != nil) == (decision.line != nil))
            }
        }
    }

    @Test("两种语言渲染同一行：B 的钟点按语言写（11 PM / 23:00），巩固句按被巩固的动作")
    func rendersPerLanguage() throws {
        let bedtime = try #require(Self.decisions().first)
        let minute = try #require(bedtime.parameters.bedtimeMinuteOfDay)
        let chinese = try #require(bedtime.text(.zhHans))
        let english = try #require(bedtime.text(.en))
        #expect(chinese.contains(ClockText.text(minuteOfDay: minute, language: .zhHans)))
        #expect(english.contains(ClockText.text(minuteOfDay: minute, language: .en)))
        #expect(bedtime.line == .action(.bedtime, variant: bedtime.variant, parameters: bedtime.parameters))
        let lines = ActionSubtitle.lines(decision: bedtime, at: S.at(S.t, 21), walkedMinutes: 0, language: .en)
        let advice = DayAdvice.bedtime(minuteOfDay: minute)
        #expect(lines == ActionLines(now: english, fromEvening: english, nowAdvice: advice, eveningAdvice: advice))
        let consolidation = Self.decisions()[2]
        #expect(consolidation.line == .consolidation(after: .extraSleep, variant: 0))
        #expect(consolidation.text(.zhHans) == "昨晚睡够了，今天照旧" && consolidation.text(.en) == "Slept enough. Carry on")
        #expect(Self.decisions()[3].line == nil && Self.decisions()[3].text(.en) == nil)
    }

    @Test("1.0.0 旧事件（actions-v1）：照常解码，文字进 legacyText；按 v1 的模板重渲染（C 仍是「多睡」），两种语言都用现在的字")
    func legacyEventsReRender() throws {
        // The stored words, then the words of today. The walk's and the easy day's changed on 25 December 2026 (D-UI-25) without a new
        // library tag, so an old decision is said in the new ones.
        let cases: [(ActionID, ActionParameters, Int, ActionID?, String, String, String)] = [
            (.walk, ActionParameters(walkMinutes: 25), 0, nil, "今天走 25 分钟，够了", "今天走 25 分钟", "Walk 25 min today"),
            (.walk, ActionParameters(walkMinutes: 45), 1, nil, "走 45 分钟就好", "出门走 45 分钟", "Take a 45-min walk"),
            (.bedtime, ActionParameters(bedtimeMinuteOfDay: 23 * 60 + 30), 1, nil, "23:30 前上床", "23:30 前上床", "Get to bed by 11:30 PM"),
            (.bedtime, ActionParameters(bedtimeMinuteOfDay: 0), 0, nil, "今晚 00:00 前躺下", "今晚 00:00 前躺下", "In bed by 12 AM"),
            (.extraSleep, ActionParameters(extraSleepMinutes: 40), 0, nil, "今晚多睡 40 分钟", "今晚多睡 40 分钟", "Sleep 40 min more"),
            (.easyDay, .none, 1, nil, "今天轻松点动", "今天别太累", "Keep it light today"),
            (.hold, .none, 1, .walk, "走得不错，照旧就好", "走得不错，照旧就好", "Walking well. Carry on"),
        ]
        let template = try #require(Self.decisions().first)
        for (action, parameters, variant, consolidated, stored, chinese, english) in cases {
            let decision = DailyActionDecision(
                cycleID: template.cycleID, dayIndex: template.dayIndex, decidedAt: template.decidedAt, action: action,
                chosenSource: template.chosenSource, parameters: parameters, variant: variant, consolidatedAfter: consolidated,
                legacyText: nil, morning: template.morning, evening: template.evening, evaluation: template.evaluation,
                blocked: template.blocked, deviceInconsistent: false, engineVersion: "1.0.0", libraryTag: ActionEngine.legacyLibraryTagV1,
                supersedesDecidedAt: nil, maskedBySystemState: nil
            )
            let decoded = try S.decoder.decode(DailyActionDecision.self, from: Self.legacyJSON(decision, text: stored))
            #expect(decoded.legacyText == stored)
            #expect(decoded.morning == template.morning && decoded.evening == template.evening, "时窗里的旧 text 键忽略")
            #expect(decoded.text(.zhHans) == chinese)
            #expect(decoded.text(.en) == english)
            #expect(decoded.isIssued == decision.isIssued && decoded.issued == decision.issued, "冷却与轮换只看序号，与文字无关")
        }
    }

    @Test("库标签对不上（将来换了动作库）：显示事件里存的旧文字，不翻译；没存文字为 nil")
    func foreignLibraryFallsBackToStoredText() throws {
        let decision = try #require(Self.decisions().first)
        let foreign = try S.decoder.decode(
            DailyActionDecision.self, from: Self.legacyJSON(decision, text: "今晚 23:00 前躺下", libraryTag: "actions-v0")
        )
        #expect(foreign.text(.en) == "今晚 23:00 前躺下" && foreign.text(.zhHans) == "今晚 23:00 前躺下")
        let lines = ActionSubtitle.lines(decision: foreign, at: S.at(S.t, 21), walkedMinutes: 0, language: .en)
        #expect(lines.now == "今晚 23:00 前躺下")
        let bare = try S.decoder.decode(DailyActionDecision.self, from: Self.legacyJSON(decision, text: nil, libraryTag: "actions-v0"))
        #expect(bare.text(.en) == nil)
        // 带着旧文字再编码（安全降级、下标平移会复制旧决定）：旧文字原样保留在 "text" 键。
        #expect(String(decoding: try S.canonicalJSON(foreign), as: UTF8.self).contains(#""text":"今晚 23:00 前躺下""#))
    }

    @Test("周决定：只带措辞序号，文字按语言渲染；旧缓存里的 text 键解码时忽略")
    func weeklyDecision() throws {
        let weekly = WeeklyActionSelector.decide(
            WeeklyActionInputs(
                weekIndex: 30, deliverAt: S.at(S.t, 20), daysSinceFirstScored: 200, longTermActive: true,
                aerobicDeclines: [.vo2Max], lastQualifiedVO2At: nil, acuteActive: false
            ),
            issued: []
        )
        #expect(weekly.text(.zhHans) == "本周补一次户外有氧" && weekly.text(.en) == "Add one outdoor cardio session")
        var object = try #require(try JSONSerialization.jsonObject(with: S.canonicalJSON(weekly)) as? [String: Any])
        #expect(object["text"] == nil)
        object["text"] = "本周补一次户外有氧"
        let legacy = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
        #expect(try S.decoder.decode(WeeklyActionDecision.self, from: legacy) == weekly)
    }
}
