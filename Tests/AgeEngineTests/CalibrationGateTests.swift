import Foundation
import Testing
@testable import AgeEngine

/// 规格 6.4 / 第 14 节校准中四门与计划附录 B 第 6 条的 8 周无样本豁免。
@Suite("CalibrationGate")
struct CalibrationGateTests {

    typealias GateCase = (vo2: Int, nights: Int, sri: Int, walk: Int, days: Int, expected: Bool, note: String)

    /// (vo2, nights, sri, walk, days, 期望 isCalibrating, 说明)
    static let gateCases: [GateCase] = [
        (3, 21, 4, 4, 30, false, "四门全过，不满 8 周也解除"),
        (3, 20, 4, 4, 90, true, "打分夜 20 < 21"),
        (3, 21, 3, 4, 90, true, "SRI 3 周 < 4"),
        (2, 21, 4, 4, 90, true, "VO2 max 2 次 < 3（窗内有样本，门生效）"),
        (0, 21, 4, 4, 56, false, "VO2 max 8 周内无样本且已满 8 周 → 不可用，豁免"),
        (0, 21, 4, 4, 55, true, "VO2 max 无样本但不满 8 周 → 仍校准中"),
    ]

    @Test("校准中判定四门与 8 周无样本豁免（六种组合）", arguments: gateCases)
    func fourGatesAndExemption(_ row: GateCase) {
        let result = CalibrationGate.isCalibrating(
            vo2MaxSamples: row.vo2, scoredNights: row.nights, sriValidWeeks: row.sri, walkingSpeedWeeks: row.walk, daysSinceFirstScored: row.days
        )
        #expect(result == row.expected, Comment(rawValue: row.note))
    }

    @Test("步速门与 VO2 max 门同一套豁免：0 周且满 8 周豁免；1–3 周拦；0 周不满 8 周拦")
    func walkingSpeedGateMirrorsVO2Max() {
        #expect(!CalibrationGate.isCalibrating(vo2MaxSamples: 3, scoredNights: 21, sriValidWeeks: 4, walkingSpeedWeeks: 0, daysSinceFirstScored: 56))
        #expect(CalibrationGate.isCalibrating(vo2MaxSamples: 3, scoredNights: 21, sriValidWeeks: 4, walkingSpeedWeeks: 2, daysSinceFirstScored: 200))
        #expect(CalibrationGate.isCalibrating(vo2MaxSamples: 3, scoredNights: 21, sriValidWeeks: 4, walkingSpeedWeeks: 0, daysSinceFirstScored: 40))
        // 两个都无样本且满 8 周（无 iPhone、无跑步）：只靠夜数与 SRI 解除
        #expect(!CalibrationGate.isCalibrating(vo2MaxSamples: 0, scoredNights: 21, sriValidWeeks: 4, walkingSpeedWeeks: 0, daysSinceFirstScored: 56))
        #expect(CalibrationGate.isCalibrating(vo2MaxSamples: 0, scoredNights: 21, sriValidWeeks: 3, walkingSpeedWeeks: 0, daysSinceFirstScored: 56))
    }

    @Test("打分夜与 SRI 两门没有豁免：0 夜 / 0 周不论天数都校准中")
    func nightsAndSRIHaveNoExemption() {
        #expect(CalibrationGate.isCalibrating(vo2MaxSamples: 3, scoredNights: 0, sriValidWeeks: 4, walkingSpeedWeeks: 4, daysSinceFirstScored: 400))
        #expect(CalibrationGate.isCalibrating(vo2MaxSamples: 3, scoredNights: 21, sriValidWeeks: 0, walkingSpeedWeeks: 4, daysSinceFirstScored: 400))
    }

    @Test("解除门常量：VO2 3 次、21 夜、SRI 4 周、步速 4 周、窗 56 天")
    func exitConstants() {
        typealias Exit = AgeParameters.Display.CalibrationExit
        #expect(Exit.vo2MaxSamples == 3)
        #expect(Exit.scoredNights == 21)
        #expect(Exit.sriValidWeeks == 4)
        #expect(Exit.walkingSpeedWeeks == 4)
        #expect(Exit.sampleWindowDays == 56)
        #expect(CalibrationGate.gatePasses(count: 0, required: 3, windowElapsed: true))
        #expect(!CalibrationGate.gatePasses(count: 0, required: 3, windowElapsed: false))
        #expect(!CalibrationGate.gatePasses(count: 1, required: 3, windowElapsed: true))
    }
}
