import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import EngineReplayLab

/// 坡度档与动作 D 的 HRV 来源的计数（实地核对 1，R-F1 的回放对照）。手搭轨迹，不跑引擎。
@Suite("SlopeTierTally：坡度档与 D 的 HRV 来源")
struct SlopeTierTallyTests {

    private func day(
        _ row: Int, band: BandPosition, swc: Bool = true, yellow: Bool = false, labels: Set<ContextLabel> = [],
        kiviniemi: Bool = false, deviation: Double? = nil
    ) -> DayTrace {
        let layers = ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: true, behavior: true, swcBand: swc)
        let base = TraceFixtures.day(row, layers: layers, labels: labels, isYellow: yellow, kiviniemi: kiviniemi, band: band)
        return DayTrace(
            row: base.row, night: base.night, isScored: true, daytimeSpan: 1, layers: base.layers, labels: base.labels,
            acute: base.acute, isYellow: base.isYellow, cusumStatistic: 0, cusumIsRed: false, cusumResidual: 0,
            rhr: nil, rhrMedian: nil, rhrMAD: nil, respiratoryZ: nil, skinTempZ: nil, threshold: 4, hasContextLabel: false,
            resetBeforeStep: false, kiviniemiTrigger: kiviniemi, band: band, longTermFindings: [], behaviorFindings: [],
            calibration: nil, activePhi: 0.4, lnRMSSDDeviation: deviation
        )
    }

    @Test("档位分布、缺档、Care 段与 Care 直接跳 Go；带层未激活的天不数")
    func tiersRunsAndFlips() {
        var days: [DayTrace] = [day(0, band: .below, swc: false)]                  // 未激活：不数
        days += (1...8).map { day($0, band: .below) }                             // 8 天 Care
        days.append(day(9, band: .above))                                          // Care → Go（台阶）
        days.append(day(10, band: .within))
        days.append(day(11, band: .below, yellow: true))                           // 急性黄 → Recover（不是 Care）
        days.append(day(12, band: .below))
        days.append(day(13, band: .below, labels: [.travel]))                      // TRAVEL → 缺档，打断 Care 段
        days.append(day(14, band: .unavailable))                                   // 7 日均值不可评估 → 缺档
        let tally = SlopeTierTally(trace: TraceFixtures.trace(days))
        #expect(tally.swcDays == 14)
        #expect(tally.tierDays == [.care: 9, .go: 1, .steady: 1, .recover: 1])
        #expect(tally.missingTierDays == 2)
        #expect(tally.careToGo == 1)
        #expect(tally.careRunsAtLeastWeek == 1)
        #expect(tally.longestCareRuns == [8])
        #expect(tally.share(.care) == 9.0 / 14.0)
        // 带下的天（含急性黄与 TRAVEL 那两天：D 的来源只看带位置）。
        #expect(tally.hrvBelowBandDays == 11)
    }

    @Test("D 的单夜骤降：Kiviniemi 且 d_t ≤ −0.23；恰在 −0.23 算、−0.22 与没有 d_t 不算；两个来源的并集")
    func dailyDropSource() {
        let days = [
            day(0, band: .within, kiviniemi: true, deviation: -0.23),
            day(1, band: .within, kiviniemi: true, deviation: -0.22),
            day(2, band: .within, kiviniemi: true, deviation: nil),
            day(3, band: .within, kiviniemi: false, deviation: -0.5),
            day(4, band: .below, kiviniemi: true, deviation: -0.4),
            day(5, band: .below),
        ]
        let tally = SlopeTierTally(trace: TraceFixtures.trace(days))
        #expect(tally.hrvDailyDropDays == 2)
        #expect(tally.hrvBelowBandDays == 2)
        #expect(tally.hrvEitherDays == 3)
    }

    @Test("合并：计数相加，每人最长 Care 段按用户拼接")
    func sums() {
        let a = SlopeTierTally(trace: TraceFixtures.trace((0..<3).map { day($0, band: .below) }))
        let b = SlopeTierTally(trace: TraceFixtures.trace([day(0, band: .above), day(1, band: .below)]))
        let sum = a + b
        #expect(sum.swcDays == 5)
        #expect(sum.tierDays == [.care: 4, .go: 1])
        #expect(sum.longestCareRuns == [3, 1])
        #expect(sum.careToGo == 0)
    }
}
