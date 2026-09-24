import Foundation
import Testing
import VitalsCore
@testable import ActionEngine

private typealias F = ActionDayFixtures

@Suite("触发 3：微生命 7 日均值相对 60 日中位（规格 8.1）与按 dayIndex 取窗")
struct MicrolifeDipTests {

    static func dip(_ days: [ActionDay], margin: Double = 1.0) -> Bool? {
        guard let today = days.last else { return nil }
        return TriggerEvaluator.microlifeDipActive(today: today, history: Array(days.dropLast()), margin: margin)
    }

    @Test("microlifeDip：7 个计数可评估日均值 < 60 日中位 − 1.0 成立；TRAVEL 日不入窗；样本不足不可评估")
    func microlifeDip() {
        let t = 100
        func recent(_ value: Double) -> [ActionDay] {
            F.series(41...t) { index, draft in draft.microlives = index > t - 7 ? value : 0.5 }
        }
        // 60 日中位 0.5：最近 7 天 −0.6 < −0.5 成立；−0.4 不成立；恰 −0.5 不成立（严格小于）。
        #expect(Self.dip(recent(-0.6)) == true)
        #expect(Self.dip(recent(-0.4)) == false)
        #expect(Self.dip(recent(-0.5)) == false)
        let evaluation = F.evaluate(recent(-0.6))
        #expect(evaluation.sources.contains(.microlifeDip))
        #expect(isApproximatelyEqual(evaluation.quantities.microlifeMean7, -0.6))
        #expect(isApproximatelyEqual(evaluation.quantities.microlifeMedian60, 0.5))
        // m₃ 来自上下文（校准值）。
        #expect(Self.dip(recent(-0.6), margin: 1.2) == false)

        // TRAVEL 日不入窗：3 个 TRAVEL 日即使带着很低的值（且标可评估）也被跳过，7 日均值往前补到 t − 9。
        var travel = F.series(41...t) { index, draft in draft.microlives = index >= t - 9 ? -0.4 : 0.5 }
        for index in (t - 3)...(t - 1) {
            travel = F.replacing(travel, at: index) { draft in
                draft.labels = [.travel]
                draft.microlives = -5
            }
        }
        #expect(Self.dip(travel) == false)
        let travelEvaluation = F.evaluate(travel)
        #expect(isApproximatelyEqual(travelEvaluation.quantities.microlifeMean7, -0.4))
        #expect(isApproximatelyEqual(travelEvaluation.quantities.microlifeMedian60, 0.5))
        // 不可评估的微生命（非 TRAVEL 也一样）同样不入窗。
        var unevaluable = travel
        for index in (t - 3)...(t - 1) {
            unevaluable = F.replacing(unevaluable, at: index) { draft in
                draft.microlives = -5
                draft.microlivesEvaluable = false
            }
        }
        #expect(Self.dip(unevaluable) == false)

        // 样本不足：[t − 13, t] 里只有 4 个计数日 → 不可评估。
        let sparseRecent = F.series(41...t) { index, draft in
            if (t - 13)...(t - 4) ~= index { draft.labels = [.training] }
        }
        #expect(Self.dip(sparseRecent) == nil)
        #expect(F.evaluate(sparseRecent).notEvaluable.contains(.microlifeDip))
        #expect(F.evaluate(sparseRecent).quantities.microlifeMean7 == nil)
        // 恰 5 个可评估。
        let fiveRecent = F.series(41...t) { index, draft in
            if (t - 13)...(t - 5) ~= index { draft.labels = [.training] }
        }
        #expect(Self.dip(fiveRecent) != nil)
        // 60 日窗里只有 27 个计数日 → 不可评估；28 个可评估。
        let short27 = F.series((t - 26)...t)
        let short28 = F.series((t - 27)...t)
        #expect(Self.dip(short27) == nil)
        #expect(Self.dip(short28) != nil)
        #expect(F.evaluate(short27).quantities.microlifeMedian60 == nil)
    }

    @Test("窗口按 dayIndex 取：缺结算的日子不让 60 日窗跨出 60 天")
    func windowsByDayIndex() {
        let t = 100
        // 下标 41…70 缺结算；更早的 1…40 是另一种生活（微生命 3.0、strain 30）。
        let old = F.series(1...40) { _, draft in
            draft.microlives = 3.0
            draft.strain = 30
        }
        let recent = F.series(71...t) { index, draft in draft.microlives = index > t - 7 ? -0.8 : 0 }
        let days = old + recent

        // 按下标：60 日窗 [41, 100] 只有 30 个样本，中位 0 → −0.8 不 < −1.0。
        // 若按「最近 60 条」取，会把 1…40 里的 30 条 3.0 拉进来，中位 1.5 → 误判成立。
        #expect(Self.dip(days) == false)
        let evaluation = F.evaluate(days)
        #expect(isApproximatelyEqual(evaluation.quantities.microlifeMedian60, 0))
        #expect(!evaluation.sources.contains(.microlifeDip))
        // P90 同理：窗 [41, 100] 里只有 strain 10 的 30 个样本。
        #expect(isApproximatelyEqual(evaluation.quantities.strainP90, 10))

        // 历史给入的顺序不影响结果；同一 dayIndex 取最后一个；不早于今天的历史被丢掉。
        let history = Array(days.dropLast())
        let today = days[days.count - 1]
        let context = F.context()
        let forward = TriggerEvaluator.evaluate(today: today, history: history, context: context)
        #expect(TriggerEvaluator.evaluate(today: today, history: history.reversed(), context: context) == forward)
        let stale = F.day(t - 1) { $0.microlives = 3.0 }
        let corrected = F.day(t - 1) { $0.microlives = -0.8 }
        #expect(TriggerEvaluator.evaluate(today: today, history: [stale] + history, context: context) == forward)
        #expect(TriggerEvaluator.evaluate(today: today, history: history + [stale, corrected], context: context) == forward)
        let future = F.day(t + 1) { $0.microlives = -5 }
        #expect(TriggerEvaluator.evaluate(today: today, history: history + [future, today], context: context) == forward)
    }
}
