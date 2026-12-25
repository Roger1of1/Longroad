import AgeEngine
import Foundation
import Testing
@testable import AppPresentation

/// 四道校准门逐条打勾（A10）：每道门只经公开的 `CalibrationGate.isCalibrating` 探出，四道全过 ⇔ 引擎说不再校准。
@Suite("Readouts：校准门 CalibrationChecklist")
struct CalibrationChecklistTests {

    @Test("与引擎的门逐格一致：在一张计数网格上，四道全过（含豁免）⇔ !CalibrationGate.isCalibrating")
    func matchesEngineGate() {
        var checked = 0
        for scored in [0, 20, 21] {
            for sri in [3, 4] {
                for vo2 in [0, 1, 3] {
                    for vo2Total in [vo2, vo2 + 2] {
                        for walking in [0, 3, 4] {
                            for days in [10, 55, 56, 90] {
                                let list = CalibrationChecklist.make(
                                    vo2MaxSamples: vo2, vo2MaxSamplesTotal: vo2Total, scoredNights: scored, sriValidWeeks: sri,
                                    walkingSpeedWeeks: walking, daysSinceFirstScored: days
                                )
                                let engine = CalibrationGate.isCalibrating(
                                    ageYears: 50, vo2MaxSamples: vo2, vo2MaxSamplesTotal: vo2Total, scoredNights: scored, sriValidWeeks: sri,
                                    walkingSpeedWeeks: walking, daysSinceFirstScored: days
                                )
                                #expect((list.passedCount == CalibrationChecklist.gateCount) == !engine,
                                        "scored \(scored) sri \(sri) vo2 \(vo2)/\(vo2Total) walking \(walking) days \(days)")
                                checked += 1
                            }
                        }
                    }
                }
            }
        }
        #expect(checked == 3 * 2 * 3 * 2 * 3 * 4)
    }

    @Test("样稿的那一周：打分夜 21/21、睡眠规律 4/4 已过；心肺 2/3 还差一条；步速 1/4 还差三周——过了两道")
    func mockWeek() {
        let list = CalibrationChecklist.make(
            vo2MaxSamples: 2, vo2MaxSamplesTotal: 2, scoredNights: 21, sriValidWeeks: 4, walkingSpeedWeeks: 1, daysSinceFirstScored: 30
        )
        #expect(list.rows.map(\.gate) == CalibrationChecklist.Gate.allCases)
        #expect(list.rows.map(\.status) == [.done, .done, .waiting, .waiting])
        #expect(list.rows.map(\.count) == [21, 4, 2, 1])
        #expect(list.rows.map(\.required) == [21, 4, 3, 4])
        #expect(list.rows.map(\.remaining) == [nil, nil, 1, 3])
        #expect(list.passedCount == 2)
    }

    @Test("心肺适能：累计够了但近 8 周没有新的 → 等一条新的（needsRecentSample），不说还差几条")
    func vo2NeedsWindowAndTotal() {
        let list = CalibrationChecklist.make(
            vo2MaxSamples: 0, vo2MaxSamplesTotal: 5, scoredNights: 30, sriValidWeeks: 5, walkingSpeedWeeks: 4, daysSinceFirstScored: 40
        )
        let row = list.rows[2]
        #expect(row.status == .waiting && row.count == 5 && row.windowCount == 0)
        #expect(row.needsRecentSample && row.remaining == 0)
        let fresh = CalibrationChecklist.make(
            vo2MaxSamples: 1, vo2MaxSamplesTotal: 3, scoredNights: 30, sriValidWeeks: 5, walkingSpeedWeeks: 4, daysSinceFirstScored: 40
        )
        #expect(fresh.rows[2].status == .done && fresh.passedCount == 4)
    }

    // AgeEngine 3.7.1: without a fitness reading there is no body age, so fitness is no longer waived after 8 weeks; walking speed is.
    @Test("8 周豁免：首个打分日起满 56 天、窗内 0 样本的步速算过（waived），不满 56 天仍等；心肺一直等")
    func waiverAfter56DaysWithZeroSamples() {
        let waived = CalibrationChecklist.make(
            vo2MaxSamples: 0, vo2MaxSamplesTotal: 0, scoredNights: 40, sriValidWeeks: 6, walkingSpeedWeeks: 0, daysSinceFirstScored: 56
        )
        #expect(waived.rows[2].status == .waiting && waived.rows[3].status == .waived)
        #expect(waived.passedCount == 3 && waived.rows[2].remaining == 3 && waived.rows[3].remaining == nil)
        let early = CalibrationChecklist.make(
            vo2MaxSamples: 0, vo2MaxSamplesTotal: 0, scoredNights: 40, sriValidWeeks: 6, walkingSpeedWeeks: 0, daysSinceFirstScored: 55
        )
        #expect(early.rows[2].status == .waiting && early.rows[3].status == .waiting && early.passedCount == 2)
    }
}
