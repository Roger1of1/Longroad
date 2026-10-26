import Foundation
import Testing
@testable import AppPresentation

/// 回填细线（A11）：三步首尾相接、单调不减、钳在 [0, 1]，不出数字。
@Suite("Readouts：回填细线 BackfillFill")
struct BackfillFillTests {

    @Test("夜间历史一步：四类各自覆盖天数 / 90 的平均 × 0.7")
    func nightPhaseAveragesResources() {
        let fill = BackfillFill.fraction(stage: .nightHistory, nightDaysCovered: [90, 45, 0, 45], daytimeDaysProcessed: 0, windowDays: 90)
        #expect(abs(fill - 0.7 * 0.5) < 1e-12)
        #expect(BackfillFill.fraction(stage: .nightHistory, nightDaysCovered: [], daytimeDaysProcessed: 0, windowDays: 90) == 0)
        #expect(BackfillFill.fraction(stage: .nightHistory, nightDaysCovered: [200, 90, 90, 90], daytimeDaysProcessed: 0, windowDays: 90) == 0.7,
                "超出窗长的钳到 1")
    }

    @Test("白天一步从 0.7 起到 0.95；重放 0.95")
    func daytimeAndReplay() {
        #expect(BackfillFill.fraction(stage: .daytimeHistory, nightDaysCovered: [], daytimeDaysProcessed: 0, windowDays: 90) == 0.7)
        let half = BackfillFill.fraction(stage: .daytimeHistory, nightDaysCovered: [], daytimeDaysProcessed: 45, windowDays: 90)
        #expect(abs(half - 0.825) < 1e-12)
        #expect(BackfillFill.fraction(stage: .daytimeHistory, nightDaysCovered: [], daytimeDaysProcessed: 300, windowDays: 90) == 0.95)
        #expect(BackfillFill.fraction(stage: .replay, nightDaysCovered: [], daytimeDaysProcessed: 0, windowDays: 90) == 0.95)
        #expect(BackfillFill.fraction(stage: .daytimeHistory, nightDaysCovered: [], daytimeDaysProcessed: 10, windowDays: 0) == 0.7, "窗长不正按 0")
    }

    @Test("沿回填的进程单调不减：夜间逐类推进 → 白天逐日推进 → 重放")
    func monotoneAcrossPhases() {
        var values: [Double] = []
        for covered in stride(from: 0, through: 90, by: 15) {
            values.append(BackfillFill.fraction(stage: .nightHistory, nightDaysCovered: [covered, covered, covered, covered], daytimeDaysProcessed: 0, windowDays: 90))
        }
        for processed in stride(from: 0, through: 90, by: 10) {
            values.append(BackfillFill.fraction(stage: .daytimeHistory, nightDaysCovered: [90, 90, 90, 90], daytimeDaysProcessed: processed, windowDays: 90))
        }
        values.append(BackfillFill.fraction(stage: .replay, nightDaysCovered: [], daytimeDaysProcessed: 0, windowDays: 90))
        #expect(zip(values, values.dropFirst()).allSatisfy { $0 <= $1 })
        #expect(values.allSatisfy { (0...1).contains($0) })
    }
}
