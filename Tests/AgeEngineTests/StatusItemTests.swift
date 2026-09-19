import Foundation
import Testing
import ModelEngine
import VitalsCore
@testable import AgeEngine

/// 规格 6.5 状态项：HRV 裁剪与上限、RHR 正交化、合并截断与增益、标签、四档全表、个体内相关。
@Suite("StatusItem")
struct StatusItemTests {

    private let rho = AgeParameters.Status.defaultIntraCorrelation
    /// 半宽 10 ln 的水平区间：SD 6.08、P 36.96 → g = 0.99939，四舍五入到 1 用于「上限」类断言。
    private let wideInterval: ClosedRange<Double> = -10...10

    // MARK: - 分项

    @Test("HRV 状态项裁剪 ±0.5 ln 且上限 1.25 岁")
    func hrvTermClipsAndCaps() {
        #expect(isApproximatelyEqual(StatusItem.hrvTermYears(deviation: 0.2), -0.5, tolerance: 1e-12))
        #expect(isApproximatelyEqual(StatusItem.hrvTermYears(deviation: -0.2), 0.5, tolerance: 1e-12))
        #expect(isApproximatelyEqual(StatusItem.hrvTermYears(deviation: 0.5), -1.25, tolerance: 1e-12))
        #expect(isApproximatelyEqual(StatusItem.hrvTermYears(deviation: 0.8), -1.25, tolerance: 1e-12), "0.8 裁到 0.5")
        #expect(isApproximatelyEqual(StatusItem.hrvTermYears(deviation: -3.0), 1.25, tolerance: 1e-12))
        #expect(StatusItem.hrvTermYears(deviation: 0) == 0)
        // 端到端：d = +0.8、RHR 0、宽区间 → years = 0.25 × 0.99939 × (−1.25) = −0.31231
        let output = makeOutput(hrvDeviation: 0.8, hrvLevelInterval: wideInterval, rhrDeviation: 0)
        let years = StatusItem.adjustmentYears(output: output, row: makeRow(), intraCorrelation: rho)
        #expect(isApproximatelyEqual(years, -0.25 * 1.25 * StatusItem.gain(levelInterval: wideInterval), tolerance: 1e-12))
        #expect(isApproximatelyEqual(years, -0.31231, tolerance: 1e-4))
    }

    @Test("RHR 项乘 √(1−ρ²)：ρ 0.5 → 0.866")
    func rhrTermOrthogonalised() {
        // 0.11 × 5 × √0.75 = 0.55 × 0.8660254 = 0.476314
        #expect(isApproximatelyEqual(StatusItem.rhrTermYears(deviation: 5, intraCorrelation: 0.5), 0.55 * 0.75.squareRoot(), tolerance: 1e-12))
        #expect(isApproximatelyEqual(StatusItem.rhrTermYears(deviation: 5, intraCorrelation: 0.5), 0.47631, tolerance: 1e-4))
        #expect(isApproximatelyEqual(StatusItem.rhrTermYears(deviation: 5, intraCorrelation: 0), 0.55, tolerance: 1e-12), "ρ 0 → 不折")
        #expect(isApproximatelyEqual(StatusItem.rhrTermYears(deviation: 5, intraCorrelation: -0.5), 0.47631, tolerance: 1e-4), "符号无关")
        #expect(isApproximatelyEqual(StatusItem.rhrTermYears(deviation: 5, intraCorrelation: 0.99), 0.55 * (1 - 0.81).squareRoot(), tolerance: 1e-12), "ρ 钳到 0.9")
        #expect(isApproximatelyEqual(StatusItem.rhrTermYears(deviation: -10, intraCorrelation: 0.5), -0.95263, tolerance: 1e-4))
    }

    @Test("合并截断 ±1.5 再乘增益与 0.25：上限 0.375")
    func combinedCapThenGainAndWeight() {
        // HRV −0.5 ln → +1.25；RHR +10 bpm → +0.9526；合并 2.2026 → 截到 1.5
        let hrv = StatusItem.hrvTermYears(deviation: -0.5)
        let rhr = StatusItem.rhrTermYears(deviation: 10, intraCorrelation: rho)
        #expect(hrv + rhr > 1.5)
        #expect(StatusItem.combinedYears(hrvTerm: hrv, rhrTerm: rhr) == 1.5)
        #expect(StatusItem.combinedYears(hrvTerm: -hrv, rhrTerm: -rhr) == -1.5)
        #expect(isApproximatelyEqual(StatusItem.combinedYears(hrvTerm: 0.5, rhrTerm: 0.3), 0.8, tolerance: 1e-12), "未超不截")
        // 端到端：宽区间 g ≈ 0.99939 → years = 0.25 × g × 1.5 = 0.37477 ≤ 0.375
        let output = makeOutput(hrvDeviation: -0.5, hrvLevelInterval: wideInterval, rhrDeviation: 10)
        let years = StatusItem.adjustmentYears(output: output, row: makeRow(), intraCorrelation: rho)
        #expect(isApproximatelyEqual(years, 0.25 * 1.5 * StatusItem.gain(levelInterval: wideInterval), tolerance: 1e-12))
        #expect(years <= 0.375 && years > 0.374)
        // 增益顺序：先截断再乘增益（若先乘增益再截断，窄一点的区间会给出不同值）
        let moderate: ClosedRange<Double> = -0.3...0.3   // SD 0.1824、P 0.03326 → g = 0.5965
        let g = StatusItem.gain(levelInterval: moderate)
        let moderateOutput = makeOutput(hrvDeviation: -0.5, hrvLevelInterval: moderate, rhrDeviation: 10)
        #expect(isApproximatelyEqual(
            StatusItem.adjustmentYears(output: moderateOutput, row: makeRow(), intraCorrelation: rho),
            0.25 * g * 1.5, tolerance: 1e-12
        ))
    }

    @Test("噪声大时增益趋零：levelInterval 极窄 vs 极宽")
    func gainVanishesWhenLevelIsPrecise() {
        // 半宽 0.01 → SD 0.00608、P 3.70e−5；σ² 0.0225 → g = 0.00164
        let narrow = StatusItem.gain(levelInterval: -0.01...0.01)
        let wide = StatusItem.gain(levelInterval: wideInterval)
        #expect(narrow < 0.01)
        #expect(isApproximatelyEqual(narrow, 0.00164, tolerance: 1e-4))
        #expect(wide > 0.99)
        #expect(isApproximatelyEqual(wide, 0.99939, tolerance: 1e-4))
        #expect(StatusItem.gain(levelInterval: 4.0...4.0) == 0, "退化为点 → 0")
        // 公式形态：P = σ² 时 g = 0.5（半宽 = 1.645 × 0.15 = 0.24675）
        #expect(isApproximatelyEqual(StatusItem.gain(levelInterval: -0.24675...0.24675), 0.5, tolerance: 1e-6))
        // 端到端：同样的偏离，窄区间几乎不产生年数
        let narrowOutput = makeOutput(hrvDeviation: -0.5, hrvLevelInterval: -0.01...0.01, rhrDeviation: 10)
        let wideOutput = makeOutput(hrvDeviation: -0.5, hrvLevelInterval: wideInterval, rhrDeviation: 10)
        let narrowYears = StatusItem.adjustmentYears(output: narrowOutput, row: makeRow(), intraCorrelation: rho)
        let wideYears = StatusItem.adjustmentYears(output: wideOutput, row: makeRow(), intraCorrelation: rho)
        #expect(narrowYears < 0.001)
        #expect(wideYears > 0.37)
    }

    @Test("带标签夜状态项为零、TRAVEL 为 unavailable")
    func labelsZeroOrUnavailable() {
        for label in [ContextLabel.exogenous, .training, .transientImmune] {
            let output = makeOutput(hrvDeviation: -0.5, hrvLevelInterval: wideInterval, rhrDeviation: 10, labels: [label], band: .below)
            #expect(StatusItem.adjustmentYears(output: output, row: makeRow(), intraCorrelation: rho) == 0, "\(label.rawValue) 置零")
            let adjustment = StatusItem.evaluate(output: output, row: makeRow(), intraCorrelation: rho)
            #expect(adjustment.years == 0)
            #expect(adjustment.tier == .care, "\(label.rawValue) 只置零年数，四档照评")
        }
        // LATE / WEEKEND / LUTEAL 不置零
        for label in [ContextLabel.late, .weekend, .luteal] {
            let output = makeOutput(hrvDeviation: -0.5, hrvLevelInterval: wideInterval, rhrDeviation: 10, labels: [label])
            #expect(StatusItem.adjustmentYears(output: output, row: makeRow(), intraCorrelation: rho) > 0.37, "\(label.rawValue) 不置零")
        }
        // TRAVEL → unavailable（years 0、tier nil）
        let travel = makeOutput(hrvDeviation: -0.5, hrvLevelInterval: wideInterval, rhrDeviation: 10, labels: [.travel], band: .below)
        #expect(StatusItem.evaluate(output: travel, row: makeRow(), intraCorrelation: rho) == .unavailable)
        #expect(StatusItem.adjustmentYears(output: travel, row: makeRow(), intraCorrelation: rho) == 0)
        // 未打分 → unavailable
        let unscored = makeOutput(hrvDeviation: -0.5, hrvLevelInterval: wideInterval, rhrDeviation: 10, band: .below)
        #expect(StatusItem.evaluate(output: unscored, row: makeRow(isScored: false), intraCorrelation: rho) == .unavailable)
        // 校准夜（打分但 user_calibrating，!isDetectorEligible）→ years 0，tier 照评
        let calibrating = StatusItem.evaluate(output: unscored, row: makeRow(isCalibrating: true), intraCorrelation: rho)
        #expect(calibrating.years == 0)
        #expect(calibrating.tier == .care)
        #expect(StatusAdjustment.unavailable.years == 0 && StatusAdjustment.unavailable.tier == nil)
    }

    @Test("lnRMSSD 当日无输出 → 0；d_t 缺失按 0")
    func missingFeatures() {
        let noHRV = makeOutput(hrvDeviation: nil, rhrDeviation: 10, includeHRV: false)
        #expect(StatusItem.adjustmentYears(output: noHRV, row: makeRow(), intraCorrelation: rho) == 0)
        let hrvNilDeviation = makeOutput(hrvDeviation: nil, hrvLevelInterval: wideInterval, rhrDeviation: 5)
        let years = StatusItem.adjustmentYears(output: hrvNilDeviation, row: makeRow(), intraCorrelation: rho)
        #expect(isApproximatelyEqual(years, 0.25 * StatusItem.gain(levelInterval: wideInterval) * 0.47631, tolerance: 1e-4), "只剩 RHR 项")
        let rhrNilDeviation = makeOutput(hrvDeviation: 0.5, hrvLevelInterval: wideInterval, rhrDeviation: nil)
        #expect(isApproximatelyEqual(
            StatusItem.adjustmentYears(output: rhrNilDeviation, row: makeRow(), intraCorrelation: rho),
            -0.25 * StatusItem.gain(levelInterval: wideInterval) * 1.25, tolerance: 1e-12
        ))
    }

    // MARK: - 四档

    typealias TierCase = (band: BandPosition, yellow: Bool, red: Bool, labels: Set<ContextLabel>, scored: Bool, expected: StatusTier?)

    static let tierCases: [TierCase] = [
        (.within, false, false, [], true, .steady),
        (.above, false, false, [], true, .go),
        (.below, false, false, [], true, .care),
        (.unavailable, false, false, [], true, nil),
        (.above, true, false, [], true, .recover),
        (.within, false, true, [], true, .recover),
        (.below, true, true, [], true, .recover),
        (.within, false, false, [.travel], true, nil),
        (.above, true, false, [.travel, .late], true, nil),
        (.within, false, false, [], false, nil),
        (.unavailable, true, true, [], true, nil),
        (.above, false, false, [.exogenous, .weekend, .luteal], true, .go),
    ]

    @Test("四档映射全表（12 例）", arguments: tierCases)
    func tierTable(_ row: TierCase) {
        #expect(StatusItem.tier(band: row.band, acuteIsYellow: row.yellow, cusumIsRed: row.red, labels: row.labels, isScored: row.scored) == row.expected)
    }

    @Test("evaluate 的 tier 与 tier(...) 一致")
    func evaluateTierMatchesTable() {
        let output = makeOutput(hrvDeviation: 0.1, band: .above, acuteIsYellow: true)
        let adjustment = StatusItem.evaluate(output: output, row: makeRow(), intraCorrelation: rho)
        #expect(adjustment.tier == .recover)
        let calm = makeOutput(hrvDeviation: 0.1, band: .above)
        #expect(StatusItem.evaluate(output: calm, row: makeRow(), intraCorrelation: rho).tier == .go)
    }

    // MARK: - 个体内相关

    private func outputs(pattern: [(Double, Double)], repeats: Int) -> [DailyEngineOutput] {
        var result: [DailyEngineOutput] = []
        for repeatIndex in 0..<repeats {
            for (offset, pair) in pattern.enumerated() {
                result.append(makeOutput(hrvDeviation: pair.0, rhrDeviation: pair.1, dayIndex: repeatIndex * pattern.count + offset))
            }
        }
        return result
    }

    @Test("个体内相关需要 ≥42 对且钳制")
    func intraIndividualCorrelation() {
        // 模式 (1,1),(2,3),(3,2) 的 Pearson r = 0.5；重复 14 次 = 42 对，r 不变。
        let pattern: [(Double, Double)] = [(1, 1), (2, 3), (3, 2)]
        #expect(isApproximatelyEqual(
            StatusItem.intraIndividualCorrelation(outputs: outputs(pattern: pattern, repeats: 14)) ?? -1, 0.5, tolerance: 1e-12
        ))
        // 41 对 → nil
        var fortyOne = outputs(pattern: pattern, repeats: 14)
        fortyOne.removeLast()
        #expect(fortyOne.count == 41)
        #expect(StatusItem.intraIndividualCorrelation(outputs: fortyOne) == nil)
        // 缺一边 d_t 的日子不算配对：42 条里 1 条无 RHR → 41 对 → nil
        var withGap = outputs(pattern: pattern, repeats: 14)
        withGap[5] = makeOutput(hrvDeviation: 2, rhrDeviation: nil, dayIndex: 5)
        #expect(StatusItem.intraIndividualCorrelation(outputs: withGap) == nil)
        // 生理方向（RHR↑ HRV↓，r 为负）取绝对值：(1,3),(2,2),(3,1) r = −1 → |r| 1 → 钳到 0.9
        let negative: [(Double, Double)] = [(1, 3), (2, 2), (3, 1)]
        #expect(StatusItem.intraIndividualCorrelation(outputs: outputs(pattern: negative, repeats: 14)) == 0.9)
        // 负的中等相关：(1,3),(2,1),(3,2) r = −0.5 → 0.5
        let negativeModerate: [(Double, Double)] = [(1, 3), (2, 1), (3, 2)]
        #expect(isApproximatelyEqual(
            StatusItem.intraIndividualCorrelation(outputs: outputs(pattern: negativeModerate, repeats: 14)) ?? -1, 0.5, tolerance: 1e-12
        ))
        // 常数序列（方差 0）→ 非有限 → nil
        let constant: [(Double, Double)] = [(1, 2)]
        #expect(StatusItem.intraIndividualCorrelation(outputs: outputs(pattern: constant, repeats: 42)) == nil)
        #expect(StatusItem.intraIndividualCorrelation(outputs: []) == nil)
        #expect(AgeParameters.Status.intraCorrelationMinimumPairs == 42)
    }

    @Test("确定性：同一输入两次评估逐位相同")
    func deterministic() {
        let output = makeOutput(hrvDeviation: -0.31, hrvLevelInterval: -0.27...0.19, rhrDeviation: 3.7, band: .below)
        let a = StatusItem.evaluate(output: output, row: makeRow(), intraCorrelation: 0.43)
        let b = StatusItem.evaluate(output: output, row: makeRow(), intraCorrelation: 0.43)
        #expect(a == b)
        #expect(a.years.bitPattern == b.years.bitPattern)
    }
}
