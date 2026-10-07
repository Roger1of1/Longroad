import Experiment
import Foundation
import Testing
import VitalsCore
@testable import AppCore

/// 方法页个人实验一节的句子（阶段 6 Task 12，裁定 R-P6-13；规格 9.3 四态原话）。
@Suite("实验一节的句子：两种语言、禁用表、数字只来自占位符、四态原话（阶段 6 Task 12）")
struct ExperimentCopyTests {

    static func factor(
        _ status: ExperimentFactorDisplay.Status, of factor: ExperimentFactor = .walkLength, weakening: Bool = false
    ) -> ExperimentFactorDisplay {
        ExperimentFactorDisplay(factor: factor, status: status, recentlyWeakening: weakening)
    }

    @Test("ExperimentCopy：两种语言齐全、占位符配对、过 wellness 与 tone 表（方法页口径，statistics 不查）、数字只在占位符、无感叹号")
    func catalogRules() {
        let catalog = ExperimentCopy.catalog
        #expect(catalog.count == 23)
        #expect(CopyRules.translationIssues(catalog).isEmpty, "\(CopyRules.translationIssues(catalog))")
        for entry in catalog {
            for language in CopyLanguage.allCases {
                let text = entry.copy.text(language)
                let hits = CopyRules.forbiddenHits(in: text, language: language, lists: [.wellness, .tone])
                #expect(hits.isEmpty, "\(entry.key) \(language.rawValue)：\(hits)")
                #expect(!CopyRules.containsDigitsOutsidePlaceholders(text), "\(entry.key) \(language.rawValue)")
                #expect(!text.contains("!"), "\(entry.key)")
                #expect(!text.contains("WHOOP"), "\(entry.key)：只戴 Apple Watch 的用户也看这一页")
            }
        }
    }

    @Test("四态原话：还在观察带 n/60；够 60 后写读段数并说原因；有帮助、可能反效果、大概没差别；两种语言")
    func statusPhrases() {
        #expect(ExperimentCopy.status(Self.factor(.observing(n: 12, needed: 60)), language: .zhHans) == "还在观察（12/60）")
        #expect(ExperimentCopy.status(Self.factor(.observing(n: 12, needed: 60)), language: .en) == "Still watching (12/60)")
        #expect(ExperimentCopy.notes(Self.factor(.observing(n: 12, needed: 60)), language: .en).isEmpty, "n 不足时 n/60 就够了")
        #expect(ExperimentCopy.status(Self.factor(.helps), language: .zhHans) == "看起来有帮助")
        #expect(ExperimentCopy.status(Self.factor(.noDifferenceOrHarm), language: .zhHans) == "可能反效果")
        #expect(ExperimentCopy.status(Self.factor(.probablyNoDifference), language: .zhHans) == "大概没差别")
        #expect(ExperimentCopy.status(Self.factor(.helps), language: .en) == "Looks like it helps")
        #expect(ExperimentCopy.status(Self.factor(.noDifferenceOrHarm), language: .en) == "Possibly the opposite")
        #expect(ExperimentCopy.status(Self.factor(.probablyNoDifference), language: .en) == "Probably no difference")

        let days = Self.factor(.observing(n: 75, needed: 60, reason: .notEnoughDays))
        #expect(ExperimentCopy.status(days, language: .zhHans) == "还在观察（已有 75 个读段）")
        #expect(ExperimentCopy.notes(days, language: .zhHans) == ["有读段的日子满 56 天才下结论。"])
        #expect(ExperimentCopy.notes(Self.factor(.observing(n: 90, needed: 60, reason: .attrition)), language: .zhHans)
            == ["两档之间读完或自评的比例不一样，先不下结论。"])
        #expect(ExperimentCopy.notes(Self.factor(.observing(n: 150, needed: 60)), language: .en)
            == ["There are enough reading blocks, but the result isn't clear yet."])
        // 衰减：原因已是「在减弱」时不重复；别的态带衰减标记时多一句。
        #expect(ExperimentCopy.notes(Self.factor(.observing(n: 140, needed: 60, reason: .decaying), weakening: true), language: .zhHans)
            == ["近四周的效应在减弱，先不下结论。"])
        #expect(ExperimentCopy.notes(Self.factor(.probablyNoDifference, weakening: true), language: .zhHans) == ["近四周减弱。"])
    }

    @Test("定案写赢家（多动 = 走动 10 分钟 / 读段 25 分钟，少动 = 5 / 50）与哪一边的结论；一年回表如实说")
    func settledAndBackToTable() {
        let walkHigh = Self.factor(.settled(.fixedHigh, since: nil), of: .walkLength)
        #expect(ExperimentCopy.status(walkHigh, language: .zhHans) == "已定案：走动 10 分钟")
        #expect(ExperimentCopy.status(walkHigh, language: .en) == "Settled: 10-minute walk breaks")
        #expect(ExperimentCopy.notes(walkHigh, language: .zhHans) == ["连续两周的分析都是多动的一档有帮助。"])
        let readingHigh = Self.factor(.settled(.fixedHigh, since: nil), of: .readingInterval)
        #expect(ExperimentCopy.status(readingHigh, language: .zhHans) == "已定案：读段 25 分钟")
        let readingLow = Self.factor(.settled(.fixedLow, since: nil), of: .readingInterval)
        #expect(ExperimentCopy.status(readingLow, language: .en) == "Settled: 50-minute reading blocks")
        #expect(ExperimentCopy.notes(readingLow, language: .zhHans) == ["连续两周的分析都看不出多动的一档更好，所以留用少动的一档。"])
        #expect(ExperimentCopy.status(Self.factor(.settled(.fixedLow, since: nil), of: .walkLength), language: .zhHans) == "已定案：走动 5 分钟")
        #expect(ExperimentCopy.status(Self.factor(.backToTable(since: nil)), language: .zhHans) == "满一年没有定案，回到节奏表")
        #expect(ExperimentCopy.factorName(.walkLength, language: .zhHans) == "走动段长短")
        #expect(ExperimentCopy.factorName(.readingInterval, language: .zhHans) == "读段长短")
    }

    @Test("一节开头：运行中说「有帮助」指多动的一档；关闭、还没开始、读不出来各一句；关闭且有定案的因子多一句「已定下的仍生效」")
    func summaries() {
        #expect(ExperimentCopy.summary(ExperimentDisplay(availability: .running), language: .zhHans).first?.contains("多动的一档") == true)
        #expect(ExperimentCopy.summary(ExperimentDisplay(availability: .off), language: .zhHans) == ["个人实验已在设置里关掉，新的会话不再随机。"])
        let offSettled = ExperimentDisplay(availability: .off, factors: [Self.factor(.settled(.fixedHigh, since: nil))])
        #expect(ExperimentCopy.summary(offSettled, language: .zhHans)
            == ["个人实验已在设置里关掉，新的会话不再随机。", "已定下的结果仍是你的默认节奏。"])
        let offReturned = ExperimentDisplay(availability: .off, factors: [Self.factor(.backToTable(since: nil))])
        #expect(ExperimentCopy.summary(offReturned, language: .zhHans).count == 1, "一年回表的不是实验的结果，不说「已定下的仍生效」")
        #expect(ExperimentCopy.summary(ExperimentDisplay(availability: .notStarted), language: .en).count == 1)
        #expect(ExperimentCopy.summary(ExperimentDisplay(availability: .unavailable), language: .en)
            == ["The latest weekly look couldn't be read. The next one will try again."])
    }
}
