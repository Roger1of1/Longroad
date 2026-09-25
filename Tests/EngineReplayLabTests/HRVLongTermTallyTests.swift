import Foundation
import ModelEngine
import Testing
@testable import EngineReplayLab

/// 长期层 ln rMSSD（裁定 R-F2）的实验室计数：S 表的红色后 14 天、T 表的收紧变体、R 表的周报候选口径与反方向。手搭轨迹，不跑引擎。
@Suite("回放实验室：长期层 ln rMSSD 的计数")
struct HRVLongTermTallyTests {

    private typealias F = TraceFixtures

    private static func hrv(improvement: Bool, change: Double, at day: Int) -> LongTermFinding {
        F.longTermFinding(.lnRMSSD, improvement: improvement, at: day, change: change)
    }

    /// 第 10 夜红色；第 20、24、40 夜各一条 ln rMSSD 恶化（Δ = −0.09 / −0.11 / −0.13），第 30 夜一条好转；第 22 夜一条睡眠 RHR 恶化。
    private static let days: [DayTrace] = (0..<50).map { row in
        switch row {
        case 10: F.day(row, isRed: true)
        case 20: F.day(row, longTerm: [hrv(improvement: false, change: -0.09, at: row)])
        case 22: F.day(row, longTerm: [F.longTermFinding(.sleepRHR, improvement: false, at: row)])
        case 24: F.day(row, longTerm: [hrv(improvement: false, change: -0.11, at: row)])
        case 30: F.day(row, longTerm: [hrv(improvement: true, change: 0.10, at: row)])
        case 40: F.day(row, longTerm: [hrv(improvement: false, change: -0.13, at: row)])
        default: F.day(row)
        }
    }

    @Test("红色后 14 天：第 10 夜红色，第 20、24 夜的恶化在窗内（≤ 14），第 30 夜好转与第 40 夜恶化不在；只数 ln rMSSD")
    func countsAfterRed() {
        let counts = HRVLongTermTally.Counts(days: Self.days)
        #expect(counts.longTermDays == 50)
        #expect(counts.worsening == 3 && counts.improving == 1)
        #expect(counts.worseningAfterRed == 2 && counts.improvingAfterRed == 0)
        let sum = HRVLongTermTally(null: counts, acute: counts) + HRVLongTermTally(null: counts)
        #expect(sum.null.worsening == 6 && sum.acute.worsening == 3)
    }

    @Test("收紧变体：现行全留；MCID 0.10 去掉 |Δ| ≤ 0.10 的两条；0.12 只剩 −0.13；红色后屏蔽去掉红色后 14 天内的两条；睡眠 RHR 不算")
    func variants() {
        func changes(_ rule: HRVLongTermVariant.Rule) -> [Int] {
            HRVLongTermVariant(rule: rule).events(in: Self.days).map(\.row)
        }
        #expect(changes(.current) == [20, 24, 30, 40])
        #expect(changes(.minimumChange(0.10)) == [24, 40])
        #expect(changes(.minimumChange(0.12)) == [40])
        #expect(changes(.redShield(days: 14)) == [30, 40])
        #expect(HRVLongTermVariant.catalog.count == 4)
        #expect(Set(HRVLongTermVariant.catalog.map(\.name)).count == 4)
        let events = HRVLongTermVariant(rule: .current).events(in: Self.days)
        #expect(DetectionEvent.nights(for: .hrvDecline, in: events) == [20, 24, 40])
        #expect(DetectionEvent.nights(for: .hrvFastDecline, in: events) == [20, 24, 40])
        #expect(DetectionEvent.nights(for: .hrvRise, in: events) == [30])
    }

    @Test("检出判据：下降看 ln rMSSD 恶化、回升看 ln rMSSD 好转；周报候选口径不分特征（下降：任何长期恶化或行为发现；回升：任何长期好转）")
    func detectionCriteria() {
        #expect(EffectEvaluator.eventNights(for: .hrvDecline, in: Self.days) == [20, 24, 40])
        #expect(EffectEvaluator.eventNights(for: .hrvRise, in: Self.days) == [30])
        #expect(EffectEvaluator.digestCandidateNights(for: .hrvDecline, in: Self.days) == [20, 22, 24, 40])
        #expect(EffectEvaluator.digestCandidateNights(for: .hrvRise, in: Self.days) == [30])
    }

    @Test("注入的附加痕迹：下降注入的窗里有好转发现记为反方向；周报候选口径与成对空跑各记一份")
    func changeOutcome() {
        let change = SlowChange(kind: .hrvDecline, startNight: 5, rampDays: 56, total: -0.12)
        let trace = UserRunTrace(scenario: .hrvDecline, effects: [.slow(change)], rows: [], days: Self.days, finalRelabels: [:])
        let nullTrace = F.trace((0..<50).map { F.day($0) })
        let outcomes = HRVChangeOutcome.outcomes(trace: trace, nullTrace: nullTrace)
        #expect(outcomes.count == 1)
        let outcome = outcomes[0]
        #expect(outcome.kind == .hrvDecline)
        #expect(outcome.oppositeDirectionHit, "第 30 夜的好转在下降注入的窗里")
        #expect(outcome.digestCandidateHit && !outcome.digestCandidateBackground)
        // 别的慢变化（VO2）不产生这份痕迹。
        let vo2 = SlowChange(kind: .vo2MaxDecline, startNight: 5, rampDays: 56, total: -2)
        let other = UserRunTrace(scenario: .slow(.moderate), effects: [.slow(vo2)], rows: [], days: Self.days, finalRelabels: [:])
        #expect(HRVChangeOutcome.outcomes(trace: other, nullTrace: nullTrace).isEmpty)
    }
}
