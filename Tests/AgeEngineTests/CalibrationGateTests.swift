import Foundation
import Testing
@testable import AgeEngine

/// 规格 6.4 / 第 14 节校准中四门、VO2 max「窗内 ≥1 且累计 ≥3」、步速的 8 周无样本豁免（计划附录 B 第 6 条）。
/// AgeEngine 3.7.1 (the plan of 24 December 2026, 4.3): fitness is never waived, and walking speed holds the gate only from age 50.
@Suite("CalibrationGate")
struct CalibrationGateTests {

    typealias GateCase = (vo2: Int, vo2Total: Int, nights: Int, sri: Int, walk: Int, days: Int, expected: Bool, note: String)

    /// (vo2 窗内, vo2 累计, nights, sri, walk, days, 期望 isCalibrating, 说明)；60 岁：四门都算。
    static let gateCases: [GateCase] = [
        (3, 3, 21, 4, 4, 30, false, "四门全过，不满 8 周也解除"),
        (3, 3, 20, 4, 4, 90, true, "打分夜 20 < 21"),
        (3, 3, 21, 3, 4, 90, true, "SRI 3 周 < 4"),
        (2, 2, 21, 4, 4, 90, true, "VO2 max 窗内 2 次、累计也只有 2 次 < 3"),
        // Until 3.7.0 the next one and the last one were open: fitness was waived 8 weeks after the first scored night, and the
        // body age that came out had no fitness in it.
        (0, 0, 21, 4, 4, 56, true, "VO2 max 从没有样本，满 8 周也不豁免（3.7.1）"),
        (0, 0, 21, 4, 4, 55, true, "VO2 max 无样本且不满 8 周"),
        (1, 3, 21, 4, 4, 90, false, "VO2 max 窗内 1 次、累计 3 次 → 放行（每 8 周只有 1–2 条估计的用户）"),
        (2, 7, 21, 4, 4, 30, false, "VO2 max 窗内 2 次、累计 7 次，不满 8 周也放行"),
        (1, 2, 21, 4, 4, 90, true, "VO2 max 窗内 1 次、累计 2 次 < 3"),
        (0, 9, 21, 4, 4, 55, true, "累计再多，窗内 0 次 → 仍校准中（不能断言近况）"),
        (0, 9, 21, 4, 4, 56, true, "累计再多，窗内 0 次，满 8 周也不豁免（3.7.1）"),
    ]

    @Test("60 岁：四门与 VO2 max 的窗内、累计两个计数（十一种组合）", arguments: gateCases)
    func fourGates(_ row: GateCase) {
        let result = CalibrationGate.isCalibrating(
            ageYears: 60, vo2MaxSamples: row.vo2, vo2MaxSamplesTotal: row.vo2Total, scoredNights: row.nights,
            sriValidWeeks: row.sri, walkingSpeedWeeks: row.walk, daysSinceFirstScored: row.days
        )
        #expect(result == row.expected, Comment(rawValue: row.note))
    }

    /// The gate of someone with every other count full.
    private func isCalibrating(ageYears: Double, walkingSpeedWeeks: Int, days: Int) -> Bool {
        CalibrationGate.isCalibrating(
            ageYears: ageYears, vo2MaxSamples: 3, vo2MaxSamplesTotal: 3, scoredNights: 21, sriValidWeeks: 4,
            walkingSpeedWeeks: walkingSpeedWeeks, daysSinceFirstScored: days
        )
    }

    @Test("From age 50 walking speed holds the gate until 4 weeks have it; no sample at all 8 weeks after the first night waives it")
    func walkingSpeedHoldsTheGateFromFifty() {
        for weeks in 0...6 {
            #expect(isCalibrating(ageYears: 50, walkingSpeedWeeks: weeks, days: 40) == (weeks < 4), "\(weeks) weeks, 40 days")
        }
        #expect(isCalibrating(ageYears: 50, walkingSpeedWeeks: 0, days: 55))
        #expect(!isCalibrating(ageYears: 50, walkingSpeedWeeks: 0, days: 56), "no iPhone on the person's walks")
        #expect(isCalibrating(ageYears: 50, walkingSpeedWeeks: 2, days: 200), "some weeks have it: the gate waits for the rest")
        // Waived or not, the other gates still ask.
        #expect(CalibrationGate.isCalibrating(
            ageYears: 60, vo2MaxSamples: 3, vo2MaxSamplesTotal: 3, scoredNights: 21, sriValidWeeks: 3, walkingSpeedWeeks: 0, daysSinceFirstScored: 56
        ))
    }

    @Test("Under 50 walking speed has no weight and does not hold the gate, whatever its count")
    func walkingSpeedDoesNotHoldTheGateUnderFifty() {
        for age in [18.0, 40, 49] {
            for weeks in 0...4 {
                #expect(!isCalibrating(ageYears: age, walkingSpeedWeeks: weeks, days: 21), "age \(age), \(weeks) weeks")
            }
        }
    }

    @Test("打分夜、SRI 与 VO2 max 没有豁免：0 夜 / 0 周 / 0 条不论天数都校准中")
    func nightsSRIAndFitnessHaveNoExemption() {
        for age in [40.0, 60] {
            #expect(CalibrationGate.isCalibrating(ageYears: age, vo2MaxSamples: 3, vo2MaxSamplesTotal: 3, scoredNights: 0, sriValidWeeks: 4, walkingSpeedWeeks: 4, daysSinceFirstScored: 400))
            #expect(CalibrationGate.isCalibrating(ageYears: age, vo2MaxSamples: 3, vo2MaxSamplesTotal: 3, scoredNights: 21, sriValidWeeks: 0, walkingSpeedWeeks: 4, daysSinceFirstScored: 400))
            #expect(CalibrationGate.isCalibrating(ageYears: age, vo2MaxSamples: 0, vo2MaxSamplesTotal: 0, scoredNights: 21, sriValidWeeks: 4, walkingSpeedWeeks: 4, daysSinceFirstScored: 400))
        }
    }

    @Test("解除门常量：VO2 3 次、21 夜、SRI 4 周、步速 4 周、窗 56 天；第一个数要 7 夜")
    func exitConstants() {
        typealias Exit = AgeParameters.Display.CalibrationExit
        #expect(Exit.vo2MaxSamples == 3)
        #expect(Exit.scoredNights == 21)
        #expect(Exit.sriValidWeeks == 4)
        #expect(Exit.walkingSpeedWeeks == 4)
        #expect(Exit.sampleWindowDays == 56)
        #expect(Exit.firstNumberScoredNights == 7)
    }
}
