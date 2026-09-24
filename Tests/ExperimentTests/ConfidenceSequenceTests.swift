import Foundation
import Testing
@testable import Experiment

@Suite("置信序列乘数（规格 9.3 anytime-valid；Robbins 正态混合的渐近形式）")
struct ConfidenceSequenceTests {

    @Test("CS 乘数黄金值：60 → 3.035、150 → 3.080、365 → 3.177（容差 1e-3）")
    func goldenValues() {
        #expect(isApproximatelyEqual(ConfidenceSequence.multiplier(n: 60), 3.035, tolerance: 1e-3))
        #expect(isApproximatelyEqual(ConfidenceSequence.multiplier(n: 150), 3.080, tolerance: 1e-3))
        #expect(isApproximatelyEqual(ConfidenceSequence.multiplier(n: 365), 3.177, tolerance: 1e-3))
    }

    /// 期望值由 `tools/experiment_analysis_reference.py` 的 `cs_multiplier` 生成（Python 3.14 math 模块），它按
    /// Waudby-Smith 等论文里均值半宽的**原式**（均值半宽 σ̂·√[2(tρ²+1)/(t²ρ²) · ln(√(tρ²+1)/α)]，再乘 √t）计算，
    /// 与 Swift 的化简式代数等价、运算顺序不同，所以按相对 1e-12 对拍而不是逐位。
    @Test("CS 乘数与 Python 独立实现对拍（原式 vs 化简式，相对 1e-12）")
    func matchesPythonReference() {
        let reference: [(alpha: Double, targetN: Int, n: Int, m: Double)] = [
            (0.05, 60, 1, 7.235492430180839),
            (0.05, 60, 10, 3.4642561200457522),
            (0.05, 60, 60, 3.0352089903762534),
            (0.05, 60, 150, 3.0795140489058217),
            (0.05, 60, 365, 3.1770709931966157),
            (0.05, 60, 1000, 3.311513472544325),
            (0.1, 150, 150, 2.7639385725679033),
            (0.01, 30, 500, 3.814382417919304),
        ]
        for row in reference {
            let m = ConfidenceSequence.multiplier(n: row.n, alpha: row.alpha, targetN: row.targetN)
            #expect(isApproximatelyEqual(m, row.m, tolerance: 1e-12 * row.m), "α \(row.alpha) n* \(row.targetN) n \(row.n)")
        }
        // 缺省参数就是 α 0.05、n* 60（规格 9.3；`ExperimentConstants.Analysis`）。
        #expect(ConfidenceSequence.multiplier(n: 365) == ConfidenceSequence.multiplier(n: 365, alpha: 0.05, targetN: 60))
    }

    @Test("CS 乘数恒大于 1.96")
    func alwaysWiderThanFixedN() {
        for n in 1...5_000 {
            #expect(ConfidenceSequence.multiplier(n: n) > 1.96)
        }
        for targetN in [15, 60, 150, 365] {
            for n in [1, 2, 7, 59, 60, 61, 1_000, 100_000] {
                #expect(ConfidenceSequence.multiplier(n: n, alpha: 0.05, targetN: targetN) > 1.96)
            }
        }
    }

    @Test("CS 乘数在 n* 附近最小：离 n* 越远越宽（边界在显示门槛处最紧）")
    func tightestNearTarget() {
        let atTarget = ConfidenceSequence.multiplier(n: 60)
        for n in [10, 30, 45, 90, 150, 365, 2_000] {
            #expect(ConfidenceSequence.multiplier(n: n) > atTarget)
        }
    }
}
