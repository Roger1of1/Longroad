import Foundation
import Testing
@testable import AgeEngine

/// 规格 6.4 / 第 14 节校准中四门、计划附录 B 第 6 条的 8 周无样本豁免、VO2 max「窗内 ≥1 且累计 ≥3」。
@Suite("CalibrationGate")
struct CalibrationGateTests {

    typealias GateCase = (vo2: Int, vo2Total: Int, nights: Int, sri: Int, walk: Int, days: Int, expected: Bool, note: String)

    /// (vo2 窗内, vo2 累计, nights, sri, walk, days, 期望 isCalibrating, 说明)
    static let gateCases: [GateCase] = [
        (3, 3, 21, 4, 4, 30, false, "四门全过，不满 8 周也解除"),
        (3, 3, 20, 4, 4, 90, true, "打分夜 20 < 21"),
        (3, 3, 21, 3, 4, 90, true, "SRI 3 周 < 4"),
        (2, 2, 21, 4, 4, 90, true, "VO2 max 窗内 2 次、累计也只有 2 次 < 3（窗内有样本，门生效）"),
        (0, 0, 21, 4, 4, 56, false, "VO2 max 8 周内无样本且已满 8 周 → 不可用，豁免"),
        (0, 0, 21, 4, 4, 55, true, "VO2 max 无样本但不满 8 周 → 仍校准中"),
        (1, 3, 21, 4, 4, 90, false, "VO2 max 窗内 1 次、累计 3 次 → 放行（每 8 周只有 1–2 条估计的用户）"),
        (2, 7, 21, 4, 4, 30, false, "VO2 max 窗内 2 次、累计 7 次，不满 8 周也放行"),
        (1, 2, 21, 4, 4, 90, true, "VO2 max 窗内 1 次、累计 2 次 < 3"),
        (0, 9, 21, 4, 4, 55, true, "累计再多，窗内 0 次且不满 8 周 → 仍校准中（不能断言近况）"),
        (0, 9, 21, 4, 4, 56, false, "累计再多，窗内 0 次满 8 周 → 按不可用豁免"),
    ]

    @Test("校准中判定四门、8 周无样本豁免与 VO2 max 累计门（十一种组合）", arguments: gateCases)
    func fourGatesAndExemption(_ row: GateCase) {
        let result = CalibrationGate.isCalibrating(
            vo2MaxSamples: row.vo2, vo2MaxSamplesTotal: row.vo2Total, scoredNights: row.nights,
            sriValidWeeks: row.sri, walkingSpeedWeeks: row.walk, daysSinceFirstScored: row.days
        )
        #expect(result == row.expected, Comment(rawValue: row.note))
    }

    @Test("步速门与 VO2 max 门同一套豁免：0 周且满 8 周豁免；1–3 周拦；0 周不满 8 周拦")
    func walkingSpeedGateMirrorsVO2Max() {
        #expect(!CalibrationGate.isCalibrating(vo2MaxSamples: 3, vo2MaxSamplesTotal: 3, scoredNights: 21, sriValidWeeks: 4, walkingSpeedWeeks: 0, daysSinceFirstScored: 56))
        #expect(CalibrationGate.isCalibrating(vo2MaxSamples: 3, vo2MaxSamplesTotal: 3, scoredNights: 21, sriValidWeeks: 4, walkingSpeedWeeks: 2, daysSinceFirstScored: 200))
        #expect(CalibrationGate.isCalibrating(vo2MaxSamples: 3, vo2MaxSamplesTotal: 3, scoredNights: 21, sriValidWeeks: 4, walkingSpeedWeeks: 0, daysSinceFirstScored: 40))
        // 两个都无样本且满 8 周（无 iPhone、无跑步）：只靠夜数与 SRI 解除
        #expect(!CalibrationGate.isCalibrating(vo2MaxSamples: 0, vo2MaxSamplesTotal: 0, scoredNights: 21, sriValidWeeks: 4, walkingSpeedWeeks: 0, daysSinceFirstScored: 56))
        #expect(CalibrationGate.isCalibrating(vo2MaxSamples: 0, vo2MaxSamplesTotal: 0, scoredNights: 21, sriValidWeeks: 3, walkingSpeedWeeks: 0, daysSinceFirstScored: 56))
    }

    @Test("打分夜与 SRI 两门没有豁免：0 夜 / 0 周不论天数都校准中")
    func nightsAndSRIHaveNoExemption() {
        #expect(CalibrationGate.isCalibrating(vo2MaxSamples: 3, vo2MaxSamplesTotal: 3, scoredNights: 0, sriValidWeeks: 4, walkingSpeedWeeks: 4, daysSinceFirstScored: 400))
        #expect(CalibrationGate.isCalibrating(vo2MaxSamples: 3, vo2MaxSamplesTotal: 3, scoredNights: 21, sriValidWeeks: 0, walkingSpeedWeeks: 4, daysSinceFirstScored: 400))
    }

    @Test("解除门常量：VO2 3 次、21 夜、SRI 4 周、步速 4 周、窗 56 天；可豁免门 = 窗内有样本且累计达标，或窗内 0 且窗已过")
    func exitConstants() {
        typealias Exit = AgeParameters.Display.CalibrationExit
        #expect(Exit.vo2MaxSamples == 3)
        #expect(Exit.scoredNights == 21)
        #expect(Exit.sriValidWeeks == 4)
        #expect(Exit.walkingSpeedWeeks == 4)
        #expect(Exit.sampleWindowDays == 56)
        #expect(CalibrationGate.gatePasses(windowCount: 0, totalCount: 0, required: 3, windowElapsed: true))
        #expect(!CalibrationGate.gatePasses(windowCount: 0, totalCount: 0, required: 3, windowElapsed: false))
        #expect(!CalibrationGate.gatePasses(windowCount: 1, totalCount: 1, required: 3, windowElapsed: true))
        #expect(CalibrationGate.gatePasses(windowCount: 1, totalCount: 3, required: 3, windowElapsed: false))
        // 累计 = 窗内（步速）时退化为「窗内达标」
        for count in 0...6 {
            #expect(
                CalibrationGate.gatePasses(windowCount: count, totalCount: count, required: 4, windowElapsed: false) == (count >= 4)
            )
        }
    }
}
