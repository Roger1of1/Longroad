import Foundation
import ModelEngine
import Testing
@testable import EngineReplayLab

/// 预设（阶段 7 Task 1）：留出种子、阶段 6 人群的逐位复现预设、缩小版覆盖到的阶段 7 成分、新组件的确定性。
@Suite("预设：留出种子、rf3、缩小版的覆盖、新组件确定性")
struct HoldoutPresetTests {

    @Test("holdout 的种子是 20260926–28，人数与夜数分布与 full 相同；rf3 是第 15 节那次（阶段 6 人群 + 网格）")
    func holdoutMirrorsFull() {
        let full = ReplayConfiguration.full
        let holdout = ReplayConfiguration.holdout
        #expect(holdout.populationSeeds == [20_260_926, 20_260_927, 20_260_928])
        #expect(full.populationSeeds == [20_260_923, 20_260_924, 20_260_925])
        #expect(Set(holdout.populationSeeds).isDisjoint(with: full.populationSeeds))
        #expect(holdout.usersPerSeed == full.usersPerSeed && holdout.dayRange == full.dayRange)
        #expect(holdout.scenarios == full.scenarios && holdout.levelFreezeCaps == full.levelFreezeCaps)
        #expect(holdout.calibrationSimulations == full.calibrationSimulations && holdout.population == .phase7)
        #expect(full.population == .phase7 && ReplayConfiguration.smoke.population == .phase7)
        let rf3 = ReplayConfiguration.rf3
        #expect(rf3.population == .phase6 && rf3.populationSeeds == full.populationSeeds && !rf3.hrvTuningGrid.isEmpty)
        #expect(rf3.usersPerSeed == 40 && rf3.dayRange == 730...1_095)
        // 同构成：留出种子上的人群比例（男女、记不记经期、激素避孕）与调参种子同一分布（前 40 人的抽样，只查量级）。
        func shares(_ seeds: [UInt64]) -> (female: Double, hormonal: Double) {
            let traits = seeds.flatMap { seed in
                (0..<40).map { UserTraits.sample(populationSeed: seed, userIndex: $0, dayRange: full.dayRange) }
            }
            let women = traits.filter { $0.menstrual != nil }
            return (
                Double(women.count) / Double(traits.count),
                Double(women.filter { $0.reproductive?.kind == .hormonalContraception }.count) / Double(women.count)
            )
        }
        let tuning = shares(full.populationSeeds)
        let heldOut = shares(holdout.populationSeeds)
        #expect(abs(tuning.female - heldOut.female) < 0.15 && abs(tuning.hormonal - heldOut.hormonal) < 0.15)
    }

    @Test("smoke 预设含一名激素避孕用户与一名晚登记用户（缩小版能覆盖到）")
    func smokeCoversPhaseSevenCycles() {
        let smoke = ReplayConfiguration.smoke
        let users = smoke.populationSeeds.flatMap { seed in
            (0..<smoke.usersPerSeed).map {
                SyntheticUser.generate(populationSeed: seed, userIndex: $0, dayRange: smoke.dayRange, population: smoke.population)
            }
        }
        #expect(users.contains { $0.traits.recordStatus == .femaleHormonal })
        #expect(users.contains { user in
            user.traits.menstrual?.isTracked == true
                && user.cycles.contains { ($0.logDelayDays ?? 0) >= 1 && $0.start >= 0 && $0.start < user.nights.count }
        })
        #expect(users.contains { $0.traits.recordStatus == .male })
    }

    @Test("新组件并行与串行逐位相同（阶段 7 人群：SRI 通道、V 表的格与 LUTEAL 标签都有内容）")
    func phaseSevenComponentsAreDeterministic() async {
        let configuration = ReplayConfiguration(
            populationSeeds: [20_260_923, 20_260_926], usersPerSeed: 2, dayRange: 160...170, calibrationSimulations: 100,
            scenarios: [.null, .acute]
        )
        let parallel = await ReplayLab.run(configuration)
        let sequential = ReplayLab.runSequentially(configuration)
        #expect(parallel == sequential)
        #expect(sequential.sri.users.count == 4 && sequential.sri.users.allSatisfy { !$0.isEmpty })
        #expect(!sequential.cyclePhases.cells.isEmpty)
        #expect(sequential.cyclePhases.cusumDays == sequential.nullTally().cusumDays)
        let report = ReplayReport.markdown(sequential, command: "test")
        #expect(report.contains("### 16.U. SRI 通道") && report.contains("### 16.V. 月经周期"))
    }
}
