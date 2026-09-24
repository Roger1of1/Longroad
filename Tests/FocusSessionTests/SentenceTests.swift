import Foundation
import Testing
import VitalsCore
@testable import FocusSession

@Suite("成本句（规格 10.5：中文 ≤ 20 字、英文 ≤ 40，阶段 5 copy-en）")
struct SentenceTests {
    func cost(seated: Int, elevation: Double?, slope: Double? = nil, recovery: Double?, coverage: Double = 1) -> FocusCost {
        FocusCost(elevationBPM: elevation, slopePer10Min: slope, recoveryMinutes: recovery, seatedMinutes: seated, hrCoverage: coverage)
    }

    func sentence(_ cost: FocusCost, _ language: CopyLanguage = .zhHans) -> String {
        FocusCostCalculator.sentence(cost, language: language)
    }

    @Test("句子示例「坐了 95 分钟，心率略高，起身后落得快」/ \"Sat 95 min, HR a bit high, fast drop after walks\"")
    func literalExample() {
        #expect(sentence(cost(seated: 95, elevation: 10, slope: 1, recovery: 3)) == "坐了 95 分钟，心率略高，起身后落得快")
        #expect(sentence(cost(seated: 95, elevation: 10, slope: 1, recovery: 3), .en) == "Sat 95 min, HR a bit high, fast drop after walks")
    }

    @Test("两种语言：最长组合仍三段齐全，全部分档组合都不超各自上限、说同样多的分句")
    func longestCombinationFits() {
        let longest = sentence(cost(seated: 180, elevation: 3, recovery: 12))
        #expect(longest == "坐了 180 分钟，心率跟平时一样，起身后落得慢")
        #expect(FocusCostCalculator.characterCount(longest) == 20)
        let rising = sentence(cost(seated: 180, elevation: 20, slope: 5, recovery: 12))
        #expect(rising == "坐了 180 分钟，心率一路往上，起身后落得慢")
        #expect(FocusCostCalculator.characterCount(rising) <= FocusConstants.Cost.maxSentenceLength(.zhHans))
        #expect(sentence(cost(seated: 180, elevation: 20, slope: 5, recovery: 8), .en) == "Sat 180 min, HR kept rising, usual drop after walks")
        #expect(FocusCostCalculator.characterCount(sentence(cost(seated: 180, elevation: 20, slope: 5, recovery: 8), .en)) == 40)
        #expect(FocusConstants.Cost.maxSentenceLength(.zhHans) == 20 && FocusConstants.Cost.maxSentenceLength(.en) == 40)
        // 所有分档组合穷举：两种语言都不超上限，分句数相同（没有哪种语言因为长而丢尾段）。
        for seated in [1, 99, 180] {
            for elevation in [0.0, 10, 20] {
                for slope in [nil, 5.0] {
                    for recovery in [nil, 3.0, 8, 12] {
                        let value = cost(seated: seated, elevation: elevation, slope: slope, recovery: recovery)
                        let chinese = sentence(value)
                        let english = sentence(value, .en)
                        #expect(FocusCostCalculator.characterCount(chinese) <= FocusConstants.Cost.maxSentenceLength(.zhHans))
                        #expect(FocusCostCalculator.characterCount(english) <= FocusConstants.Cost.maxSentenceLength(.en), "\(english)")
                        #expect(chinese.hasPrefix("坐了 \(seated) 分钟") && english.hasPrefix("Sat \(seated) min"))
                        #expect(recovery == nil || chinese.contains("起身后"))
                        #expect(recovery == nil || english.hasSuffix("after walks"))
                        #expect(chinese.components(separatedBy: "，").count == english.components(separatedBy: ", ").count, "\(english)")
                        #expect(!english.contains("!"))
                    }
                }
            }
        }
    }

    @Test("超长按尾段丢弃")
    func overlongDropsTail() {
        let chinese = sentence(cost(seated: 10_000, elevation: 3, recovery: 12))
        #expect(chinese == "坐了 10000 分钟，心率跟平时一样")
        #expect(FocusCostCalculator.characterCount(chinese) <= 20)
        let english = sentence(cost(seated: 10_000_000_000, elevation: 20, slope: 5, recovery: 8), .en)
        #expect(english == "Sat 10000000000 min, HR kept rising")
    }

    @Test("斜率成立时「一路往上」替代高多少；恰好 2 不算")
    func risingReplacesElevation() {
        #expect(sentence(cost(seated: 60, elevation: 20, slope: 2.5, recovery: nil)) == "坐了 60 分钟，心率一路往上")
        #expect(sentence(cost(seated: 60, elevation: 20, slope: 2, recovery: nil)) == "坐了 60 分钟，心率高不少")
        #expect(sentence(cost(seated: 60, elevation: 20, slope: 2, recovery: nil), .en) == "Sat 60 min, HR quite high")
    }

    @Test("覆盖不足只说坐了多久；无坐无心率给空串；英文从回落开始时句首大写")
    func coverageAndEmpty() {
        #expect(sentence(cost(seated: 95, elevation: 10, recovery: 3, coverage: 0.5)) == "坐了 95 分钟")
        #expect(sentence(cost(seated: 95, elevation: 10, recovery: 3, coverage: 0.5), .en) == "Sat 95 min")
        #expect(sentence(cost(seated: 0, elevation: nil, recovery: nil, coverage: 0)) == "")
        #expect(sentence(cost(seated: 0, elevation: nil, recovery: nil, coverage: 0), .en) == "")
        #expect(sentence(cost(seated: 0, elevation: nil, recovery: 3), .en) == "Fast drop after walks")
        #expect(sentence(cost(seated: 0, elevation: 3, recovery: nil), .en) == "HR as usual")
    }

    @Test("回落三档边界 5/10")
    func recoveryTiers() {
        #expect(FocusCostCalculator.recoveryWording(5).zhHans == "起身后落得快")
        #expect(FocusCostCalculator.recoveryWording(5.5).zhHans == "起身后一般")
        #expect(FocusCostCalculator.recoveryWording(10).zhHans == "起身后一般")
        #expect(FocusCostCalculator.recoveryWording(10.5).zhHans == "起身后落得慢")
        #expect(FocusCostCalculator.recoveryWording(10.5).en == "slow drop after walks")
    }

    @Test("字数只数字母与数字")
    func characterCountIgnoresPunctuation() {
        #expect(FocusCostCalculator.characterCount("坐了 95 分钟，心率略高，起身后落得快") == 16)
        #expect(FocusCostCalculator.characterCount("Sat 95 min, HR a bit high, fast drop after walks") == 36)
        #expect(FocusCostCalculator.characterCount("") == 0)
    }

    @Test("措辞目录：两种语言齐全、占位符配对、无禁用词；数字只来自 {minutes}")
    func wordingCatalog() {
        let catalog = FocusConstants.Cost.Wording.catalog
        #expect(CopyRules.translationIssues(catalog).isEmpty, "\(CopyRules.translationIssues(catalog))")
        for entry in catalog {
            for language in CopyLanguage.allCases {
                let text = entry.copy.text(language)
                #expect(CopyRules.forbiddenHits(in: text, language: language, lists: CopyRules.allLists).isEmpty, "\(text)")
                #expect(!CopyRules.containsDigitsOutsidePlaceholders(text), "\(text)")
            }
        }
    }
}
