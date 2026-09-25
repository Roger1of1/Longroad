import Foundation
import Testing
@testable import Insights

/// 置信三档（裁定 R-P7-5）。
@Suite("ConfidenceAssessor：三档边界")
struct ConfidenceTests {

    private static let good = ContractFixtures.coverageFull

    private static func level(
        coverage: NightCoverage = good, nights: Int = 400, band: Bool = true, week: Int = 7, kind: SettlementKind = .final,
        haze: Haze = .clear
    ) -> ConfidenceLevel? {
        ConfidenceAssessor.level(
            coverage: coverage, baseline: BaselineDepth(validHRVNights: nights, bandEstablished: band), validNightsInWeek: week,
            settlementKind: kind, haze: haze
        )
    }

    @Test("置信：7 日窗 5 夜 + 昨夜 HRV 好 + 累计 21 → high")
    func highNeedsFiveNightsGoodAndTwentyOne() {
        #expect(Self.level(nights: 21, week: 5) == .high)
        #expect(Self.level(nights: 999, week: 7, kind: .corrected) == .high)
    }

    @Test("置信：7 日窗 4 夜 → medium；累计 20 → low；昨夜 HRV 降低或没有、临时结算 → medium")
    func mediumAndLowBoundaries() {
        #expect(Self.level(nights: 21, week: 4) == .medium)
        #expect(Self.level(nights: 21, week: 3) == .medium)
        #expect(Self.level(nights: 20, week: 5) == .low)
        let reduced = NightCoverage(
            sleepDetected: true, recoveryScored: true, inBedHours: 8, asleepHours: 7, hrvQuality: .reduced, channelsPresent: [],
            watchWearHours: nil, watchWearAdequate: false
        )
        #expect(Self.level(coverage: reduced, week: 7) == .medium)
        #expect(Self.level(coverage: ContractFixtures.coverageEmpty, week: 7) == .medium)
        #expect(Self.level(week: 7, kind: .provisional) == .medium)
        #expect(Self.level(week: 7, haze: .partial([.watchWearLow])) == .low)
    }

    @Test("置信：haze 全 → nil；带未建立或 7 日窗 < 3 夜也没有档")
    func fullHazeHasNoLevel() {
        #expect(Self.level(haze: .full([.travelNotAssessed])) == nil)
        #expect(Self.level(band: false) == nil)
        #expect(Self.level(week: 2) == nil)
    }

    @Test("BaselineDepth 的暂定边界 21：20 暂定、21 不暂定；累计封顶 999、负数按 0")
    func tentativeBoundaryIsTwentyOne() {
        #expect(BaselineDepth(validHRVNights: 20, bandEstablished: true).isTentative)
        #expect(!BaselineDepth(validHRVNights: 21, bandEstablished: true).isTentative)
        #expect(BaselineDepth(validHRVNights: 5_000, bandEstablished: true).validHRVNights == 999)
        #expect(BaselineDepth(validHRVNights: -3, bandEstablished: false).validHRVNights == 0)
        #expect(InsightsConstants.Readiness.tentativeBelowValidNights == 21)
    }
}
