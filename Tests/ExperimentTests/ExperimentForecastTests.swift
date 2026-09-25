import Foundation
import Testing
@testable import Experiment

/// 所需单元与所需日的估算（阶段 7 计划 Task 9，裁定 R-P7-11、R-P7-B8；规格 9.3 功效段）。
@Suite("所需单元估算：等价与检出、按本人变异、所需日（阶段 7 Task 9）")
struct ExperimentForecastTests {

    /// 暴力对照：同一式在 60…2,000 上逐个试。
    static func bruteForce(sd: Double, margin: Double, z: Double, strict: Bool) -> Int? {
        (60...2_000).first { n in
            let width = (ConfidenceSequence.multiplier(n: n) + z) * 2 * sd / Double(n).squareRoot()
            return strict ? width < margin : width <= margin
        }
    }

    @Test("标准正态分位数：Φ⁻¹(0.975) = 1.959963984540054、Φ⁻¹(0.8) = 0.8416212335729143、Φ⁻¹(0.9) = 1.2815515655446004（±1e-12）")
    func normalQuantileGoldenValues() {
        #expect(isApproximatelyEqual(StandardNormal.quantile(0.975), ExperimentConstants.Analysis.fixedNQuantile, tolerance: 1e-12))
        #expect(isApproximatelyEqual(StandardNormal.quantile(0.8), 0.8416212335729143, tolerance: 1e-12))
        #expect(isApproximatelyEqual(StandardNormal.quantile(0.9), 1.2815515655446004, tolerance: 1e-12))
        #expect(isApproximatelyEqual(StandardNormal.quantile(0.5), 0, tolerance: 1e-15))
        #expect(isApproximatelyEqual(StandardNormal.quantile(0.025), -ExperimentConstants.Analysis.fixedNQuantile, tolerance: 1e-12))
    }

    @Test("unitsNeeded：σ = 1 等价——功效 → 0 即计划原式 m(n)·2σ/√n < 0.5 的「最早可达」点 ≈ 150（±10）；功效 0.8 约 310（给用户的口径）")
    func equivalenceUnits() throws {
        let reachable = try #require(ExperimentForecast.unitsNeeded(sd: 1, goal: .equivalence, power: 0))
        #expect(abs(reachable - 150) <= 10, "最早可达 \(reachable)")
        #expect(reachable == Self.bruteForce(sd: 1, margin: 0.5, z: 0, strict: true))
        #expect(ConfidenceSequence.multiplier(n: reachable) * 2 / Double(reachable).squareRoot() < 0.5)
        #expect(ConfidenceSequence.multiplier(n: reachable - 1) * 2 / Double(reachable - 1).squareRoot() >= 0.5)

        let planned = try #require(ExperimentForecast.unitsNeeded(sd: 1, goal: .equivalence, power: ExperimentConstants.Equivalence.defaultPower))
        #expect(planned == Self.bruteForce(sd: 1, margin: 0.5, z: 1.2815515655446004, strict: true))
        #expect((290...330).contains(planned), "功效 0.8 的等价 \(planned)")
        // 零假设模拟 5：n = 365（> 功效 0.8 的点）时实测可达比例约 87%（N = 1,000），与这里一致。
        #expect(planned < 365)
    }

    @Test("unitsNeeded：σ = 1、功效 0.8 的检出与规格 9.3 功效段一致（60 个约 1.0 SD、150 个约 0.64、365 个约 0.42）；δ = 0.5 与式逐位相同")
    func detectionMatchesSpecPowerParagraph() throws {
        for (effect, expected) in [(1.0, 60), (0.64, 150), (0.42, 365)] {
            let units = try #require(ExperimentForecast.unitsNeeded(sd: 1, goal: .detect(effect: effect), power: 0.8))
            #expect(abs(Double(units - expected)) <= 0.06 * Double(expected), "δ = \(effect)：\(units) 对规格的约 \(expected)")
        }
        let half = try #require(ExperimentForecast.unitsNeeded(sd: 1, goal: .detect(effect: 0.5), power: 0.8))
        #expect(half == Self.bruteForce(sd: 1, margin: 0.5, z: 0.8416212335729143, strict: false))
        #expect((230...270).contains(half), "δ = 0.5：\(half)")
    }

    @Test("按本人变异：σ 越大需要越多（σ = 1.3 约 1.69 倍）；达不到或参数无效为 nil")
    func scalesWithResidualSD() throws {
        let one = try #require(ExperimentForecast.unitsNeeded(sd: 1, goal: .equivalence, power: 0.8))
        let wide = try #require(ExperimentForecast.unitsNeeded(sd: 1.3, goal: .equivalence, power: 0.8))
        #expect(wide > one)
        #expect(isApproximatelyEqual(Double(wide) / Double(one), 1.69, tolerance: 0.08))
        #expect(ExperimentForecast.unitsNeeded(sd: 3, goal: .equivalence, power: 0.8) == nil, "σ = 3：2,000 个之内达不到")
        #expect(ExperimentForecast.unitsNeeded(sd: 0.2, goal: .equivalence, power: 0.8) == 60, "变异很小时下限是显示门槛")
        #expect(ExperimentForecast.unitsNeeded(sd: 0, goal: .equivalence, power: 0.8) == nil)
        #expect(ExperimentForecast.unitsNeeded(sd: .nan, goal: .equivalence, power: 0.8) == nil)
        #expect(ExperimentForecast.unitsNeeded(sd: 1, goal: .equivalence, power: 1) == nil)
        #expect(ExperimentForecast.unitsNeeded(sd: 1, goal: .detect(effect: 0), power: 0.8) == nil)
        #expect(ExperimentForecast.unitsNeeded(sd: 1, goal: .detect(effect: 0.5), power: 0) == nil)
    }

    @Test("本人变异从估计反推：σ ≈ SE·√n / 2（按日聚合的 SE，已含日内相关）；SE 无效或 n < 1 为 nil；模拟数据反推出的量级合理")
    func impliedResidualSD() throws {
        let estimate = FactorEstimate(
            factor: .walkLength, n: 400, estimate: 0, standardError: 0.1, csLower: -0.3, csUpper: 0.3, fixedNLower: -0.2, fixedNUpper: 0.2
        )
        #expect(ExperimentForecast.impliedResidualSD(estimate).map { isApproximatelyEqual($0, 1.0, tolerance: 1e-12) } == true)
        let broken = FactorEstimate(
            factor: .walkLength, n: 400, estimate: 0, standardError: 0, csLower: 0, csUpper: 0, fixedNLower: 0, fixedNUpper: 0
        )
        #expect(ExperimentForecast.impliedResidualSD(broken) == nil)
        // 模拟：潜变量 SD ≈ 0.99、日效应在同日两臂间大半抵消，反推的是「对功效有效的」σ（种子 0xF0_0001：走动 0.73、间隔 1.02，
        // 滞后 7 天 HAC 的方差估计本身有约两成的抽样波动），只核对量级。
        let simulation = ExperimentSimulator.run(ExperimentSimulator.Configuration(seed: 0xF0_0001), outcomeUnits: 500)
        let rating = try #require(ExperimentAnalyzer.analyze(simulation.inputs(), asOf: ExperimentFixture.at(60 * 24 * 400)).rating)
        for factor in ExperimentFactor.allCases {
            let estimate = try #require(rating.main[factor])
            let sd = try #require(ExperimentForecast.impliedResidualSD(estimate))
            #expect((0.5...1.5).contains(sd), "\(factor.rawValue)：\(sd)")
        }
    }

    @Test("daysNeeded：⌈单元 / 每日单元⌉，不少于 56 天；每日单元 ≤ 0 或非有限为 nil")
    func daysNeeded() {
        #expect(ExperimentForecast.daysNeeded(units: 310, unitsPerDay: 2.4) == 130)
        #expect(ExperimentForecast.daysNeeded(units: 312, unitsPerDay: 2.4) == 130)
        #expect(ExperimentForecast.daysNeeded(units: 313, unitsPerDay: 2.4) == 131)
        #expect(ExperimentForecast.daysNeeded(units: 60, unitsPerDay: 3) == ExperimentConstants.Analysis.minimumClaimDays)
        #expect(ExperimentForecast.daysNeeded(units: 60, unitsPerDay: 0) == nil)
        #expect(ExperimentForecast.daysNeeded(units: 60, unitsPerDay: .infinity) == nil)
        #expect(ExperimentForecast.daysNeeded(units: -1, unitsPerDay: 1) == nil)
    }
}
