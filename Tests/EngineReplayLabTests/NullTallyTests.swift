import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import EngineReplayLab

@Suite("NullTally：计数、合并口径与暴露天数")
struct NullTallyTests {

    private typealias F = TraceFixtures

    @Test("红色 7 天内并为一个事件；越阈段只被未越阈的观测夜打断")
    func redEventsAndOverThresholdEpisodes() {
        let days = [
            F.day(0, statistic: 5, isRed: false),            // 越阈（5 > 4）
            F.day(1, statistic: 6, isRed: true),             // 越阈、红
            F.day(2, statistic: 0, residual: 0),             // 未越阈 → 段结束
            F.day(3, statistic: 5, residual: nil),           // 缺失：不算越阈，也不打断
            F.day(8, statistic: 5, isRed: true),             // 距上次红 7 行 → 同一事件
            F.day(9, statistic: 5, residual: nil),
            F.day(10, statistic: 5),                         // 越阈（与第 8 行同段，缺失不打断）
            F.day(20, statistic: 5, isRed: true),            // 距上次红 12 行 → 新事件
        ]
        let tally = NullTally(trace: F.trace(days), user: F.user())
        #expect(tally.reds == 3)
        #expect(tally.redEvents == 2)
        #expect(tally.overThresholdNights == 5)
        #expect(tally.overThresholdEpisodes == 2)
        #expect(tally.cusumDays == 8)
    }

    @Test("R0 夜的越阈按 h × 1.5 判")
    func contextNightsUseScaledThreshold() {
        let plain = F.day(0, statistic: 5, threshold: 4)
        let context = F.day(1, statistic: 5, threshold: 4, hasContextLabel: true)
        #expect(plain.isOverThreshold)
        #expect(!context.isOverThreshold)
    }

    @Test("黄夜相邻并为一簇；R3 撤销按终态改标的连续段计")
    func yellowClustersAndImmuneRevocations() {
        let days = (0..<10).map { row in F.day(row, isYellow: [2, 3, 4, 7].contains(row)) }
        let relabels: [Int: ContextLabel] = [2: .transientImmune, 3: .transientImmune, 6: .exogenous, 8: .transientImmune]
        let tally = NullTally(trace: F.trace(days, relabels: relabels), user: F.user())
        #expect(tally.yellowNights == 4)
        #expect(tally.yellowClusters == 2)
        #expect(tally.immuneRevocations == 2)
    }

    @Test("长期层相邻两次评估同类并为一段；行为层相邻两周并为一段；含发现的周去重")
    func findingEpisodesAndWeeks() {
        let vo2Down = F.longTermFinding(.vo2Max, improvement: false, at: 0)
        let rhrUp = F.longTermFinding(.sleepRHR, improvement: true, at: 0)
        var days = (0..<100).map { F.day($0) }
        days[28] = F.day(28, longTerm: [vo2Down])
        days[56] = F.day(56, longTerm: [vo2Down, rhrUp])       // vo2↓ 与上一段相连；rhr↑ 新段
        days[84] = F.day(84, longTerm: [rhrUp])                // rhr↑ 相连
        days[10] = F.day(10, behavior: [F.behaviorFinding(.steps)])
        days[17] = F.day(17, behavior: [F.behaviorFinding(.steps), F.behaviorFinding(.sleepOnsetShift)])
        days[40] = F.day(40, behavior: [F.behaviorFinding(.steps)])   // 与第 17 行隔 23 行 → 新段
        let user = F.user()
        let tally = NullTally(trace: F.trace(days), user: user)
        #expect(tally.longTermTotal == 4)
        #expect(tally.longTermEpisodes == 2)
        #expect(tally.longTermFindings[LongTermCategory(key: .vo2Max, isImprovement: false)] == 2)
        #expect(tally.behaviorTotal == 4)
        #expect(tally.behaviorEpisodes == 3)
        #expect(tally.behaviorFindings[.steps] == 3)
        let weeks = Set([10, 17, 28, 40, 56, 84].map { (user.nights[$0].dayNumber + 3) / 7 })
        #expect(tally.findingWeeks == weeks.count)
        #expect(tally.falsePushes == tally.redEvents + weeks.count)
    }

    @Test("未激活的层不计暴露；SWC 激活日才数 Kiviniemi")
    func exposureFollowsActiveLayers() {
        let cold = ActiveLayers(acuteRules: false, acuteCUSUM: false, longTerm: false, behavior: false, swcBand: false)
        let days = [
            F.day(0, layers: cold, kiviniemi: true),
            F.day(1, kiviniemi: true, band: .below),
            F.day(2),
        ]
        let tally = NullTally(trace: F.trace(days), user: F.user())
        #expect(tally.days == 3)
        #expect(tally.swcDays == 2)
        #expect(tally.kiviniemiDays == 1)
        #expect(tally.bandBelowDays == 1)
        #expect(tally.cusumDays == 2)
    }

    @Test("相加逐项相加；率按 365.25 天折算，暴露为 0 时 nil")
    func additionAndRates() {
        var a = NullTally()
        a.reds = 2
        a.cusumDays = 365
        a.behaviorFindings[.steps] = 1
        var b = NullTally()
        b.reds = 1
        b.cusumDays = 365
        b.behaviorFindings[.steps] = 2
        let sum = a + b
        #expect(sum.reds == 3)
        #expect(sum.behaviorFindings[.steps] == 3)
        #expect(NullTally.rate(3, perDays: 730) == 3 / (730 / 365.25))
        #expect(NullTally.rate(3, perDays: 0) == nil)
    }
}
