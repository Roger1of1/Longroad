import Foundation
import ModelEngine
import Testing
import TestSupport
import VitalsCore
@testable import EngineReplayLab

/// 阶段 7 Task 17 的 AC 表（执行口径见计划 T17、裁定 R-P7-H9）：三个候选各让引擎整段重跑、五个慢变化的同方向检出、空跑预算、选格与采纳。
@Suite("长期层推断的 AC 表（计划 Task 17）")
struct LongTermInferenceGridTests {

    private static let seed: UInt64 = 20_260_923

    @Test("缩小版：三个候选都有数；C0 的发现不带 method、C1 / C2 的带；五个效应都有分母；第 32 节的 AC / AC2 都出")
    func smallRun() async throws {
        var configuration = ReplayConfiguration(
            populationSeeds: [Self.seed], usersPerSeed: SlowTests.scale(quick: 2, full: 4), dayRange: 700...720,
            calibrationSimulations: 100, scenarios: LongTermInferenceGrid.scenarios
        )
        configuration.levelFreezeCaps = []
        let result = await LongTermInferenceGrid.run(configuration)
        #expect(Set(result.tallies.keys) == Set(LongTermInferenceSettings.candidates))
        for (settings, counts) in result.tallies {
            #expect(counts.nullLongTermDays > 0 && counts.noiseLongTermDays > 0, "\(settings.label)")
            for target in LongTermInferenceCounts.targets {
                #expect((counts.detections[target.kind]?.total ?? 0) > 0, "\(settings.label) \(target.kind)")
            }
            if !settings.yearOverYear { #expect(counts.nullYearOverYear == 0) }
        }
        // 同一用户、同一场景：C0 的轨迹与生产引擎一致（推断只换长期层，红色逐夜相同）。
        let current = try #require(result.tallies[.production])
        for counts in result.tallies.values {
            #expect(counts.nullRedEvents == current.nullRedEvents && counts.nullCusumDays == current.nullCusumDays)
        }
        let user = SyntheticUser.generate(populationSeed: Self.seed, userIndex: 0, dayRange: 700...720, population: .phase7)
        var memo = CalibrationMemo()
        let trace = UserReplay.run(
            user: user, scenario: .restingHeartRateRise, effects: EffectSchedule.effects(for: .restingHeartRateRise, user: user),
            calibrationSimulations: 100, memo: &memo, longTermInference: LongTermInferenceSettings(method: .hacOLS)
        )
        #expect(trace.days.flatMap(\.longTermFindings).allSatisfy { $0.method == .hacOLS })
        let report = ReplayReport.longTermInferenceMarkdown(result, command: "test", section: .p7LongTermInference)
        #expect(report.contains("### 32.AC. ") && report.contains("### 32.AC2. "))
        #expect(report.contains("预注册于计划 T17（R-P7-H9），未改动"))
        let holdout = ReplayReport.longTermInferenceMarkdown(
            result, command: "test", section: .p7LongTermInferenceHoldout, selectedOnTuning: LongTermInferenceSettings.candidates[1]
        )
        #expect(holdout.contains("### 32h.AC2. "))
    }

    /// 一组计数：长期层激活 365.25 天（发现数就是每人年）；五个效应各 100 个、检出 `detected[i]`。
    private func counts(
        detected: [Int], longTerm: Int = 1, noise: Double = 0.02, pushes: Double = 5.0, yearOverYear: Int = 0
    ) -> LongTermInferenceCounts {
        var counts = LongTermInferenceCounts()
        counts.nullLongTermDays = 36_525
        counts.nullFindings = longTerm * 100
        counts.nullYearOverYear = yearOverYear
        counts.noiseLongTermDays = 36_525
        counts.noiseHRVFindings = Int((noise * 100).rounded())
        counts.nullCusumDays = 36_525
        counts.nullRedEvents = Int((pushes * 100).rounded())
        counts.nullBehaviorDays = 36_525
        counts.nullFindingWeeks = 0
        counts.nullFindingWeeksWithYearOverYear = 0
        for (index, target) in LongTermInferenceCounts.targets.enumerated() {
            counts.detections[target.kind] = DetectionTally(total: 100, detected: detected[index], delays: [], backgroundHits: 0)
        }
        return counts
    }

    @Test("选格：四条约束各挡一格；并列（< 0.5 个百分点）取改动更少的；C0 不可行时照样当对照；没有可行的候选保留 C0；防变哑与采纳")
    func selection() {
        let c0 = LongTermInferenceSettings.production
        let c1 = LongTermInferenceSettings.candidates[1]
        let c2 = LongTermInferenceSettings.candidates[2]
        // C1 平均 70%，C2 72%：选 C2。
        var tallies = [c0: counts(detected: [60, 60, 60, 60, 60]), c1: counts(detected: [70, 70, 70, 70, 70]), c2: counts(detected: [72, 72, 72, 72, 72])]
        #expect(LongTermInferenceSelection.select(tallies) == c2)
        // C2 与 C1 差 0.4 个百分点：并列取 C1。
        tallies[c2] = counts(detected: [70, 70, 70, 70, 72])
        #expect(LongTermInferenceSelection.select(tallies) == c1)
        // C1 的空跑长期发现多于 C0 → (i) 不过；C2 只有噪声的 ln rMSSD 超 0.05 → (ii) 不过 → 保留 C0。
        tallies[c1] = counts(detected: [70, 70, 70, 70, 70], longTerm: 2)
        tallies[c2] = counts(detected: [72, 72, 72, 72, 72], noise: 0.08)
        #expect(LongTermInferenceSelection.select(tallies) == c0)
        // C0 自己超 (ii)（第 16.R 表的 0.10）：不可行、只作对照；C1 过 → 选 C1。
        tallies[c0] = counts(detected: [60, 60, 60, 60, 60], noise: 0.10)
        tallies[c1] = counts(detected: [70, 70, 70, 70, 70])
        #expect(LongTermInferenceSelection.select(tallies) == c1)
        // 推送超 6.0 → (iv) 不过。
        let constraints = LongTermInferenceSelection.constraints(counts(detected: [70, 70, 70, 70, 70], pushes: 6.5), current: tallies[c0]!)
        #expect(constraints[.pushes] == false && constraints[.nullNotAboveCurrent] == true)
        // 防变哑：比 C0 低 5 个百分点以上。
        #expect(LongTermInferenceSelection.isMuted(counts(detected: [54, 54, 54, 54, 54]), current: counts(detected: [60, 60, 60, 60, 60])))
        #expect(!LongTermInferenceSelection.isMuted(counts(detected: [56, 56, 56, 56, 56]), current: counts(detected: [60, 60, 60, 60, 60])))
        // 采纳：调参选中 C1，留出上 C1 也可行 → 采纳；留出上 C1 推送超了 → 不采纳。
        let tuning = [c0: counts(detected: [60, 60, 60, 60, 60]), c1: counts(detected: [70, 70, 70, 70, 70])]
        #expect(LongTermInferenceSelection.adopted(tuning: tuning, holdout: tuning) == c1)
        let failing = [c0: counts(detected: [60, 60, 60, 60, 60]), c1: counts(detected: [70, 70, 70, 70, 70], pushes: 6.5)]
        #expect(LongTermInferenceSelection.adopted(tuning: tuning, holdout: failing) == nil)
        // 同比：两组都 ≤ 0.3 且含同比的长期 ≤ 2 才进周报。
        #expect(LongTermInferenceSelection.yearOverYearIntoDigest([counts(detected: [70, 70, 70, 70, 70], yearOverYear: 20)]))
        #expect(!LongTermInferenceSelection.yearOverYearIntoDigest([counts(detected: [70, 70, 70, 70, 70], yearOverYear: 40)]))
    }
}
