import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import EngineReplayLab

@Suite("EffectEvaluator 与长期层变体：检出窗、延迟、背景、收紧规则")
struct EffectEvaluatorTests {

    private typealias F = TraceFixtures

    private let infection = AcuteCluster(
        kind: .infection, startNight: 10, nights: 5, peakRHR: 6, peakRespiratoryRate: 1, peakSkinTemp: 0.5, peakLnRMSSDDrop: 0.3
    )
    private let vaccine = AcuteCluster(
        kind: .vaccine, startNight: 40, nights: 3, peakRHR: 5, peakRespiratoryRate: 1, peakSkinTemp: 0.5, peakLnRMSSDDrop: 0.2
    )

    @Test("检出窗：感染到簇末 + 2 夜、疫苗首夜起 6 夜、慢变化 112 夜")
    func windows() {
        #expect(EffectEvaluator.window(of: .acute(infection)) == 10...16)
        #expect(EffectEvaluator.window(of: .acute(vaccine)) == 40...45)
        let slow = SlowChange(kind: .stepsDecline, startNight: 100, rampDays: 56, total: -2_000)
        #expect(EffectEvaluator.window(of: .slow(slow)) == 100...211)
    }

    @Test("簇形状：感染爬升–平台–回落，疫苗 1 / 0.75 / 0.3")
    func shapes() {
        #expect((9...15).map { infection.shape(atNight: $0) } == [0, 0.6, 1, 1, 0.6, 0.3, 0])
        #expect((40...43).map { vaccine.shape(atNight: $0) } == [1, 0.75, 0.3, 0])
    }

    @Test("延迟取窗内第一个事件；窗外事件不算")
    func delays() {
        #expect(EffectEvaluator.delay(eventNights: [5, 12, 14], window: 10...16) == 2)
        #expect(EffectEvaluator.delay(eventNights: [5, 17], window: 10...16) == nil)
    }

    @Test("结果：检出、背景命中、R3 撤销")
    func outcomes() {
        var days = (0..<60).map { F.day($0) }
        days[12] = F.day(12, isRed: true)
        days[11] = F.day(11, isYellow: true)
        let trace = UserRunTrace(
            scenario: .acute, effects: [.acute(infection), .acute(vaccine)], rows: [], days: days,
            finalRelabels: [40: .transientImmune, 41: .transientImmune]
        )
        var nullDays = (0..<60).map { F.day($0) }
        nullDays[42] = F.day(42, isRed: true)
        let null = UserRunTrace(scenario: .null, effects: [], rows: [], days: nullDays, finalRelabels: [:])
        let outcomes = EffectEvaluator.outcomes(trace: trace, nullTrace: null, cohort: .male)
        #expect(outcomes.count == 2)
        #expect(outcomes[0].kind == .infection && outcomes[0].delay == 2 && outcomes[0].yellowDelay == 1)
        #expect(!outcomes[0].backgroundHit)
        #expect(outcomes[1].kind == .vaccine && outcomes[1].delay == nil && outcomes[1].revoked && outcomes[1].backgroundHit)
    }

    @Test("长期层收紧：连续两次、95% 区间、1.5 × MCID")
    func longTermVariants() {
        let weak = LongTermFinding(
            key: .vo2Max, cumulativeChange: -1.2, credibleInterval: -2.3 ... -0.1,
            isImprovement: false, exceedsMDC: true, exceedsMCID: true, evaluatedAtDay: 28
        )
        let strong = F.longTermFinding(.vo2Max, improvement: false, at: 56, change: -4)
        var days = (0..<60).map { F.day($0) }
        days[28] = F.day(28, longTerm: [weak])
        days[56] = F.day(56, longTerm: [strong])
        let rows = { (rule: LongTermVariant.Rule) in LongTermVariant(rule: rule).events(in: days).map(\.row) }
        #expect(rows(.current) == [28, 56])
        #expect(rows(.consecutive) == [56])
        // weak：|Δ| 1.2 ≤ 1.19 × 半宽 1.1；strong：4 > 1.19 × 1。
        #expect(rows(.credible95) == [56])
        #expect(rows(.strongerMagnitude) == [56])
    }
}
