@testable import AgeEngine
import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// 年龄输入与「校准中」的特征（阶段 4 收口遗留项；控制者裁定 R4-C-5）：`AgeInputsBuilder` 不读 `DailyEngineOutput.recalibratingFeatures`，
/// 照用重新初始化之后的 DLM 水平与水平可信区间。钉住这一裁定成立的两条前提：
/// 1. 重新初始化只可能发生在滤波器的第一周（其后总有一份至少 7 天前的健康状态可回退，`FeatureStateGuard`）——此时睡眠 RHR 与
///    ln rMSSD 还没进过一个观测（协变量的 z 化要 14 夜，之前不入滤波），重新初始化等于把冷启动的先验晚几天起步；
/// 2. 年龄最早在第 28 天才可能解除「校准中」（SRI 要 4 个有效周）。从那天起到「校准中」结束（第 60 天），重新起步的滤波器与从没坏过的
///    同一个滤波器在年龄的分辨率上分不开：睡眠 RHR 水平差不到 0.1 bpm、后验 SD 相差不到 5%，年龄中心与区间的差都不到 0.01 岁；
///    ln rMSSD 水平差不到 0.03 ln，状态项的差不到 0.02 岁。
///    Since AgeEngine 3.7.1 (25 December 2026) an early number is shown before that, from the seventh scored night. The premise holds for
///    it too: until the trend has taken in a week of nights the body age reads the nights' own mean, which no restart touches, and
///    from then on the two trends are as close as from the 28th day (`earlyNumberDoesNotSeeTheRestart`).
/// 注意这不是「只宽不窄」：没有观测的头两周，重新起步的先验少折扣几天，后验 SD 反而窄约 10%（两边都在 60 bpm 量级、年龄还在
/// 「校准中」）；有观测之后两边的 SD 互有高低（±1–4%）。
@Suite("年龄输入：重新初始化后「校准中」的特征在年龄的分辨率上与没坏的滤波器相同（R4-C-5）")
struct AgeRecalibrationRulingTests {

    private let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_924
    /// 校准的蒙特卡洛次数只影响 CUSUM 阈值（不碰 DLM）；取小以免慢。
    private let simulations = 200
    /// 年龄最早可能解除「校准中」的行：SRI 要 4 个 7 天窗（`AgeParameters.Display.CalibrationExit.sriValidWeeks`）。
    private let earliestAgeDisplay = AgeParameters.Display.CalibrationExit.sriValidWeeks * 7

    /// 第 `corruptAt` 天起 `key` 的 DLM 均值是 NaN：R-2-2 连续 3 天拒绝后兜底（规格 12，ModelEngine 2.9.0）。返回全部逐日输出。
    private func corruptedOutputs(_ rows: [FeatureRow], key: FeatureKey, corruptAt: Int) -> [DailyEngineOutput] {
        let head = EngineRunner.replay(
            rows: Array(rows[0..<corruptAt]), profile: profile, seed: seed, calibrationSimulations: simulations
        )
        var snapshot = head.snapshot
        snapshot.filters[key]?.dlm.mean[0] = .nan
        var outputs = head.outputs
        for t in corruptAt..<rows.count {
            outputs.append(EngineRunner.advance(&snapshot, rows: rows, at: t))
        }
        return outputs
    }

    @Test("前提 1：重新初始化只发生在第一周——第 3 天坏的第 5 天重新初始化、第 5–60 天「校准中」；第 5 天起坏的已有第 0 天的状态可回退，不进「校准中」")
    func reinitializationOnlyInFirstWeek() throws {
        let rows = SyntheticHistory.rows(SyntheticHistory.days(70, seed: 4_711))
        let early = corruptedOutputs(rows, key: .sleepRHR, corruptAt: 3)
        #expect(early[5].degradations.contains { $0.key == "sleepRHR.reinitialized" })
        #expect(early.indices.filter { early[$0].recalibratingFeatures?.contains(.sleepRHR) == true } == Array(5...60))
        for corruptAt in [5, 9, 30] {
            let later = corruptedOutputs(rows, key: .sleepRHR, corruptAt: corruptAt)
            #expect(later[corruptAt + 2].degradations.contains { $0.key == "sleepRHR.restored" }, "第 \(corruptAt) 天坏")
            #expect(later.allSatisfy { $0.recalibratingFeatures == nil }, "第 \(corruptAt) 天坏")
        }
    }

    @Test(
        "Premise 2 before the 28th day (AgeEngine 3.7.1): from the seventh night on the restarted filter gives an early number the same heart rate",
        arguments: [UInt64(4_711), 17, 99]
    )
    func earlyNumberDoesNotSeeTheRestart(dataSeed: UInt64) throws {
        let rows = SyntheticHistory.rows(SyntheticHistory.days(40, seed: dataSeed))
        let clean = EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations).outputs
        let broken = corruptedOutputs(rows, key: .sleepRHR, corruptAt: 3)
        #expect(broken[5].degradations.contains { $0.key == "sleepRHR.reinitialized" })
        var fromTheNights = 0
        var fromTheTrend = 0
        for t in 0..<earliestAgeDisplay {
            let nights = Array(rows[0...t])
            let now = rows[t].cycleStart.addingTimeInterval(12 * 3_600)
            let readings: [MetricObservation?] = [clean, broken].map {
                AgeInputsBuilder.sleepRHRObservation(outputs: Array($0[0...t]), nights: nights, now: now)
            }
            guard let healthy = readings[0], let restarted = readings[1] else {
                #expect(readings == [nil, nil], "day \(t)")
                continue
            }
            guard AgeInputsBuilder.hasSettledTrend(.sleepRHR, outputs: Array(clean[0...t])) else {
                #expect(restarted == healthy, "day \(t): the nights' mean")
                fromTheNights += 1
                continue
            }
            #expect(abs(restarted.value - healthy.value) < 0.1, "day \(t), bpm")
            #expect(abs(restarted.posteriorSD / healthy.posteriorSD - 1) < 0.05, "day \(t), SD")
            fromTheTrend += 1
        }
        #expect(fromTheNights >= 7 && fromTheTrend >= 3, "both kinds of days are there")
    }

    @Test(
        "前提 2：睡眠 RHR 第 5 天重新初始化，从年龄最早能显示的第 28 天到「校准中」结束的第 60 天，年龄输入与没坏的滤波器相差不到年龄的分辨率",
        arguments: [UInt64(4_711), 17, 99]
    )
    func recalibratingSleepRHRMatchesHealthyAtAgeResolution(dataSeed: UInt64) throws {
        let rows = SyntheticHistory.rows(SyntheticHistory.days(70, seed: dataSeed))
        let clean = EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations).outputs
        let broken = corruptedOutputs(rows, key: .sleepRHR, corruptAt: 3)
        func ageInputs(_ observation: MetricObservation) -> AgeInputs {
            AgeInputs(
                profile: profile, metrics: [.sleepRHR: observation], vo2MaxCalibrationOffset: nil,
                sleepRHRReferenceOverride: nil
            )
        }
        for t in earliestAgeDisplay...60 {
            #expect(broken[t].recalibratingFeatures == [.sleepRHR])
            let healthy = try #require(AgeInputsBuilder.levelObservation(.sleepRHR, outputs: Array(clean[0...t])))
            let restarted = try #require(AgeInputsBuilder.levelObservation(.sleepRHR, outputs: Array(broken[0...t])))
            #expect(abs(restarted.value - healthy.value) < 0.1, "第 \(t) 天水平差（bpm）")
            #expect(abs(restarted.posteriorSD / healthy.posteriorSD - 1) < 0.05, "第 \(t) 天后验 SD")
            let lhs = ageInputs(restarted)
            let rhs = ageInputs(healthy)
            #expect(abs(BaselineAgeCalculator.center(lhs) - BaselineAgeCalculator.center(rhs)) < 0.01, "第 \(t) 天年龄中心（岁）")
            let restartedInterval = AgeIntervalPropagator.interval(lhs)
            let healthyInterval = AgeIntervalPropagator.interval(rhs)
            #expect(abs(restartedInterval.lower - healthyInterval.lower) < 0.01, "第 \(t) 天区间下端（岁）")
            #expect(abs(restartedInterval.upper - healthyInterval.upper) < 0.01, "第 \(t) 天区间上端（岁）")
        }
    }

    @Test(
        "前提 2（状态项）：ln rMSSD 第 5 天重新初始化，第 28–60 天水平差不到 0.03 ln（单夜 MDC95 0.23 的八分之一），状态项年数之差不到 0.02 岁",
        arguments: [UInt64(4_711), 17, 99]
    )
    func recalibratingLnRMSSDMatchesHealthyAtAgeResolution(dataSeed: UInt64) throws {
        let rows = SyntheticHistory.rows(SyntheticHistory.days(70, seed: dataSeed))
        let clean = EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations).outputs
        let broken = corruptedOutputs(rows, key: .lnRMSSD, corruptAt: 3)
        #expect(broken[5].degradations.contains { $0.key == "lnRMSSD.reinitialized" })
        for t in earliestAgeDisplay...60 {
            #expect(broken[t].recalibratingFeatures == [.lnRMSSD])
            let healthy = try #require(clean[t].features[.lnRMSSD], "第 \(t) 天")
            let restarted = try #require(broken[t].features[.lnRMSSD], "第 \(t) 天")
            #expect(abs(restarted.level - healthy.level) < 0.03, "第 \(t) 天水平差（ln）")
            let years = StatusItem.adjustmentYears(output: broken[t], row: rows[t], intraCorrelation: 0.5)
            let reference = StatusItem.adjustmentYears(output: clean[t], row: rows[t], intraCorrelation: 0.5)
            #expect(abs(years - reference) < 0.02, "第 \(t) 天状态项（岁）")
        }
    }
}
