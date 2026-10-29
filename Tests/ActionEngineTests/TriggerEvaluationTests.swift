import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import ActionEngine

private typealias F = ActionDayFixtures

@Suite("判定结果：偏离量、不可评估与编码（阶段 4b 计划「偏离量的来源」）")
struct TriggerEvaluationTests {

    /// 所有日源同时成立的一天（t = 100）：急性黄、步数漂移、昨天与今天都 3,000 步、最近 7 天微生命 −1.5、
    /// 昨夜 00:30 入睡（中位 23:00）、欠觉 50 分钟、带下、Kiviniemi 且 d = −0.3、前两个白天 strain 20。
    static func everythingFires() -> [ActionDay] {
        let t = 100
        return F.series(40...t) { index, draft in
            draft.steps = index >= t - 1 ? 3_000 : 9_000
            draft.microlives = index > t - 7 ? -1.5 : 0.5
            draft.strain = index >= t - 1 ? 20 : 5 + Double(index % 10)
            guard index == t else { return }
            draft.engine = F.engine(yellow: true, band: .below, kiviniemi: true, deviation: -0.3, stepsDecline: true)
            draft.onset = 30
            draft.tst = F.duration(hours: 6, minutes: 40)
            draft.need = F.duration(hours: 7, minutes: 30)
        }
    }

    @Test("偏离量随判定一并给出；不可评估的源进 notEvaluable、不进 sources")
    func quantitiesAndUnevaluable() {
        let evaluation = F.evaluate(Self.everythingFires())
        #expect(evaluation.sources == [
            .acute, .stepsDrift, .behaviorAge, .microlifeDip, .lateOnset, .sleepDebt,
            .hrvBelowBand, .hrvDailyDrop, .consecutiveHardDays,
        ])
        #expect(evaluation.notEvaluable.isEmpty)
        #expect(evaluation.acuteActive && evaluation.countedDay)
        let q = evaluation.quantities
        #expect(isApproximatelyEqual(q.behaviorTableYears, 2.2))
        #expect(isApproximatelyEqual(q.microlifeMean7, -1.5))
        #expect(isApproximatelyEqual(q.microlifeMedian60, 0.5))
        #expect(isApproximatelyEqual(q.onsetDeviationMinutes, 90))
        #expect(isApproximatelyEqual(q.sleepDebtMinutes, 50))
        #expect(isApproximatelyEqual(q.lnRMSSDDeviation, -0.3))
        #expect(q.strainP90 != nil && (q.strainP90 ?? 99) < 20)
        #expect(isApproximatelyEqual(q.typicalSteps, 9_000))

        // 什么都没有的一天：能判的只有「不成立」，不能判的全进 notEvaluable，两者不相交；偏离量全空。
        let bare = F.day(100) { draft in
            draft.engine = nil
            draft.steps = nil
            draft.onset = nil
            draft.strain = nil
            draft.microlives = nil
            draft.microlivesEvaluable = false
        }
        let empty = TriggerEvaluator.evaluate(today: bare, history: [], context: F.context())
        #expect(empty.sources.isEmpty)
        #expect(empty.notEvaluable == [
            .acute, .behaviorAge, .microlifeDip, .lateOnset, .sleepDebt, .hrvBelowBand, .hrvDailyDrop, .consecutiveHardDays,
        ])
        #expect(!empty.acuteActive && empty.countedDay)
        #expect(empty.quantities == TriggerQuantities())

        // 任何一天：sources 与 notEvaluable 不相交、各自按 allCases 序、都不含周源。
        for evaluation in [evaluation, empty] {
            #expect(Set(evaluation.sources).isDisjoint(with: evaluation.notEvaluable))
            for list in [evaluation.sources, evaluation.notEvaluable] {
                #expect(list == TriggerSource.allCases.filter(list.contains))
                #expect(!list.contains(.aerobicDecline) && !list.contains(.vo2Stale))
            }
        }
    }

    @Test("ActionDay / TriggerEvaluation Codable 往返 ==")
    func codableRoundTrip() throws {
        let finding = LongTermFinding(
            key: .vo2Max, cumulativeChange: -3.5, credibleInterval: -5.0 ... -2.0, isImprovement: false,
            exceedsMDC: true, exceedsMCID: true, evaluatedAtDay: 100
        )
        let improving = LongTermFinding(
            key: .walkingSpeed, cumulativeChange: 0.3, credibleInterval: 0.1...0.5, isImprovement: true,
            exceedsMDC: true, exceedsMCID: true, evaluatedAtDay: 100
        )
        let rhr = LongTermFinding(
            key: .sleepRHR, cumulativeChange: 5, credibleInterval: 3...7, isImprovement: false,
            exceedsMDC: true, exceedsMCID: true, evaluatedAtDay: 100
        )
        // 有氧恶化只收 VO2 max / 步速里未好转的，按 allCases 序（步速好转不收、RHR 不是有氧指标）。
        let slice = F.engine(yellow: true, red: true, band: .below, stepsDecline: true, longTermFindings: [rhr, improving, finding])
        #expect(slice.aerobicDeclines == [.vo2Max])
        #expect(slice.stepsDecline && slice.cusumIsRed && slice.acuteIsYellow)

        var days = Self.everythingFires()
        days = F.replacing(days, at: 99) { draft in
            draft.engine = slice
            draft.labels = [.travel, .late]
            draft.isProvisional = true
            draft.offset = -7 * 3_600
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        encoder.dateEncodingStrategy = .secondsSince1970
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        for day in days {
            #expect(try decoder.decode(ActionDay.self, from: encoder.encode(day)) == day)
        }
        let evaluation = F.evaluate(days)
        #expect(try decoder.decode(TriggerEvaluation.self, from: encoder.encode(evaluation)) == evaluation)
        let parameters = ActionParameters(walkMinutes: 30, bedtimeMinuteOfDay: 1_410, extraSleepMinutes: 40)
        #expect(try decoder.decode(ActionParameters.self, from: encoder.encode(parameters)) == parameters)
        #expect(try decoder.decode(ActionParameters.self, from: encoder.encode(ActionParameters.none)) == .none)
        // 未知的源码解码失败（事件里的稳定键不容许悄悄变成别的源）。
        #expect(throws: DecodingError.self) {
            try decoder.decode([TriggerSource].self, from: Data(#"["acute","unknown"]"#.utf8))
        }
    }

    @Test("ActionDay writes its labels sorted by raw value: equal days give equal bytes whatever order their set iterates in (29 October 2026)")
    func encodesLabelsSorted() throws {
        // The same labels, inserted in reverse into a set with spare capacity: equal sets that iterate in different orders.
        var wide = Set<ContextLabel>(minimumCapacity: 64)
        for label in ContextLabel.allCases.reversed() { wide.insert(label) }
        let day = F.day(7) { $0.labels = Set(ContextLabel.allCases) }
        let same = F.day(7) { $0.labels = wide }
        #expect(day == same)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let data = try encoder.encode(day)
        #expect(try encoder.encode(same) == data)
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(object["labels"] as? [String] == ContextLabel.allCases.map(\.rawValue).sorted())
        #expect(try JSONDecoder().decode(ActionDay.self, from: data) == day)
    }
}
