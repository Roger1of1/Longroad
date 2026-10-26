import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import AppCore

/// 占位文案（阶段 4 Task 12 规则 C；阶段 5 copy-en 两种语言）：定稿在 UI 阶段，这里只保证四要素都能落进文字、两种语言齐全，
/// 且不出现禁用词（`ForbiddenList` 三张表：规格 7.4 / 8.5 与 FDA 一般健康口径）。
@Suite("通知占位文案（规格 7.4）")
struct NotificationCopyTests {

    static var allFacts: [NotificationFacts] {
        var facts: [NotificationFacts] = []
        let causes: [CauseHint?] = ContextLabel.allCases.map { CauseHint.label($0.rawValue) }
            + [.label("UNKNOWN"), .covariate("steps"), .commonExternal, nil]
        for cause in causes {
            for nights in [2, 3, 7] {
                facts.append(NotificationFacts(
                    layer: .acute, featureKey: FeatureKey.sleepRHR.rawValue, worsening: true, consecutiveNights: nights,
                    windowWeeks: nil, cause: cause, action: nil
                ))
            }
        }
        for key in FeatureKey.allCases {
            for layer in [NotificationLayer.longTerm, .behavior] {
                for worsening in [true, false] {
                    for cause in [CauseHint?.none, .covariate("steps"), .covariate("totalSleepTime")] {
                        for variant in [Int?.none, 0, 1] {
                            facts.append(NotificationFacts(
                                layer: layer, featureKey: key.rawValue, worsening: worsening, consecutiveNights: nil,
                                windowWeeks: 8, cause: cause, action: nil, actionID: variant.map { _ in "W" }, actionVariant: variant
                            ))
                        }
                    }
                }
            }
        }
        for variant in [0, 1] {
            facts.append(NotificationFacts(
                layer: .behavior, featureKey: nil, worsening: nil, consecutiveNights: nil, windowWeeks: nil, cause: nil, action: nil,
                actionID: "W", actionVariant: variant
            ))
        }
        facts.append(NotificationFacts(
            layer: .longTerm, featureKey: "unknownKey", worsening: true, consecutiveNights: nil, windowWeeks: 8, cause: .covariate("x"), action: nil
        ))
        return facts
    }

    @Test("两种语言：占位文案非空、不中三张禁用表、无感叹号；数字只有「连续 N 晚」「N 周」（裁定 R-P5-A9）")
    func placeholderCopyAvoidsBannedWords() {
        for facts in Self.allFacts {
            for language in CopyLanguage.allCases {
                let copy = NotificationCopy.render(facts, language: language)
                #expect(!copy.title.isEmpty && !copy.body.isEmpty)
                for text in [copy.title, copy.body] {
                    let hits = CopyRules.forbiddenHits(in: text, language: language, lists: CopyRules.allLists)
                    #expect(hits.isEmpty, "\(facts) 的文案含 \(hits)：\(text)")
                    #expect(!text.contains("!") && !text.contains("！"))
                }
                // 去掉晚数与周数之后不剩数字。
                var stripped = copy.title + copy.body
                for number in [facts.consecutiveNights, facts.windowWeeks].compactMap({ $0 }) {
                    stripped = stripped.replacingOccurrences(of: String(number), with: "")
                }
                if facts.layer == .acute {
                    stripped = stripped.replacingOccurrences(of: String(facts.consecutiveNights ?? 0), with: "")
                }
                #expect(!CopyRules.containsDigitsOutsidePlaceholders(stripped), "\(stripped)")
            }
        }
    }

    @Test("目录：两种语言齐全、占位符配对；模板本身无数字、无禁用词")
    func catalog() {
        let catalog = NotificationCopy.catalog + NotificationPlan.catalog
        #expect(CopyRules.translationIssues(catalog).isEmpty, "\(CopyRules.translationIssues(catalog))")
        for entry in catalog {
            for language in CopyLanguage.allCases {
                let text = entry.copy.text(language)
                #expect(!CopyRules.containsDigitsOutsidePlaceholders(text), "\(entry.key)")
                #expect(CopyRules.forbiddenHits(in: text, language: language, lists: CopyRules.allLists).isEmpty, "\(entry.key)")
            }
        }
    }

    @Test("四要素落进文字：连续 N 晚、指名的原因、一件事（健康框架，不下判断）；周报写 8 周累计与一件事")
    func placeholderCopyCarriesFacts() {
        let facts = NotificationFacts(
            layer: .acute, featureKey: "sleepRHR", worsening: true, consecutiveNights: 3, windowWeeks: nil,
            cause: .label("TRAINING"), action: nil
        )
        let acute = NotificationCopy.render(facts, language: .zhHans)
        #expect(acute.title == "身体出现了负荷信号")
        #expect(acute.body.contains("连续 3 晚"))
        #expect(acute.body.contains("训练"))
        #expect(acute.body.hasSuffix("今天放轻松，好好休息。"), "四要素之四：一件事")
        #expect(!acute.body.contains("医疗") && !acute.body.contains("良性"))
        let english = NotificationCopy.render(facts, language: .en)
        #expect(english.title == "Your body is showing signs of strain")
        #expect(english.body == "Your sleeping resting heart rate has been above your usual range for 3 nights in a row. "
            + "Most likely reason: hard training in the past day or two. Other common everyday reasons: alcohol, travel, hard training, "
            + "a recent vaccine, your menstrual cycle, a warm bedroom. Take it easy today and rest well.")

        let common = NotificationCopy.render(NotificationFacts(
            layer: .acute, featureKey: "sleepRHR", worsening: true, consecutiveNights: 2, windowWeeks: nil, cause: .commonExternal, action: nil
        ), language: .zhHans)
        for everyday in ["饮酒", "旅行", "大强度训练", "疫苗", "月经周期", "卧室过热"] {
            #expect(common.body.contains(everyday), "常见外因要列出「\(everyday)」（规格 7.1 文案）")
        }
        let weeklyFacts = NotificationFacts(
            layer: .longTerm, featureKey: "vo2Max", worsening: true, consecutiveNights: nil, windowWeeks: 8,
            cause: .covariate("steps"), action: nil, actionID: "W", actionVariant: 0
        )
        let weekly = NotificationCopy.render(weeklyFacts, language: .zhHans)
        #expect(weekly.body.contains("8 周累计"))
        #expect(weekly.body.contains("步数"))
        #expect(weekly.body.hasSuffix("这周的一件事：本周补一次户外有氧"))
        let weeklyEnglish = NotificationCopy.render(weeklyFacts, language: .en)
        #expect(weeklyEnglish.title == "This week's change")
        #expect(weeklyEnglish.body == "Your cardio fitness has trended worse over the past 8 weeks, by more than a meaningful amount. "
            + "Your step count also declined over the same period, which may be related. One thing this week: Add one outdoor cardio session")
    }

    @Test("夜间 HRV 的周报（裁定 R-F2）：说「走低 / 走高」不说「变差 / 变好」；走低且没有协变量时补一句常见日常因素，有步数协变量时指名步数")
    func hrvWeeklyCopy() {
        func facts(worsening: Bool, cause: CauseHint?) -> NotificationFacts {
            NotificationFacts(
                layer: .longTerm, featureKey: FeatureKey.lnRMSSD.rawValue, worsening: worsening, consecutiveNights: nil,
                windowWeeks: 8, cause: cause, action: nil
            )
        }
        let lower = NotificationCopy.render(facts(worsening: true, cause: nil), language: .en)
        #expect(lower.title == "This week's change")
        #expect(lower.body == "Your overnight heart rate variability has trended lower over the past 8 weeks, by more than a meaningful amount. "
            + "It often moves with sleep, stress, alcohol and training load.")
        let lowerZh = NotificationCopy.render(facts(worsening: true, cause: nil), language: .zhHans)
        #expect(lowerZh.body == "夜间心率变异性 8 周累计走低，幅度超过了有意义的门槛。它常随睡眠、压力、饮酒和训练量起伏。")
        let withSteps = NotificationCopy.render(facts(worsening: true, cause: .covariate("steps")), language: .en)
        #expect(withSteps.body == "Your overnight heart rate variability has trended lower over the past 8 weeks, by more than a meaningful amount. "
            + "Your step count also declined over the same period, which may be related.")
        let higher = NotificationCopy.render(facts(worsening: false, cause: nil), language: .zhHans)
        #expect(higher.body == "夜间心率变异性 8 周累计走高，幅度超过了有意义的门槛。")
        let higherEnglish = NotificationCopy.render(facts(worsening: false, cause: nil), language: .en)
        #expect(!higherEnglish.body.contains("worse") && !higherEnglish.body.contains("better"))
        // 别的特征不受影响：睡眠 RHR 仍是「变差」。
        let rhr = NotificationCopy.render(NotificationFacts(
            layer: .longTerm, featureKey: FeatureKey.sleepRHR.rawValue, worsening: true, consecutiveNights: nil, windowWeeks: 8,
            cause: nil, action: nil
        ), language: .zhHans)
        #expect(rhr.body == "睡眠静息心率 8 周累计变差，幅度超过了有意义的门槛。")
    }

    @Test("心肺通道的周报（阶段 7 Task 18）：同 HRV 说「走低 / 走高」，按真实方向——步行心率变差是走高、心率恢复变差是走低；不补 HRV 的日常因素句")
    func cardioWeeklyCopy() {
        func render(_ key: FeatureKey, worsening: Bool) -> String {
            NotificationCopy.render(NotificationFacts(
                layer: .longTerm, featureKey: key.rawValue, worsening: worsening, consecutiveNights: nil, windowWeeks: 8, cause: nil, action: nil
            ), language: .zhHans).body
        }
        #expect(render(.walkingHeartRate, worsening: true) == "步行心率 8 周累计走高，幅度超过了有意义的门槛。")
        #expect(render(.walkingHeartRate, worsening: false) == "步行心率 8 周累计走低，幅度超过了有意义的门槛。")
        #expect(render(.heartRateRecovery, worsening: true) == "心率恢复 8 周累计走低，幅度超过了有意义的门槛。")
        #expect(render(.heartRateRecovery, worsening: false) == "心率恢复 8 周累计走高，幅度超过了有意义的门槛。")
        let english = NotificationCopy.render(NotificationFacts(
            layer: .longTerm, featureKey: FeatureKey.walkingHeartRate.rawValue, worsening: true, consecutiveNights: nil, windowWeeks: 8,
            cause: nil, action: nil
        ), language: .en)
        #expect(english.body == "Your walking heart rate has trended higher over the past 8 weeks, by more than a meaningful amount.")
    }

    @Test("旧记录（阶段 5 之前）只存了中文的一件事：认得出的按措辞序号重渲染成英文，认不出的原样显示（裁定 R-P5-A5）")
    func legacyWeeklyAction() {
        let legacy = NotificationFacts(
            layer: .behavior, featureKey: nil, worsening: nil, consecutiveNights: nil, windowWeeks: nil, cause: nil,
            action: "这周出门快走或跑一次", actionID: "W"
        )
        #expect(legacy.weeklyActionVariant == 1)
        #expect(NotificationCopy.render(legacy, language: .en).body == "Get outside for a brisk walk or run")
        #expect(NotificationCopy.render(legacy, language: .zhHans).body == "这周出门快走或跑一次")
        let unknown = NotificationFacts(
            layer: .behavior, featureKey: nil, worsening: nil, consecutiveNights: nil, windowWeeks: nil, cause: nil,
            action: "周末走一次长路", actionID: "W"
        )
        #expect(unknown.weeklyActionVariant == nil)
        #expect(NotificationCopy.render(unknown, language: .en).body == "周末走一次长路", "对不上模板：原样显示旧文字")
        // 新记录：只有措辞序号，旧文字为 nil。
        let current = NotificationFacts(
            layer: .behavior, featureKey: nil, worsening: nil, consecutiveNights: nil, windowWeeks: nil, cause: nil, action: nil,
            actionID: "W", actionVariant: 2
        )
        #expect(current.weeklyActionVariant == 2)
        #expect(NotificationCopy.render(current, language: .en).body == "Add one outdoor cardio session", "序号按模数取")
        // 旧 JSON（没有 actionVariant 键）照常解码。
        let json = Data(#"{"action":"本周补一次户外有氧","actionID":"W","layer":"behavior"}"#.utf8)
        let decoded = try? CanonicalJSON.decode(NotificationFacts.self, from: json)
        #expect(decoded?.actionVariant == nil && decoded?.weeklyActionVariant == 0)
    }

    @Test("通知动作标题两种语言（有用 / 无关）来自 LocalizedCopy，并在目录里（阶段 6 Task 9：原先在 app target 里写死中文）")
    func feedbackActionTitlesAreLocalized() {
        let useful = AppCoreConstants.Notification.usefulActionTitle
        let irrelevant = AppCoreConstants.Notification.irrelevantActionTitle
        #expect(useful.text(.en) == "Useful" && useful.text(.zhHans) == "有用")
        #expect(irrelevant.text(.en) == "Not relevant" && irrelevant.text(.zhHans) == "无关")
        #expect(NotificationCopy.catalog.contains { $0.copy == useful })
        #expect(NotificationCopy.catalog.contains { $0.copy == irrelevant })
        #expect(CopyRules.translationIssues([CopyEntry("useful", useful), CopyEntry("irrelevant", irrelevant)]).isEmpty)
    }
}
