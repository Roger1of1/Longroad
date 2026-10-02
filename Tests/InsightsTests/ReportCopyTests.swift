import Foundation
import Testing
import VitalsCore
@testable import Insights

/// 数据产品的双语目录（计划 Task 3「文案目录」）。
@Suite("ReportCopy / ReportRenderer：禁用表、占位符、身体不适的措辞、确定性")
struct ReportCopyTests {

    private static let catalog = ReportRenderer.catalog()

    @Test("文案：全部句子过 wellness / tone / statistics 三张表（两种语言）；键前缀合法、不重复、两种语言齐全")
    func catalogPassesForbiddenLists() {
        #expect(!Self.catalog.isEmpty)
        #expect(CopyRules.translationIssues(Self.catalog).isEmpty, "\(CopyRules.translationIssues(Self.catalog))")
        for entry in Self.catalog {
            #expect(ReportCopy.keyPrefixes.contains { entry.key.hasPrefix($0) }, "\(entry.key)")
            for language in CopyLanguage.allCases {
                let text = entry.copy.text(language)
                // 免责句是 wellness 表唯一的例外（它必须说「非医疗器械」，规格 10.6）：只查另两张表。
                let lists = entry.key == ReportCopy.exportDisclaimerKey ? CopyRules.allLists.filter { $0 != .wellness } : CopyRules.allLists
                #expect(CopyRules.forbiddenHits(in: text, language: language, lists: lists).isEmpty, "\(entry.key) \(language)")
                #expect(!text.contains("!") && !text.contains("！"), "\(entry.key)")
            }
        }
        // 每个 haze 原因、每档置信都有句子。
        #expect(HazeReason.allCases.allSatisfy { reason in Self.catalog.contains { $0.key == "report.haze." + reason.rawValue } })
        #expect(Self.catalog.filter { $0.key.hasPrefix("report.confidence.") }.count == ConfidenceLevel.allCases.count)
    }

    @Test("文案：中英占位符集合相同；去掉占位符后无数字（数字只来自占位符）")
    func placeholdersPairAndNoDigits() {
        for entry in Self.catalog {
            #expect(CopyRules.placeholders(in: entry.copy.en) == CopyRules.placeholders(in: entry.copy.zhHans), "\(entry.key)")
            for language in CopyLanguage.allCases {
                #expect(!CopyRules.containsDigitsOutsidePlaceholders(entry.copy.text(language)), "\(entry.key)")
            }
        }
        #expect(CopyRules.placeholders(in: ReportCopy.baselineTentative.en) == ["needed", "nights"])
    }

    @Test("文案：「身体不适」相关句不含 sick / ill / illness（英文用 feeling unwell，中文用身体不适；良性原因说常见的日常原因）")
    func unwellWording() {
        let unwell = Self.catalog.filter { $0.key.lowercased().contains("unwell") || $0.copy.zhHans.contains("身体不适") }
        #expect(!unwell.isEmpty)
        for entry in unwell {
            #expect(CopyRules.forbiddenHits(in: entry.copy.en, language: .en, lists: [.wellness]).isEmpty, "\(entry.key)")
            let words = entry.copy.en.lowercased().split { !$0.isLetter }
            #expect(!words.contains("sick") && !words.contains("ill") && !words.contains("illness"), "\(entry.key)")
            #expect(entry.copy.en.contains("feeling unwell") && entry.copy.zhHans.contains("身体不适"), "\(entry.key)")
        }
        #expect(ReportCopy.genericEverydayReasons.en.hasPrefix("Common everyday reasons"))
        #expect(ReportCopy.genericEverydayReasons.zhHans.hasPrefix("常见的日常原因"))
    }

    @Test("渲染：同一报告两次渲染逐字相同（确定性）；顺序是 haze 原因、置信、暂定、有点不对劲（T21）、身体不适、记下的日常原因（T21）、常见原因、感觉对照（T22）、修订（T19）；数字只来自占位符")
    func renderingIsDeterministic() {
        let report = ContractFixtures.report
        for language in CopyLanguage.allCases {
            #expect(ReportRenderer.lines(for: report, language: language) == ReportRenderer.lines(for: report, language: language))
        }
        #expect(ReportRenderer.lines(for: report, language: .en) == [
            ReportCopy.hazeWatchWearLow.en, ReportCopy.hazeBodyAgeCalibrating.en, ReportCopy.confidenceHigh.en,
            ReportCopy.offSignalPossible.en, ReportCopy.userMarkedUnwell.en,
        ] + EverydayReason.allCases.map { ReportCopy.everydayReason($0).en } + [
            ReportCopy.genericEverydayReasons.en, ReportCopy.feelBetterThanData.en, ReportCopy.revisionEngineUpgraded.en,
        ])
        let tentative = ReportRenderer.lines(for: ContractFixtures.reportEmpty, language: .zhHans)
        #expect(tentative == [ReportCopy.hazeAwaitingScore.zhHans, "还在认识你的范围：已有 0 夜，需要 21 夜"])
        #expect(tentative.allSatisfy { !$0.contains("{") })
    }
}
