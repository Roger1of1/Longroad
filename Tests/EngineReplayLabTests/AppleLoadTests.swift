import Foundation
import ModelEngine
import Testing
import TestSupport
import VitalsCore
@testable import EngineReplayLab

/// 车道 I T33b（裁定 R-P7-I24，预注册见车道 I 计划 T33「T33b 执行口径」）：Apple 口径的白天负荷与第 36 节的 L∅ / L0 / L1。
@Suite("Apple 白天负荷（车道 I T33b）")
struct AppleLoadTests {

    private static let seed: UInt64 = 20_260_923

    @Test("负荷模型：同一个人逐位可复现；没戴的日子 nil、其余夜的噪声不因戴表与否错位；随 strain 单调（同一噪声下）")
    func loadModel() {
        let user = SyntheticUser.generate(populationSeed: Self.seed, userIndex: 3, dayRange: 200...210, population: .phase7)
        let observations = PhysiologyModel.observe(user: user, effects: [], data: .appleWatch)
        let all = AppleLoadModel.loads(user: user, observations: observations) { _ in true }
        #expect(all == AppleLoadModel.loads(user: user, observations: observations) { _ in true })
        #expect(all.allSatisfy { ($0 ?? 0) > 0 })
        let even = AppleLoadModel.loads(user: user, observations: observations) { $0 % 2 == 0 }
        for night in observations.indices {
            #expect(even[night] == (night % 2 == 0 ? all[night] : nil))
        }
        // 噪声相同时负荷只随 strain 变：负荷 ÷ exp(0.15 × strain) 是纯噪声项，其对数的 SD 接近 0.25。
        let logNoise = observations.indices.compactMap { night in
            all[night].map { log($0 / AppleLoadModel.scaleKilocalories) - AppleLoadModel.strainSlope * observations[night].strain }
        }
        let mean = logNoise.reduce(0, +) / Double(logNoise.count)
        let sd = (logNoise.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Double(logNoise.count - 1)).squareRoot()
        #expect(abs(sd - AppleLoadModel.noiseSD) < 0.05, "\(sd)")
    }

    @Test("预设：与 apple 同种子、同规模；WHOOP 一对 + L∅ / L0 / L1 各一对；三个口径的负荷用法固定、不随生产变")
    func presets() {
        let configuration = ReplayConfiguration.appleLoad
        #expect(configuration.populationSeeds == ReplayConfiguration.apple.populationSeeds)
        #expect(configuration.usersPerSeed == ReplayConfiguration.apple.usersPerSeed && configuration.dayRange == ReplayConfiguration.apple.dayRange)
        #expect(configuration.scenarios.count == 8)
        for use in AppleLoadUse.allCases {
            #expect(configuration.scenarios.contains(use.nullScenario) && configuration.scenarios.contains(use.acuteScenario))
            #expect(use.dataVariant.appleLoad == use)
            #expect(use.dataVariant.isAppleWatch)
        }
        #expect(ReplayScenario.DataVariant.appleWatch.appleLoad == EngineParameters.Covariates.appleLoadProduction)
        #expect(ReplayScenario.DataVariant.production.appleLoad == nil)
        #expect(ReplayConfiguration.appleLoadHoldout.populationSeeds == ReplayConfiguration.holdoutSeeds)
    }

    @Test("缩小版回放：生产的 Apple 口径与 L1（ModelEngine 2.19.0 的生产）逐位相同；L0 / L1 的负荷进了 strain 槽；第 36 节两张表都出")
    func smallRun() {
        let configuration = ReplayConfiguration(
            populationSeeds: [Self.seed], usersPerSeed: SlowTests.scale(quick: 2, full: 6), dayRange: 380...390,
            calibrationSimulations: 100,
            scenarios: [.null, .acute, .appleNull] + AppleLoadUse.allCases.flatMap { [$0.nullScenario, $0.acuteScenario] }
        )
        let results = ReplayLab.runSequentially(configuration)
        for outcome in results.outcomes {
            #expect(outcome.nullTallies[AppleLoadUse.regressionColumn.nullScenario] == outcome.nullTallies[.appleNull])
            #expect(outcome.covariates[AppleLoadUse.regressionColumn.nullScenario] == outcome.covariates[.appleNull])
        }

        // 一个人的轨迹：L∅ 的行没有 strain；L0 / L1 的 aw- 行带负荷，两者的行逐位相同（只差引擎的回归块）。
        let user = SyntheticUser.generate(populationSeed: Self.seed, userIndex: 1, dayRange: 380...390, population: .phase7)
        var memo = CalibrationMemo()
        func trace(_ use: AppleLoadUse) -> UserRunTrace {
            let scenario = use.nullScenario
            return UserReplay.run(
                user: user, scenario: scenario, effects: EffectSchedule.effects(for: scenario, user: user),
                calibrationSimulations: 100, memo: &memo
            )
        }
        let none = trace(.off)
        let strain = trace(.strainSlot)
        let column = trace(.regressionColumn)
        #expect(none.rows.allSatisfy { $0.strain == nil })
        #expect(strain.rows.filter { $0.strain != nil }.count > strain.rows.count / 2, "多数白天戴着表")
        #expect(strain.rows.map(\.strain) == column.rows.map(\.strain))
        let report = ReplayReport.appleLoadMarkdown(results, command: "test", section: .p7AppleLoad)
        #expect(report.contains("### 36.AJ2. ") && report.contains("### 36.AJ3. "))
        #expect(!report.contains("### AJ2."), "小标题都带节前缀")
        for use in AppleLoadUse.allCases {
            #expect(report.contains(use.labTitle))
        }
    }
}
