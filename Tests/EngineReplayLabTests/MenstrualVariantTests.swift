import Foundation
import Ingestion
import ModelEngine
import Testing
import VitalsCore
@testable import EngineReplayLab

/// 阶段 7 Task 12 的实验室部分：V 表网格的格与选择、实验室的锚点续跑 = 全量、生产 = 采纳处理。
@Suite("月经处理：实验室网格与锚点续跑（阶段 7 Task 12）")
struct MenstrualVariantTests {

    private static let seed: UInt64 = 20_260_923
    private static let simulations = 200

    /// 一位有经期记录、晚登记过的自然周期女性（阶段 7 人群）。
    private static let trackedUser: SyntheticUser? = (0..<40).lazy.map {
        SyntheticUser.generate(populationSeed: seed, userIndex: $0, dayRange: 420...420)
    }.first { user in
        user.traits.reproductive?.kind == .natural && user.traits.menstrual?.isTracked == true
            && user.cycles.contains { ($0.logDelayDays ?? 0) > 0 }
    }

    @Test("V 表网格：现行对照一格 + 四种处理各一格（新相位、生殖区间没读到）+ Q2 假设四格；改动数与平局次序按裁定 R-P7-M8")
    func gridCells() {
        #expect(MenstrualVariant.control.tuning == .legacy)
        #expect(MenstrualVariant.candidates.map(\.tuning.handling) == MenstrualHandling.allCases)
        #expect(MenstrualVariant.candidates.allSatisfy { $0.tuning.phaseRule == .anchoredCycle && $0.statusSource == .notRead })
        #expect(MenstrualVariant.approvedWhatIf.allSatisfy { $0.statusSource == .labTruth })
        #expect(MenstrualVariant.candidates.map(\.changeCount) == [0, 1, 2, 1])
        let all: [MenstrualVariant] = [MenstrualVariant.control] + MenstrualVariant.candidates + MenstrualVariant.approvedWhatIf
        let ids: Set<String> = Set(all.map(\.id))
        #expect(ids.count == 9)
    }

    @Test("选择：只在可行格里取有记录女性检出最高的；0.5 个百分点内并列取改动更少的；激素避孕组打了 LUTEAL 就不可行")
    func selectionRules() {
        func tally(trackedDetected: Int, hormonalLabeled: Int, red: Int = 2) -> MenstrualVariantTally {
            var tally = MenstrualVariantTally()
            tally.null.cusumDays = 3_653
            tally.null.redEvents = red * 10
            tally.null.behaviorDays = 3_653
            tally.null.longTermDays = 3_653
            tally.infections = DetectionTally(total: 100, detected: 70, delays: Array(repeating: 1, count: 70), backgroundHits: 0)
            var male = CyclePhaseCounts()
            male.cusumDays = 3_653
            male.redEvents = 30
            var tracked = CyclePhaseCounts()
            tracked.cusumDays = 3_653
            tracked.redEvents = 20
            tracked.infections = 1_000
            tracked.infectionsDetected = trackedDetected
            tally.cyclePhases.cells[CyclePhaseCell(status: .male, phase: .unknown)] = male
            tally.cyclePhases.cells[CyclePhaseCell(status: .femaleTracked, phase: .luteal)] = tracked
            tally.cyclePhases.lutealLabels[.femaleHormonal] = LutealLabelAccuracy(labeled: hormonalLabeled, trueLuteal: 0, truePositive: 0)
            return tally
        }
        let control = tally(trackedDetected: 600, hormonalLabeled: 100)
        let cells = zip(MenstrualVariant.candidates, [700, 703, 720, 690]).map { variant, detected in
            (variant: variant, tally: tally(trackedDetected: detected, hormonalLabeled: 0))
        }
        // M3 最高（72.0%）且可行 → M3。
        #expect(MenstrualVariantSelection.select(cells, control: control)?.id == "M3")
        // M3 在激素避孕组打了 LUTEAL → 不可行；M1（70.0%）与 M2（70.3%）并列 → 改动更少的 M1。
        var withLabels = cells
        withLabels[2] = (variant: cells[2].variant, tally: tally(trackedDetected: 720, hormonalLabeled: 50))
        #expect(MenstrualVariantSelection.select(withLabels, control: control)?.id == "M1")
        // 全都打了 LUTEAL → 没有可行格；去掉精确率一条的审查材料照样能选。
        let allLabelled = cells.map { (variant: $0.variant, tally: tally(trackedDetected: 700, hormonalLabeled: 10)) }
        #expect(MenstrualVariantSelection.select(allLabelled, control: control) == nil)
        #expect(MenstrualVariantSelection.select(allLabelled, control: control, ignoring: [.hormonalLutealPrecision])?.id == "M1")
    }

    @Test("实验室的锚点续跑 = 全量：锚定规则下逐日锚点（晚登记让模型事后变化）跑完之后的快照，等于用最后的行与最后的模型整段重放；锚点确实变过")
    func labResumeMatchesFullReplay() throws {
        let user = try #require(Self.trackedUser)
        var memo = CalibrationMemo()
        let tuning = MenstrualTuning(phaseRule: .anchoredCycle, handling: .offsetNoR0)
        let trace = UserReplay.run(
            user: user, scenario: .null, effects: [], calibrationSimulations: Self.simulations, memo: &memo, menstrual: tuning
        )
        #expect(trace.anchorChanges > 3)
        let lastNight = try #require(trace.days.last?.night)
        let finalModel = user.anchorSchedule.cycleModel(night: lastNight, nights: user.nights, reproductiveStatus: .unavailable)
        let profile = user.profile
        let seed = ReplaySeed.derive(population: user.traits.populationSeed, user: user.traits.userIndex, stream: .engine)
        let full = EngineRunner.replay(
            rows: trace.rows, profile: profile, seed: seed, calibrationSimulations: Self.simulations, cycle: finalModel,
            menstrual: tuning
        )
        // 最后一天的输出：实验室的实时输出（续跑后的状态推进当天）= 整段重放的最后一天。
        let last = try #require(trace.days.last)
        let reference = try #require(full.outputs.last)
        #expect(last.cusumStatistic == reference.cusumStatistic)
        #expect(last.labels == reference.labels)
        #expect(last.rhrLevel == reference.features[.sleepRHR]?.level)
        #expect(last.lnRMSSDZ == reference.baselineZ[.lnRMSSD])
    }

    @Test("生产 = 采纳处理（smoke）：不传月经处理的回放与显式传 `MenstrualTuning.production` 的逐夜相同")
    func productionMatchesAdoptedHandling() throws {
        let user = try #require(Self.trackedUser)
        var memoA = CalibrationMemo()
        var memoB = CalibrationMemo()
        let implicit = UserReplay.run(user: user, scenario: .null, effects: [], calibrationSimulations: Self.simulations, memo: &memoA)
        let explicit = UserReplay.run(
            user: user, scenario: .null, effects: [], calibrationSimulations: Self.simulations, memo: &memoB,
            menstrual: .production
        )
        #expect(implicit == explicit)
    }
}
