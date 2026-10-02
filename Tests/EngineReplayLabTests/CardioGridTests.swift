import Foundation
import ModelEngine
import Testing
import TestSupport
import VitalsCore
@testable import EngineReplayLab

/// 阶段 7 Task 18 的第 34 节（执行口径见计划 T18、裁定 R-P7-H11）：生产引擎上两个心肺通道的空跑发现、长期层合计与推送，判定进不进周报。
@Suite("心肺通道的 AD2 表（计划 Task 18）")
struct CardioGridTests {

    @Test("缩小版：实验室把两通道写进 Apple 日聚合、生产建行读到；空跑有长期层激活天；第 34 节 A / AD2 / AD3 都出")
    func smallRun() async throws {
        var configuration = ReplayConfiguration(
            populationSeeds: [20_260_923], usersPerSeed: SlowTests.scale(quick: 2, full: 4), dayRange: 400...420,
            calibrationSimulations: 100, scenarios: CardioGrid.scenarios
        )
        configuration.levelFreezeCaps = []
        configuration.population = .phase7
        let result = await CardioGrid.run(configuration)
        #expect(result.counts.cardio.users > 0 && result.counts.cardio.walkingDays > 0)
        #expect(result.counts.cardio.nullLongTermDays > 0)
        #expect(result.counts.longTerm.nullLongTermDays == result.counts.cardio.nullLongTermDays)
        let report = ReplayReport.cardioMarkdown(result, command: "test", section: .p7Cardio)
        #expect(report.contains("### 34.A. ") && report.contains("### 34.AD2. ") && report.contains("### 34.AD3. "))
        #expect(report.contains("预注册于计划 T18"))
        // 生产建行：同一用户的空跑行里有步行心率（热白天被剔除，不是全部）。
        let user = SyntheticUser.generate(populationSeed: 20_260_923, userIndex: 0, dayRange: 400...420, population: .phase7)
        var memo = CalibrationMemo()
        let trace = UserReplay.run(
            user: user, scenario: .null, effects: EffectSchedule.effects(for: .null, user: user), calibrationSimulations: 100, memo: &memo
        )
        #expect(trace.rows.contains { $0.walkingHeartRate != nil })
    }

    @Test("判定：三条各挡一次；通道各自判本通道一条，长期合计与推送两通道共用")
    func selection() {
        var counts = CardioCounts()
        counts.cardio.nullLongTermDays = 36_525
        counts.cardio.walkingNullFindings = 10      // 0.1 / 人年
        counts.cardio.recoveryNullFindings = 30     // 0.3 / 人年
        counts.longTerm.nullLongTermDays = 36_525
        counts.longTerm.nullFindings = 100          // 1.0 / 人年
        counts.longTerm.nullCusumDays = 36_525
        counts.longTerm.nullRedEvents = 250
        counts.longTerm.nullBehaviorDays = 36_525
        counts.longTerm.nullFindingWeeks = 200      // 推送 2.5 + 2.0 = 4.5
        #expect(CardioSelection.passes(counts, key: .walkingHeartRate))
        #expect(!CardioSelection.passes(counts, key: .heartRateRecovery))
        counts.longTerm.nullFindings = 250          // 长期合计 2.5 → 两个都不过
        #expect(!CardioSelection.passes(counts, key: .walkingHeartRate))
        counts.longTerm.nullFindings = 100
        counts.longTerm.nullFindingWeeks = 400      // 推送 2.5 + 4.0 = 6.5
        #expect(!CardioSelection.passes(counts, key: .walkingHeartRate))
    }
}
