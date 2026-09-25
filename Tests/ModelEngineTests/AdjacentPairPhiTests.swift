import Foundation
import Testing
@testable import ModelEngine

/// `AdjacentPairPhi`（阶段 7 Task 10，裁定 R-P7-13）：只配日历相邻的对、收缩公式与边界。
@Suite("AdjacentPairPhi：相邻对 φ 向 0.4 收缩（阶段 7 Task 10）")
struct AdjacentPairPhiTests {

    private let target = EngineParameters.AcuteScale.phiShrinkTarget
    private let prior = EngineParameters.AcuteScale.phiPriorPairs
    private let minimum = EngineParameters.AcuteScale.phiMinimumPairs
    private let bounds = EngineParameters.AcuteScale.phiBounds

    /// 每两夜一对（第 3k、3k + 1 天），对内两值相等、对与对之间正负交替，中间隔一夜缺失：相邻对完全相关（r₁ = 1），
    /// 按行序拼接后是 +a, +a, −a, −a, …，滞后 1 的乘积正负相抵，Yule–Walker ≈ 0。
    private func pairedSeries(pairs: Int) -> [(day: Int, value: Double)] {
        (0..<pairs).flatMap { k -> [(day: Int, value: Double)] in
            let value = k.isMultiple(of: 2) ? 1.0 + 0.01 * Double(k) : -1.0 - 0.01 * Double(k)
            return [(day: 3 * k, value: value), (day: 3 * k + 1, value: value)]
        }
    }

    @Test("不相邻的夜不配对：隔一夜的两值不进 r₁，拼接的 Yule–Walker 与相邻对不同")
    func nonAdjacentNightsAreNotPaired() throws {
        let series = pairedSeries(pairs: 40)
        let pairs = AdjacentPairPhi.adjacentPairs(series)
        #expect(pairs.count == 40)
        #expect(pairs.allSatisfy { $0.0 == $0.1 })
        let r1 = try #require(AdjacentPairPhi.correlation(pairs))
        #expect(abs(r1 - 1) < 1e-12)
        let spliced = try #require(ARCalibrator.estimatePhi(residuals: series.map(\.value)))
        #expect(abs(spliced) < 0.1)
        let phi = AdjacentPairPhi.estimate(
            z: series, shrinkTarget: target, priorPairs: prior, minimumPairs: minimum, bounds: bounds
        )
        // (40·1 + 30·0.4)/70 = 0.743，在界内。
        #expect(abs(phi - (40 + 30 * 0.4) / 70) < 1e-12)
    }

    @Test("收缩公式与边界：(n·r₁ + 30·0.4)/(n + 30)，裁到 [0, 0.8]；< 10 对或 r₁ 无定义 → 0.4")
    func shrinkageAndBounds() {
        // 9 对：不足 10 → 目标值。
        #expect(AdjacentPairPhi.estimate(
            z: pairedSeries(pairs: 9), shrinkTarget: target, priorPairs: prior, minimumPairs: minimum, bounds: bounds
        ) == 0.4)
        // 400 对完全相关：(400 + 12)/430 = 0.958 → 裁到 0.8。
        #expect(AdjacentPairPhi.estimate(
            z: pairedSeries(pairs: 400), shrinkTarget: target, priorPairs: prior, minimumPairs: minimum, bounds: bounds
        ) == 0.8)
        // 对内反号（r₁ = −1）、200 对：(−200 + 12)/230 < 0 → 裁到 0。
        let anti = (0..<200).flatMap { k -> [(day: Int, value: Double)] in
            let value = 1.0 + 0.01 * Double(k % 7)
            return [(day: 3 * k, value: value), (day: 3 * k + 1, value: -value)]
        }
        #expect(AdjacentPairPhi.estimate(
            z: anti, shrinkTarget: target, priorPairs: prior, minimumPairs: minimum, bounds: bounds
        ) == 0)
        // 常数：方差为 0，r₁ 无定义 → 目标值。
        let constant = (0..<60).map { (day: $0, value: 0.5) }
        #expect(AdjacentPairPhi.correlation(AdjacentPairPhi.adjacentPairs(constant)) == nil)
        #expect(AdjacentPairPhi.estimate(
            z: constant, shrinkTarget: target, priorPairs: prior, minimumPairs: minimum, bounds: bounds
        ) == 0.4)
    }

    @Test("AR(1)（φ = 0.45）随机保留 50% 的夜：相邻对估计无偏，拼接估计偏低（复现审计第 4 项的方向）")
    func adjacentPairsAreUnbiasedUnderMissingness() {
        var generator = SeededGenerator(seed: 11)
        var x = generator.nextGaussian()
        var kept: [(day: Int, value: Double)] = []
        for day in 0..<20_000 {
            if generator.nextUnitOpen() < 0.5 {
                kept.append((day: day, value: x))
            }
            x = 0.45 * x + (1 - 0.45 * 0.45).squareRoot() * generator.nextGaussian()
        }
        let adjacent = AdjacentPairPhi.correlation(AdjacentPairPhi.adjacentPairs(kept)) ?? 0
        let spliced = ARCalibrator.estimatePhi(residuals: kept.map(\.value)) ?? 0
        #expect(abs(adjacent - 0.45) < 0.03)
        #expect(spliced < 0.35)
    }
}
