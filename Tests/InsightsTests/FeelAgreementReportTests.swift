import Foundation
import Testing
import VitalsCore
@testable import Insights

/// 感觉打卡的一致率报告（R-P7-40；`FeelAgreementJob` 落、详情层与 lr-inspect 第 12 节读）与校准清单第 57 条的门：累计 ≥ 60 条，
/// 同一方向分歧 > 40% 且它的 Wilson 95% 下界 > 30% → 交 owner 裁（只提示，不改阈值）。
@Suite("感觉打卡一致率报告：编码与第 57 条的门")
struct FeelAgreementReportTests {

    /// 可比的早上打卡：`agree` 条一致、`better` 条感觉比显示好、`worse` 条感觉比显示差；库里累计 `total` 条。
    static func report(total: Int = 60, agree: Int, better: Int, worse: Int) throws -> FeelAgreementReport {
        let outcomes: [FeelAgreement] = Array(repeating: FeelAgreement.agrees, count: agree)
            + Array(repeating: FeelAgreement.feelsBetterThanData, count: better)
            + Array(repeating: FeelAgreement.feelsWorseThanData, count: worse)
        let stats = try #require(FeelAgreementStats.compute(outcomes))
        return FeelAgreementReport(weekIndex: 360, totalCheckIns: total, stats: stats)
    }

    @Test("事件种类 feelAgreement；按 CanonicalJSON 原样往返（lr-inspect 与详情层读的就是这一份）")
    func roundTrip() throws {
        let report = try Self.report(agree: 40, better: 12, worse: 8)
        #expect(FeelAgreementReport.eventKind == "feelAgreement")
        let decoded = try CanonicalJSON.decode(FeelAgreementReport.self, from: try CanonicalJSON.encode(report))
        #expect(decoded == report)
    }

    @Test("第 57 条的门：感觉比显示差 27/60（45%，下界约 33%）→ 点名「差」；感觉好 30/60 → 点名「好」；40% 整不算（要 > 40%）")
    func directionalGate() throws {
        let worse = try Self.report(agree: 33, better: 0, worse: 27)
        #expect(worse.stats.worseRate == 0.45)
        #expect(worse.directionInterval95(worse.stats.worseRate).lowerBound > 0.33)
        #expect(worse.directionalDisagreement == .feelsWorseThanData)

        let better = try Self.report(agree: 30, better: 30, worse: 0)
        #expect(better.directionalDisagreement == .feelsBetterThanData)

        let atForty = try Self.report(agree: 36, better: 0, worse: 24)
        #expect(atForty.stats.worseRate == 0.4)
        #expect(atForty.directionalDisagreement == nil)

        let agreeing = try Self.report(agree: 40, better: 12, worse: 8)
        #expect(agreeing.directionalDisagreement == nil)
    }

    @Test("第 57 条的门：比例过了 40% 但样本少、下界不到 30%（9/20 = 45%，下界约 26%）不算；累计不到 60 条不算")
    func gateNeedsPrecisionAndVolume() throws {
        let few = try Self.report(agree: 11, better: 0, worse: 9)
        #expect(few.stats.count == 20)
        #expect(few.directionInterval95(few.stats.worseRate).lowerBound < 0.30)
        #expect(few.directionalDisagreement == nil)

        let early = try Self.report(total: 59, agree: 33, better: 0, worse: 27)
        #expect(early.directionalDisagreement == nil)
    }

    @Test("两个方向都过门（好 34/60、差 26/60，下界约 44% 与 32%）时点名比例大的那个")
    func bothDirectionsPickTheLarger() throws {
        let split = try Self.report(agree: 0, better: 34, worse: 26)
        #expect(split.directionInterval95(split.stats.worseRate).lowerBound > 0.30)
        #expect(split.directionalDisagreement == .feelsBetterThanData)
    }

    @Test("方向的区间与一致率同一套 Wilson：k / n 按 n 还原 k")
    func directionIntervalMatchesWilson() throws {
        let report = try Self.report(agree: 40, better: 12, worse: 8)
        #expect(report.directionInterval95(report.stats.betterRate) == FeelAgreementStats.wilson(successes: 12, trials: 60))
        #expect(report.directionInterval95(report.stats.worseRate) == FeelAgreementStats.wilson(successes: 8, trials: 60))
    }
}
