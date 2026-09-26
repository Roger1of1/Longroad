import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 阶段 7 Task 12 的相位偏移（裁定 R-P7-19、R-P7-M5）。
@Suite("月经相位偏移：估计、收缩与扣除（阶段 7 Task 12）")
struct PhaseOffsetsTests {

    /// 睡眠 RHR 换成确定的两档：真黄体夜 50 + lift、其余 50（其余通道照夹具）。
    private func stepRows(days: Int, lift: Double) -> MenstrualFixtures.Fixture {
        let base = MenstrualFixtures.cycles(days: days, rhrLift: 0, skinLift: 0)
        var rows = base.rows
        for index in rows.indices {
            rows = rows.editing(index) { $0.sleepRHR = 50 + (base.trueLuteal.contains(index) ? lift : 0) }
        }
        return MenstrualFixtures.Fixture(rows: rows, model: base.model, trueLuteal: base.trueLuteal)
    }

    @Test("三个周期的稳健差：每个已完成周期的「黄体中位 − 卵泡中位」取中位，再向先验收缩（n = 3，n₀ = 2）")
    func threeCycleRobustDifference() {
        // 起点第 3、31、59、87 夜：到第 94 夜（t − 7 = 87）有 3 个已完成周期。
        let fixture = stepRows(days: 100, lift: 3)
        let offsets = PhaseOffsets.estimate(rows: fixture.rows, cycle: fixture.model, through: 94)
        #expect(offsets.cyclesUsed == 3)
        #expect(abs(offsets.sleepRHR - (3 * 3 + 2 * 2.5) / 5) < 1e-12)
        // 第 93 夜（t − 7 = 86 < 87）：只有 2 个已完成周期。
        #expect(PhaseOffsets.estimate(rows: fixture.rows, cycle: fixture.model, through: 93).cyclesUsed == 2)
    }

    @Test("向先验收缩（n₀ = 2）：1 个周期差 5 → (5 + 2·2.5)/3；还没有已完成周期 → 先验")
    func shrinksTowardPrior() {
        let fixture = stepRows(days: 60, lift: 5)
        let one = PhaseOffsets.estimate(rows: fixture.rows, cycle: fixture.model, through: 38)   // t − 7 = 31：第 3–30 夜这一个周期
        #expect(one.cyclesUsed == 1)
        #expect(abs(one.sleepRHR - (5 + 2 * 2.5) / 3) < 1e-12)
        #expect(PhaseOffsets.estimate(rows: fixture.rows, cycle: fixture.model, through: 37) == .prior)
        #expect(PhaseOffsets.estimate(rows: fixture.rows, cycle: fixture.model, through: 3) == .prior)
    }

    @Test("估计只读 rows[0...t − 7]：第 t − 6 夜起的值怎么改都不影响第 t 夜的偏移（增量 = 全量）")
    func onlyReadsLaggedRows() {
        let fixture = stepRows(days: 120, lift: 3)
        var edited = fixture.rows
        for index in 108..<120 {
            edited = edited.editing(index) { $0.sleepRHR = 80 }
        }
        #expect(PhaseOffsets.estimate(rows: fixture.rows, cycle: fixture.model, through: 114)
            == PhaseOffsets.estimate(rows: edited, cycle: fixture.model, through: 114))
    }

    @Test("扣偏移后黄体夜的 z 不再系统性偏高（合成序列：黄体 RHR +3 bpm）：不扣时黄体夜 RHR z 的均值 > 1，扣了之后 |均值| < 0.5")
    func offsetsRemoveLutealZBias() {
        let fixture = MenstrualFixtures.cycles(days: 240, rhrLift: 3, skinLift: 0.3)
        var plain: [Double] = []
        var adjusted: [Double] = []
        for t in 120..<240 where fixture.rows[t].labels.contains(.luteal) {
            let offsets = PhaseOffsets.estimate(rows: fixture.rows, cycle: fixture.model, through: t)
            let standard = BaselineOptions.forProfile(MenstrualFixtures.female, handling: .offsetNoR0, offsets: nil)
            let withOffsets = BaselineOptions.forProfile(MenstrualFixtures.female, handling: .offsetNoR0, offsets: offsets)
            if let z = RobustBaseline.assess(rows: fixture.rows, at: t, options: standard)?.z[.sleepRHR] { plain.append(z) }
            if let z = RobustBaseline.assess(rows: fixture.rows, at: t, options: withOffsets)?.z[.sleepRHR] { adjusted.append(z) }
        }
        let plainMean = plain.reduce(0, +) / Double(plain.count)
        let adjustedMean = adjusted.reduce(0, +) / Double(adjusted.count)
        #expect(plain.count > 30)
        #expect(plainMean > 1)
        #expect(abs(adjustedMean) < 0.5)
    }

    @Test("扣偏移时当夜是黄体夜：报告的中位 = 扣后的中位 + 偏移，z 等于扣后的 z；卵泡夜报告扣后的中位")
    func reportedMedianIsTonightsPhase() throws {
        let fixture = MenstrualFixtures.cycles(days: 160, rhrLift: 3)
        let luteal = try #require((120..<160).first { fixture.rows[$0].labels.contains(.luteal) })
        let offsets = PhaseOffsets(sleepRHR: 2, skinTemp: 0.2, respiratoryRate: 0.1, lnRMSSD: -0.05, cyclesUsed: 3)
        let options = BaselineOptions(skinTempScaleFloor: 0.3, lutealOffsets: offsets)
        let assessment = try #require(RobustBaseline.assess(rows: fixture.rows, at: luteal, options: options))
        let rhr = try #require(fixture.rows[luteal].sleepRHR)
        let median = try #require(assessment.median[.sleepRHR])
        let mad = try #require(assessment.mad[.sleepRHR])
        let z = try #require(assessment.z[.sleepRHR])
        #expect(abs(z - (rhr - median) / (1.4826 * mad)) < 1e-12)
        // 把窗里与当夜的黄体值手工扣掉、不带偏移地评估：中位差恰为偏移，z 相同。
        var manual = fixture.rows
        for index in 0...luteal where fixture.rows[index].labels.contains(.luteal) {
            manual = manual.editing(index) { row in
                row.sleepRHR = row.sleepRHR.map { $0 - 2 }
                row.lnRMSSD = row.lnRMSSD.map { $0 + 0.05 }
                row.respiratoryRate = row.respiratoryRate.map { $0 - 0.1 }
            }
        }
        let reference = try #require(RobustBaseline.assess(rows: manual, at: luteal, options: BaselineOptions(skinTempScaleFloor: 0.3)))
        #expect(abs((try #require(reference.median[.sleepRHR])) + 2 - median) < 1e-9)
        #expect(abs((try #require(reference.z[.sleepRHR])) - z) < 1e-9)
    }
}
