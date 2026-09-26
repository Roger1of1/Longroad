import Foundation
import ModelEngine
import Testing
import TestSupport
import VitalsCore
@testable import EngineReplayLab

/// AE 表（阶段 7 Task 10）：预注册网格的形状、选择规则、实验室按变体整段重跑、「现行」行与生产引擎的现行值相同。
@Suite("A3 预注册网格（AE 表，阶段 7 Task 10）")
struct AcuteVariantTests {

    // MARK: - 网格的形状

    @Test("AE 表三阶段的行数与预注册网格一致：18 / 6 / 8；阶段 2、3 各有一格就是上一阶段的赢家")
    func gridShape() {
        let stage1 = AcuteVariant.stage1()
        #expect(stage1.count == 18)
        #expect(Set(stage1.map(\.tuning)).count == 18)
        #expect(stage1.map(\.id) == (1...18).map { $0 < 10 ? "1-0\($0)" : "1-\($0)" })
        // 男性皮温 0.2 与 ln rMSSD 0.05 两个下限固定；其余部件都是现行。
        #expect(stage1.allSatisfy { $0.tuning.floors.skinTempMale == 0.2 && $0.tuning.floors.lnRMSSD == 0.05 })
        #expect(stage1.allSatisfy {
            $0.tuning.phi == .splicedYuleWalkerZeroFallback && $0.tuning.calibration == .unitVarianceAR1
                && !$0.tuning.feedUnconfirmedR1 && $0.tuning.sleepWorsened == .fixedDeltas && $0.tuning.gate == .current
        })
        #expect(Set(stage1.map(\.tuning.scale)) == [.mad15, AcuteTuning.qnCleanScale])
        let winner1 = stage1[13].tuning
        let stage2 = AcuteVariant.stage2(winner: winner1)
        #expect(stage2.count == 6)
        #expect(stage2.first?.tuning == winner1)
        #expect(stage2.allSatisfy { $0.tuning.scale == winner1.scale && $0.tuning.floors == winner1.floors })
        let winner2 = stage2[4].tuning
        let stage3 = AcuteVariant.stage3(winner: winner2)
        #expect(stage3.count == 8)
        #expect(stage3.first?.tuning == winner2)
        #expect(Set(stage3.map(\.tuning)).count == 8)
    }

    // MARK: - 选择规则

    private func tally(red: Double, weeks: Double = 2, detected: Int, total: Int = 100) -> AcuteVariantTally {
        var tally = AcuteVariantTally()
        tally.null.cusumDays = 36_525         // 100 激活人年
        tally.null.behaviorDays = 36_525
        tally.null.redEvents = Int((red * 100).rounded())
        tally.null.findingWeeks = Int((weeks * 100).rounded())
        tally.infections = DetectionTally(total: total, detected: detected, delays: Array(repeating: 2, count: detected), backgroundHits: 0)
        return tally
    }

    @Test("选择：超红色或推送预算的格不选；并列（< 0.5 个百分点）取改动更少的；没有可行格 → nil")
    func selectionRules() throws {
        let cells = AcuteVariant.stage1()
        // 1-01（MAD15、无 RHR/RR 下限：改动 2）、1-05（MAD15、RHR 1.0、RR 0.3：改动 4）、1-18（Qn、1.5、0.5：改动 5）。
        let candidates: [(variant: AcuteVariant, tally: AcuteVariantTally)] = [
            (cells[0], tally(red: 2.9, detected: 66)),
            (cells[4], tally(red: 2.8, detected: 67)),     // 67.0 − 66.8 < 0.5 → 与 1-18 并列，改动更少
            (cells[17], tally(red: 2.7, detected: 67)),
            (cells[8], tally(red: 3.01, detected: 80)),    // 红色超预算
        ]
        #expect(AcuteVariantSelection.winner(candidates, legacyFindingWeekRate: 2.0) == cells[4])
        // 阶段 1、2 的推送用现行的误报周报：现行 3.5 / 人年时 2.9 + 3.5 > 6，全都不可行。
        #expect(AcuteVariantSelection.winner(candidates, legacyFindingWeekRate: 3.5) == nil)
        // 检出差 ≥ 0.5 个百分点就不并列：高者胜，哪怕改动更多。
        let separated: [(variant: AcuteVariant, tally: AcuteVariantTally)] = [
            (cells[0], tally(red: 2.9, detected: 660, total: 1_000)),
            (cells[17], tally(red: 2.9, detected: 665, total: 1_000)),
        ]
        #expect(AcuteVariantSelection.winner(separated, legacyFindingWeekRate: 2.0) == cells[17])
        let tiedJustBelow: [(variant: AcuteVariant, tally: AcuteVariantTally)] = [
            (cells[0], tally(red: 2.9, detected: 661, total: 1_000)),
            (cells[17], tally(red: 2.9, detected: 665, total: 1_000)),
        ]
        #expect(AcuteVariantSelection.winner(tiedJustBelow, legacyFindingWeekRate: 2.0) == cells[0])
        // 阶段 3 的推送用本格自己的误报周报。
        let stage3 = AcuteVariant.stage3(winner: .legacy)
        let own: [(variant: AcuteVariant, tally: AcuteVariantTally)] = [(stage3[0], tally(red: 2.9, weeks: 3.2, detected: 66))]
        #expect(AcuteVariantSelection.winner(own, legacyFindingWeekRate: 1.0) == nil)
    }

    // MARK: - 实验室按变体整段重跑

    @Test("实验室按变体整段重跑（不是离线重算）：UserReplay 的逐日红色 = 引擎按同一变体 replay 同一批行")
    func labRerunsEngine() throws {
        let configuration = ReplayConfiguration.smoke
        // 男性用户：没有锚点，逐日推进与一次全量 replay 同一批行。
        let user = try #require((0..<configuration.usersPerSeed).lazy.map {
            SyntheticUser.generate(
                populationSeed: configuration.populationSeeds[0], userIndex: $0, dayRange: 300...320, population: configuration.population
            )
        }.first { $0.traits.sex == .male })
        let tuning = AcuteTuning(
            scale: AcuteTuning.qnCleanScale, floors: AcuteTuning.Floors(sleepRHR: 1.5, respiratoryRate: 0.5),
            phi: AcuteTuning.adjacentPairPhi, calibration: .empiricalVarianceAR1, feedUnconfirmedR1: true,
            sleepWorsened: AcuteTuning.zBasedSleepWorsened, gate: AcuteTuning.skinNeedsRespiratoryGate
        )
        var memo = CalibrationMemo()
        let effects = EffectSchedule.effects(for: .acute, user: user)
        let trace = UserReplay.run(
            user: user, scenario: .acute, effects: effects, calibrationSimulations: 100, memo: &memo, tuning: tuning
        )
        let seed = ReplaySeed.derive(population: user.traits.populationSeed, user: user.traits.userIndex, stream: .engine)
        let replayed = EngineRunner.replay(
            rows: trace.rows, profile: user.profile, seed: seed, calibrationSimulations: 100, tuning: tuning
        )
        #expect(trace.days.map(\.cusumIsRed) == replayed.outputs.map(\.cusumIsRed))
        #expect(trace.days.map(\.isYellow) == replayed.outputs.map(\.acuteIsYellow))
        #expect(trace.days.map(\.cusumStatistic) == replayed.outputs.map(\.cusumStatistic))
        // 同一用户的生产引擎（现行）轨迹不同：变体确实进了引擎。
        let production = UserReplay.run(
            user: user, scenario: .acute, effects: effects, calibrationSimulations: 100, memo: &memo
        )
        #expect(production.days.map(\.cusumStatistic) != trace.days.map(\.cusumStatistic))
    }

    // MARK: - 「现行」行 = 生产引擎的现行值

    /// 一个种子 × 2 人 × 约 5 个月，校准 100 条；只跑空跑与急性注入。
    private static let quick: ReplayConfiguration = {
        var configuration = ReplayConfiguration(
            populationSeeds: [20_260_923], usersPerSeed: 2, dayRange: 150...160, calibrationSimulations: 100,
            scenarios: AcuteVariantGrid.scenarios
        )
        configuration.population = .phase7
        return configuration
    }()

    @Test("AE 表的计数与生产回放同口径、「现行」行 = .legacy 的整段重跑；网格按阶段推进、留出种子跑同一批格")
    func legacyRowMatchesProductionAndGridProgresses() async throws {
        var holdout = Self.quick
        holdout.populationSeeds = [20_260_926]
        let grid = await AcuteVariantGrid.run(tuning: Self.quick, holdout: holdout)
        // 实验室的计数口径：网格按生产设置跑出的一格与 `ReplayLab` 的生产回放逐项相同（2.13.0 起生产 = 4-01，不再是现行行）。
        let production = ReplayLab.runSequentially(Self.quick)
        let productionTally = try #require(await AcuteVariantGrid.evaluate(Self.quick, tunings: [.production], progress: nil)[.production])
        #expect(productionTally.null == production.nullTally())
        let infections = production.effectOutcomes.filter { $0.kind == .infection && $0.scenario == .acute }
        #expect(productionTally.infections.total == infections.count)
        #expect(productionTally.infections.detected == infections.filter(\.detected).count)
        let legacy = try #require(grid.tuning[.legacy])
        #expect(legacy == (await AcuteVariantGrid.evaluate(Self.quick, tunings: [.legacy], progress: nil))[.legacy])
        // 行数：现行 + 18，赢家存在才有下一阶段。
        var expected = 1 + 18
        if grid.winners[1] != nil { expected += 6 }
        if grid.winners[2] != nil { expected += 8 }
        #expect(grid.variants.count == expected)
        #expect(Set(grid.holdout.keys) == Set(grid.variants.map(\.tuning)))
        #expect(Set(grid.tuning.keys) == Set(grid.variants.map(\.tuning)))
        let markdown = ReplayReport.acuteVariantGrid(grid, command: "test")
        #expect(markdown.contains("### 20.B."))
        #expect(markdown.contains("| 1-18 |") || markdown.contains("| **1-18** |"))
    }

    @Test("实验室：生产 = 采纳变体 4-01（3-03 × h 1.00），逐夜对拍（Task 11）；V₀ 行是 .legacy")
    func productionIsAdoptedVariantInLab() throws {
        let adopted = AcuteVariant.round4()[0]
        #expect(AcuteTuning.production == adopted.tuning)
        #expect(AcuteVariant.legacy.tuning == .legacy)
        let user = SyntheticUser.generate(populationSeed: 20_260_923, userIndex: 1, dayRange: 150...160)
        var memo = CalibrationMemo()
        let effects = EffectSchedule.effects(for: .acute, user: user)
        let production = UserReplay.run(user: user, scenario: .acute, effects: effects, calibrationSimulations: 100, memo: &memo)
        let variant = UserReplay.run(
            user: user, scenario: .acute, effects: effects, calibrationSimulations: 100, memo: &memo, tuning: adopted.tuning
        )
        #expect(production == variant)
        #expect(production.days.map(\.cusumIsRed) == variant.days.map(\.cusumIsRed))
        #expect(production.days.map(\.isYellow) == variant.days.map(\.isYellow))
    }
}
