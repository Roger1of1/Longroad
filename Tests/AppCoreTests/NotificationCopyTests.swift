import Foundation
import ModelEngine
import Testing
@testable import AppCore

/// 占位文案（阶段 4 Task 12 规则 C）：定稿在 UI 阶段，这里只保证四要素都能落进文字、且不出现规格 7.4 的禁用词。
@Suite("通知占位文案（规格 7.4）")
struct NotificationCopyTests {
    /// 规格 7.4「文案不出现"疾病 / 风险 / 死亡"，不出现 ARL、后验等统计术语」；「应该 / 必须」是本项目文案的一贯禁令（规格 8.5）。
    static let bannedWords = ["疾病", "风险", "死亡", "ARL", "后验", "应该", "必须"]

    static var allFacts: [NotificationFacts] {
        var facts: [NotificationFacts] = []
        let causes: [CauseHint?] = [.label("TRAINING"), .label("LATE"), .label("WEEKEND"), .label("TRAVEL"), .commonExternal, nil]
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
                        for action in [String?.none, "周末走一次长路"] {
                            facts.append(NotificationFacts(
                                layer: layer, featureKey: key.rawValue, worsening: worsening, consecutiveNights: nil,
                                windowWeeks: 8, cause: cause, action: action
                            ))
                        }
                    }
                }
            }
        }
        facts.append(NotificationFacts(
            layer: .behavior, featureKey: nil, worsening: nil, consecutiveNights: nil, windowWeeks: nil, cause: nil, action: "周末走一次长路"
        ))
        facts.append(NotificationFacts(
            layer: .longTerm, featureKey: "unknownKey", worsening: true, consecutiveNights: nil, windowWeeks: 8, cause: .covariate("x"), action: nil
        ))
        return facts
    }

    @Test("占位文案不含禁用词（疾病、风险、死亡、ARL、后验、应该、必须）")
    func placeholderCopyAvoidsBannedWords() {
        for facts in Self.allFacts {
            let copy = NotificationCopy.render(facts)
            #expect(!copy.title.isEmpty && !copy.body.isEmpty)
            for word in Self.bannedWords {
                #expect(!copy.title.contains(word) && !copy.body.contains(word), "\(facts) 的文案含「\(word)」")
            }
        }
    }

    @Test("四要素落进文字：连续 N 晚、指名的原因、非医疗判断；周报写 8 周累计与一件事")
    func placeholderCopyCarriesFacts() {
        let acute = NotificationCopy.render(NotificationFacts(
            layer: .acute, featureKey: "sleepRHR", worsening: true, consecutiveNights: 3, windowWeeks: nil,
            cause: .label("TRAINING"), action: nil
        ))
        #expect(acute.body.contains("连续 3 晚"))
        #expect(acute.body.contains("训练"))
        #expect(acute.body.contains("不是医疗判断"))
        let common = NotificationCopy.render(NotificationFacts(
            layer: .acute, featureKey: "sleepRHR", worsening: true, consecutiveNights: 2, windowWeeks: nil, cause: .commonExternal, action: nil
        ))
        for benign in ["饮酒", "旅行", "大强度训练", "疫苗", "月经周期", "卧室过热"] {
            #expect(common.body.contains(benign), "常见外因要列出「\(benign)」（规格 7.1 文案）")
        }
        let weekly = NotificationCopy.render(NotificationFacts(
            layer: .longTerm, featureKey: "vo2Max", worsening: true, consecutiveNights: nil, windowWeeks: 8,
            cause: .covariate("steps"), action: "周末走一次长路"
        ))
        #expect(weekly.body.contains("8 周累计"))
        #expect(weekly.body.contains("步数"))
        #expect(weekly.body.contains("周末走一次长路"))
    }
}
