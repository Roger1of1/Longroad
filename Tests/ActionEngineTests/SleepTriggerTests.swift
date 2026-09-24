import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import ActionEngine

private typealias F = ActionDayFixtures

/// 23:00、23:40 等钟点的分钟数。
private func clock(_ hour: Int, _ minute: Int = 0) -> Int {
    hour * 60 + minute
}

@Suite("入睡偏离与睡眠不足（规格 8.2 B、C；R-A8）")
struct SleepTriggerTests {

    @Test("lateOnset：晚 70 分钟成立；早 90 分钟不成立；跨午夜（中位 23:40、昨夜 00:50）按环形差 70 分钟")
    func lateOnset() {
        let t = 100
        func tonight(_ onset: Int, usual: Int = clock(23)) -> [ActionDay] {
            F.series(40...t) { index, draft in draft.onset = index == t ? onset : usual }
        }
        // 中位 23:00：00:10 入睡晚 70 分钟 → 成立，偏离量 70。
        let late = F.evaluate(tonight(clock(0, 10)))
        #expect(late.sources.contains(.lateOnset))
        #expect(isApproximatelyEqual(late.quantities.onsetDeviationMinutes, 70))
        // 早 90 分钟（21:30）：只认晚于（R-A8），可评估但不成立。
        let early = F.evaluate(tonight(clock(21, 30)))
        #expect(!early.sources.contains(.lateOnset) && !early.notEvaluable.contains(.lateOnset))
        #expect(isApproximatelyEqual(early.quantities.onsetDeviationMinutes, -90))
        // 恰晚 60 分钟不成立（> 60）；61 成立。
        #expect(!F.evaluate(tonight(clock(0))).sources.contains(.lateOnset))
        #expect(F.evaluate(tonight(clock(0, 1))).sources.contains(.lateOnset))
        // 跨午夜：中位 23:40、昨夜 00:50 → 环形差 +70。
        let crossing = F.evaluate(tonight(clock(0, 50), usual: clock(23, 40)))
        #expect(crossing.sources.contains(.lateOnset))
        #expect(isApproximatelyEqual(crossing.quantities.onsetDeviationMinutes, 70))

        // 窗 [t − 60, t − 1]：只有 13 夜落在窗内（更早的 20 夜不算）→ 不可评估。
        let sparse = F.series(20...t) { index, draft in
            let inWindow = (t - 60)...(t - 1) ~= index
            if inWindow && index < t - 13 { draft.onset = nil }
            if index == t { draft.onset = clock(1) }
        }
        let sparseEvaluation = F.evaluate(sparse)
        #expect(sparseEvaluation.notEvaluable.contains(.lateOnset) && !sparseEvaluation.sources.contains(.lateOnset))
        #expect(sparseEvaluation.quantities.onsetDeviationMinutes == nil)
        // 窗内恰 14 夜：可评估。
        let enough = F.replacing(sparse, at: t - 14) { $0.onset = clock(23) }
        #expect(F.evaluate(enough).sources.contains(.lateOnset))
        // 昨夜没有主睡眠：不可评估。
        let noNight = F.replacing(tonight(clock(1)), at: t) { $0.onset = nil }
        #expect(F.evaluate(noNight).notEvaluable.contains(.lateOnset))
    }

    @Test("环形中位与 CovariateBuilder.medianSleepOnsetSecondsOfDay 在同一组夜上同一数")
    func circularMedianMatchesCovariateBuilder() {
        let tokyo: TimeInterval = 9 * 3_600
        let losAngeles: TimeInterval = -7 * 3_600
        // (入睡当地钟点, 偏移)
        let sets: [[(Int, TimeInterval)]] = [
            // 跨午夜，奇数个。
            [(clock(23), F.offset), (clock(23, 30), F.offset), (clock(0, 15), F.offset), (clock(22, 45), F.offset), (clock(1), F.offset)],
            // 偶数个，中间两数同奇偶。
            [(clock(23), F.offset), (clock(23, 40), F.offset), (clock(0, 20), F.offset), (clock(22, 40), F.offset)],
            // 旅行：各夜按自己的偏移（当地钟点相同的夜在 UTC 上相差几个小时）。
            [(clock(23), F.offset), (clock(23, 10), tokyo), (clock(0, 30), losAngeles), (clock(22, 50), tokyo), (clock(23, 20), F.offset)],
            // 并列的最大空档（06:00 与 18:00）：取排序后最靠前的那个。
            [(clock(6), F.offset), (clock(18), F.offset)],
            // 午后小睡式的离群点。
            [(clock(13), F.offset), (clock(23), F.offset), (clock(2), F.offset), (clock(23, 50), F.offset)],
            // 偶数个、中间两数差一分钟：半分钟向下取整。
            [(clock(23), F.offset), (clock(23, 1), F.offset)],
        ]
        for (setIndex, set) in sets.enumerated() {
            let nights = set.enumerated().map { index, entry in F.night(day: index, onset: entry.0, offset: entry.1) }
            let rows = nights.enumerated().map { index, night in
                FeatureRow(
                    cycleID: CycleID("cycle-\(index)"), cycleStart: night.onset, timezoneOffset: night.timezoneOffset, labels: [],
                    lnRMSSD: nil, sleepRHR: nil, spo2: nil, skinTemp: nil, isCalibrating: false, isScored: true,
                    totalSleepTime: night.totalSleepTime, remTime: nil, slowWaveTime: nil, respiratoryRate: nil,
                    sleepOnset: night.onset, sleepEnd: night.end, strain: nil,
                    steps: nil, walkingSpeed: nil, vo2Max: nil, standHours: nil
                )
            }
            #expect(nights.map(\.localOnsetMinute) == set.map(\.0), "第 \(setIndex) 组的当地钟点")
            let reference = CovariateBuilder.medianSleepOnsetSecondsOfDay(rows: rows[...])
            let median = CircularMinutes.median(nights.map(\.localOnsetMinute))
            #expect(median != nil && reference != nil)
            if let median, let reference {
                #expect(Double(median) == (reference / 60).rounded(.down), "第 \(setIndex) 组：\(median) vs \(reference / 60)")
            }
            // 输入顺序无关。
            #expect(CircularMinutes.median(nights.map(\.localOnsetMinute).reversed()) == median)
        }
        #expect(CircularMinutes.median([]) == nil)
        #expect(CircularMinutes.median([clock(23, 1), clock(23)]) == clock(23))

        // 带符号环形差落在 (−720, 720]。
        #expect(CircularMinutes.signedDifference(clock(0, 50), from: clock(23, 40)) == 70)
        #expect(CircularMinutes.signedDifference(clock(23, 40), from: clock(0, 50)) == -70)
        #expect(CircularMinutes.signedDifference(0, from: 720) == 720)
        #expect(CircularMinutes.signedDifference(720, from: 0) == 720)
        #expect(CircularMinutes.signedDifference(721, from: 0) == -719)
        #expect(CircularMinutes.signedDifference(1_439, from: 0) == -1)
        #expect(CircularMinutes.signedDifference(clock(23), from: clock(23)) == 0)
    }

    @Test("sleepDebt：差 30 分钟成立、29 不成立；TRAVEL 夜不成立；sleepNeeded 缺不可评估")
    func sleepDebt() {
        let t = 100
        let tst = F.duration(hours: 7)
        func debt(_ minutes: Double, labels: Set<ContextLabel> = []) -> TriggerEvaluation {
            F.evaluate(F.series(90...t) { index, draft in
                guard index == t else { return }
                draft.tst = tst
                draft.need = tst + minutes * 60
                draft.labels = labels
            })
        }
        let thirty = debt(30)
        #expect(thirty.sources.contains(.sleepDebt))
        #expect(isApproximatelyEqual(thirty.quantities.sleepDebtMinutes, 30))
        let twentyNine = debt(29)
        #expect(!twentyNine.sources.contains(.sleepDebt) && !twentyNine.notEvaluable.contains(.sleepDebt))
        #expect(isApproximatelyEqual(twentyNine.quantities.sleepDebtMinutes, 29))
        // TRAVEL：不给 C（规格 8.1 禁忌）；偏离量照给。
        let travel = debt(45, labels: [.travel])
        #expect(!travel.sources.contains(.sleepDebt) && !travel.notEvaluable.contains(.sleepDebt))
        #expect(isApproximatelyEqual(travel.quantities.sleepDebtMinutes, 45))
        // 其他标签不挡。
        #expect(debt(45, labels: [.training, .late]).sources.contains(.sleepDebt))

        // 缺 sleepNeeded / TST / 主睡眠：不可评估。
        let base = F.series(90...t)
        for configure in [
            { (draft: inout F.DayDraft) in draft.need = nil },
            { (draft: inout F.DayDraft) in draft.tst = nil },
            { (draft: inout F.DayDraft) in draft.onset = nil },
        ] {
            let evaluation = F.evaluate(F.replacing(base, at: t, configure))
            #expect(evaluation.notEvaluable.contains(.sleepDebt) && !evaluation.sources.contains(.sleepDebt))
            #expect(evaluation.quantities.sleepDebtMinutes == nil)
        }
    }
}
