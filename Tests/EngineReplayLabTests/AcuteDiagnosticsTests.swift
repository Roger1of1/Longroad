import Foundation
import ModelEngine
import Testing
import TestSupport
@testable import EngineReplayLab

/// 急性诊断（AB 表，阶段 7 Task 2）：复现审计的方向——拼接 φ̂ 偏低、相邻对无偏、干净夜 z-SD > 1。
///
/// 估计器本身的偏差用 AB 表的同一段估计代码（`AcuteDiagnostics.estimates`）在长 AR(1) 序列 + 干净夜掩码上量（审计的模拟；确定、精确）；
/// 引擎回放的小样本只核方向——每人干净的相邻对只有 70–190 对（R0 标签夜占约一半），r₁ 的抽样 SD 约 0.09，8 个人的中位离不开 ±0.05
///（完整版 120 人：相邻对 +0.02 / 留出 0.00，拼接 −0.12 / −0.13，见 `docs/replay-results.md` 第 16 节 AB 表）。
/// 慢测试门控：引擎回放默认 8 人、`DV_SLOW_TESTS=1` 20 人（同一断言）。
@Suite("AcuteDiagnostics：φ 的估计与干净夜 z 的刻度")
struct AcuteDiagnosticsTests {

    private static let results: ReplayResults = ReplayLab.runSequentially(ReplayConfiguration(
        populationSeeds: [20_260_923], usersPerSeed: SlowTests.scale(quick: 8, full: 20), dayRange: 480...500,
        calibrationSimulations: 200, scenarios: [.null, ReplayScenario(effects: .none, data: .noiseOnly)]
    ))

    private static func medianBias(_ estimate: (PhiEstimate) -> Double?) -> Double? {
        let biases = results.acuteDiagnostics.phi.compactMap { phi in estimate(phi).map { $0 - phi.truePhi } }.sorted()
        return ReplayReport.quantile(biases, 0.5)
    }

    /// 审计的模拟：40 条 700 夜的平稳 AR(1)（φ ~ U(0.3, 0.6)），掩码按「周五六夜 + 随机 25% 的夜不干净」（约保留一半，与 R0 标签夜的占比同量级），
    /// 经 AB 表的估计代码。返回每条的（真 φ, 拼接, 相邻对）。
    private static let simulated: [(truth: Double, concatenated: Double, adjacent: Double)] = {
        var g = SeededGenerator(seed: 20_260_925)
        return (0..<40).compactMap { _ in
            let phi = g.uniform(0.3, 0.6)
            let innovations = (0..<700).map { _ in g.nextGaussian() }
            let series = LifePlanner.ar1(innovations, phi: phi)
            let clean = series.indices.filter { night in
                let weekend = night % 7 == 4 || night % 7 == 5
                let dropped = g.nextUnitOpen() < 0.25
                return !weekend && !dropped
            }
            let estimates = AcuteDiagnostics.estimates(clean.map { (night: $0, value: series[$0]) })
            guard let concatenated = estimates.concatenated, let adjacent = estimates.adjacent else { return nil }
            return (phi, concatenated, adjacent)
        }
    }()

    private static func simulatedMedianBias(_ estimate: ((truth: Double, concatenated: Double, adjacent: Double)) -> Double) -> Double? {
        ReplayReport.quantile(simulated.map { estimate($0) - $0.truth }.sorted(), 0.5)
    }

    @Test("AB 表：拼接 φ̂ 的中位低于真 φ（复现审计方向：不相邻的夜被当成滞后 1）——估计器模拟与引擎回放都是")
    func concatenatedEstimateIsBiasedLow() throws {
        #expect(Self.simulated.count == 40)
        let simulated = try #require(Self.simulatedMedianBias { $0.concatenated })
        #expect(simulated < -0.08, "模拟：拼接偏差中位 \(simulated)")
        let bias = try #require(Self.medianBias(\.concatenated))
        #expect(bias < -0.05, "引擎：拼接偏差中位 \(bias)")
        let noise = try #require(Self.medianBias(\.noiseConcatenated))
        #expect(noise < -0.05, "引擎掩码下的生成噪声：拼接偏差中位 \(noise)")
    }

    @Test("AB 表：相邻对 φ̂ 的中位偏差 < 0.05（估计器模拟；引擎回放里明显好过拼接）")
    func adjacentPairEstimateIsNearlyUnbiased() throws {
        let simulated = try #require(Self.simulatedMedianBias { $0.adjacent })
        #expect(abs(simulated) < 0.05, "模拟：相邻对偏差中位 \(simulated)")
        let bias = try #require(Self.medianBias(\.adjacent))
        let concatenated = try #require(Self.medianBias(\.concatenated))
        #expect(abs(bias) < abs(concatenated), "引擎：相邻对 \(bias)、拼接 \(concatenated)")
        #expect(Self.results.acuteDiagnostics.phi.allSatisfy { $0.pairs >= PhiEstimate.minimumPairs })
        // 收缩是向 0.4 拉、裁在 [0, 0.8]。
        #expect(Self.results.acuteDiagnostics.phi.allSatisfy { PhiEstimate.clamp.contains($0.shrunkAdjacent) })
        #expect(PhiEstimate(truePhi: 0.5, concatenated: nil, adjacent: 0.9, pairs: 5, noiseConcatenated: nil, noiseAdjacent: nil)
            .shrunkAdjacent == 0.4)
    }

    @Test("AB 表：干净夜 z-SD 在「只有噪声」下 > 1.2（复现 1.31 的方向）；校准后的实际 ARL0 远低于设计的 120 天")
    func cleanNightScaleIsTooNarrow() throws {
        let noiseOnly = try #require(Self.results.acuteDiagnostics.channels[.noiseOnly]?[.sleepRHR])
        let sd = try #require(noiseOnly.sd)
        #expect(sd > 1.2, "只有噪声的干净夜 z-SD \(sd)")
        #expect(try #require(noiseOnly.beyondTwoShare) > 0.023)
        let arl0 = try #require(Self.results.acuteDiagnostics.arl0)
        #expect(arl0 < EngineParameters.CUSUM.targetARL0Days, "实际 ARL0 \(arl0)")
    }
}
