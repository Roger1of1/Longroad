import Foundation
import Testing
@testable import ModelEngine

/// `BlockBootstrap` 与 `ARCalibrator` 的边际 SD 版（阶段 7 Task 10，裁定 R-P7-14）。
@Suite("块自助法与经验方差的阈值校准（阶段 7 Task 10）")
struct BlockBootstrapTests {

    private let target = EngineParameters.CUSUM.targetARL0Days
    private let k = EngineParameters.CUSUM.k
    private let maxLength = EngineParameters.Calibration.productionSimulationLength

    private func gaussians(_ count: Int, seed: UInt64, sd: Double = 1) -> [Double] {
        var generator = SeededGenerator(seed: seed)
        return (0..<count).map { _ in sd * generator.nextGaussian() }
    }

    @Test("块自助：同种子逐位相同；换种子不同")
    func deterministicForSeed() {
        let residuals = gaussians(300, seed: 5)
        let first = BlockBootstrap.calibrate(
            residuals: residuals, meanBlockLength: 7, targetARL0: target, k: k, simulations: 300, maxLength: maxLength, seed: 1
        )
        let second = BlockBootstrap.calibrate(
            residuals: residuals, meanBlockLength: 7, targetARL0: target, k: k, simulations: 300, maxLength: maxLength, seed: 1
        )
        let other = BlockBootstrap.calibrate(
            residuals: residuals, meanBlockLength: 7, targetARL0: target, k: k, simulations: 300, maxLength: maxLength, seed: 2
        )
        #expect(first == second)
        #expect(first.threshold != other.threshold)
        #expect(first.bootstrapResidualCount == 300)
        #expect(first.marginalSD == nil)
    }

    @Test("块自助：重采下标流的平均块长 ≈ 7（20 万步）")
    func meanBlockLengthIsSeven() {
        var generator = SeededGenerator(seed: 9)
        var resampler = BlockBootstrap.StationaryResampler(count: 1_000, meanBlockLength: 7)
        var previous = resampler.next(&generator)
        var blocks = 1
        let steps = 200_000
        for _ in 1..<steps {
            let index = resampler.next(&generator)
            if index != (previous + 1) % 1_000 {
                blocks += 1
            }
            previous = index
        }
        let meanLength = Double(steps) / Double(blocks)
        // 另起一块恰好抽到「下一个」下标的概率 1/1000，块数最多少数一点点。
        #expect(abs(meanLength - 7) < 0.15, "平均块长 \(meanLength)")
    }

    @Test("块自助：iid 残差上的 h 与单位方差 AR(1)(φ = 0) 的 h 相差 < 5%")
    func iidBootstrapMatchesUnitAR1() {
        let residuals = gaussians(5_000, seed: 3)
        let bootstrap = BlockBootstrap.calibrate(
            residuals: residuals, meanBlockLength: 7, targetARL0: target, k: k, simulations: 2_000, maxLength: maxLength, seed: 17
        )
        let ar1 = ARCalibrator.calibrate(phi: 0, targetARL0: target, k: k, simulations: 2_000, maxLength: maxLength, seed: 17)
        #expect(abs(bootstrap.threshold - ar1.threshold) / ar1.threshold < 0.05, "\(bootstrap.threshold) vs \(ar1.threshold)")
    }

    @Test("块自助：空或含非有限值 → 退回单位方差 AR(1)（φ = 0），不 trap")
    func degenerateResidualsFallBack() {
        let fallback = ARCalibrator.calibrate(phi: 0, targetARL0: target, k: k, simulations: 100, maxLength: maxLength, seed: 4)
        #expect(BlockBootstrap.calibrate(
            residuals: [], meanBlockLength: 7, targetARL0: target, k: k, simulations: 100, maxLength: maxLength, seed: 4
        ) == fallback)
        #expect(BlockBootstrap.calibrate(
            residuals: [1, .nan], meanBlockLength: 7, targetARL0: target, k: k, simulations: 100, maxLength: maxLength, seed: 4
        ) == fallback)
    }

    @Test("经验方差：残差 SD 1.35 时 h 高于单位方差；σ = 1 与单位方差逐位相同、结果不记 σ")
    func empiricalVarianceRaisesThreshold() {
        let unit = ARCalibrator.calibrate(phi: 0.4, targetARL0: target, k: k, simulations: 1_000, maxLength: maxLength, seed: 8)
        let scaled = ARCalibrator.calibrate(
            phi: 0.4, marginalSD: 1.35, targetARL0: target, k: k, simulations: 1_000, maxLength: maxLength, seed: 8
        )
        let one = ARCalibrator.calibrate(
            phi: 0.4, marginalSD: 1, targetARL0: target, k: k, simulations: 1_000, maxLength: maxLength, seed: 8
        )
        #expect(scaled.threshold > unit.threshold + 0.5)
        #expect(scaled.marginalSD == 1.35)
        #expect(one == unit)
        #expect(one.marginalSD == nil)
        // σ 非有限或 ≤ 0 按 1。
        #expect(ARCalibrator.calibrate(
            phi: 0.4, marginalSD: .nan, targetARL0: target, k: k, simulations: 1_000, maxLength: maxLength, seed: 8
        ) == unit)
    }

    @Test("经验方差的备忘：键含 σ，取回与重算逐位相同；单位方差条目不受影响；编解码往返")
    func scaledMemo() throws {
        var memo = CalibrationMemo()
        let first = ARCalibrator.calibrate(
            phi: 0.3, marginalSD: 1.2, targetARL0: target, k: k, simulations: 200, maxLength: maxLength, seed: 2, memo: &memo
        )
        let unit = ARCalibrator.calibrate(
            phi: 0.3, targetARL0: target, k: k, simulations: 200, maxLength: maxLength, seed: 2, memo: &memo
        )
        #expect(memo.count == 2)
        let cached = ARCalibrator.calibrate(
            phi: 0.3, marginalSD: 1.2, targetARL0: target, k: k, simulations: 200, maxLength: maxLength, seed: 2, memo: &memo
        )
        #expect(cached == first)
        #expect(memo.count == 2)
        #expect(unit != first)
        let decoded = try JSONDecoder().decode(CalibrationMemo.self, from: JSONEncoder().encode(memo))
        #expect(decoded == memo)
        // 没有 σ ≠ 1 的条目时不写 `scaled` 键：与改动前的 JSON 同形。
        var plain = CalibrationMemo()
        _ = ARCalibrator.calibrate(phi: 0.3, targetARL0: target, k: k, simulations: 200, maxLength: maxLength, seed: 2, memo: &plain)
        let json = try #require(String(data: JSONEncoder().encode(plain), encoding: .utf8))
        #expect(!json.contains("scaled"))
        #expect(!json.contains("marginalSD"))
    }
}
