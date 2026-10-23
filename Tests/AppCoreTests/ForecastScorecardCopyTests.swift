import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import AppCore

/// 记分卡的句子（阶段 7 Task 26，裁定 R-P7-F6；校准清单第 73 条）。
@Suite("记分卡的句子：两种语言、三张禁用表、数字只来自占位符、结论照直说")
struct ForecastScorecardCopyTests {

    static func card(forecast: Int, cloudy: Int, persistence: Int, total: Int = 40,
                     versusCloudy: ForecastBaselineComparison, versusPersistence: ForecastBaselineComparison) -> ForecastScorecard {
        ForecastScorecard(
            evaluatedAt: Fixture.at(day: 28, hour: 0), sceneVersion: SceneEngine.version, labels: total,
            forecast: ForecastHitRate(hits: forecast, total: total), alwaysCloudy: ForecastHitRate(hits: cloudy, total: total),
            persistence: ForecastHitRate(hits: persistence, total: total),
            versusAlwaysCloudy: versusCloudy, versusPersistence: versusPersistence, parameters: .initial
        )
    }

    @Test("目录：两种语言齐全、占位符配对、三张禁用表都不中、模板里没有数字")
    func catalogRules() {
        let catalog = ForecastScorecardCopy.catalog
        #expect(catalog.count == 5)
        #expect(CopyRules.translationIssues(catalog).isEmpty, "\(CopyRules.translationIssues(catalog))")
        for entry in catalog {
            for language in CopyLanguage.allCases {
                let text = entry.copy.text(language)
                #expect(CopyRules.forbiddenHits(in: text, language: language, lists: CopyRules.allLists).isEmpty, "\(entry.key) \(language.rawValue)")
                #expect(!CopyRules.containsDigitsOutsidePlaceholders(text), "\(entry.key) \(language.rawValue)")
                #expect(!text.contains("!"))
            }
        }
    }

    @Test("渲染：命中率与两个基线并列；两个都「更好」才说更准，有一个「不比它好」就照直说，其余说还说不上")
    func rendersVerdicts() {
        let better = Self.card(forecast: 26, cloudy: 12, persistence: 14, versusCloudy: .better, versusPersistence: .better)
        #expect(ForecastScorecardCopy.lines(better, language: .en) == [
            "Over your last 40 energy answers, the weather matched your energy 65% of the time. For comparison, always saying cloudy matched 30%, and repeating your previous energy answer matched 35%.",
            "So far the forecast does better than both simple rules.",
        ])
        #expect(ForecastScorecardCopy.lines(better, language: .zhHans) == [
            "最近 40 条精力回答里，天气与你的精力对上了 65%。作为对照，一直报多云对上 30%，照抄上一条精力回答对上 35%。",
            "到目前为止，预报比这两个简单规则都准。",
        ])
        let worse = Self.card(forecast: 14, cloudy: 12, persistence: 16, versusCloudy: .indistinguishable, versusPersistence: .notBetter)
        #expect(ForecastScorecardCopy.lines(worse, language: .zhHans).last == "预报目前不比简单规则好。")
        #expect(ForecastScorecardCopy.lines(worse, language: .en).last == "Right now the forecast is no better than a simple rule.")
        let unclear = Self.card(forecast: 20, cloudy: 15, persistence: 16, versusCloudy: .better, versusPersistence: .indistinguishable)
        #expect(ForecastScorecardCopy.lines(unclear, language: .zhHans).last == "到目前为止，预报还说不上比简单规则准。")
        #expect(ForecastScorecardCopy.lines(nil, language: .en) == ["The forecast gets a score once there are 21 energy answers to check it against."])
    }
}
