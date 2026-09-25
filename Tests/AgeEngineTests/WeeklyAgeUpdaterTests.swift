import Foundation
import Testing
import ModelEngine
@testable import AgeEngine

/// 周更器：中心 / 区间 / 贡献齐全，校准中不推进滞后，解除后首次立即显示，之后走滞后规则。
@Suite("WeeklyAgeUpdater")
struct WeeklyAgeUpdaterTests {

    @Test("周更给出中心、区间、贡献与显示整数；滞后状态被推进")
    func updateProducesEstimateAndAdvancesLag() {
        var lag = DisplayLagState()
        let estimate = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), gateIsCalibrating: false, weekIndex: 2934)
        #expect(isApproximatelyEqual(estimate.delta, BaselineAgeCalculator.center(makeTypicalInputs()), tolerance: 0))
        #expect(estimate.interval == AgeIntervalPropagator.interval(makeTypicalInputs()))
        #expect(estimate.displayedDelta == -3)
        #expect(!estimate.isCalibrating)
        #expect(estimate.weekIndex == 2934)
        #expect(estimate.contributions.map(\.metric) == AgeMetric.allCases)
        #expect(estimate.contributions.allSatisfy { !$0.isGreyed })
        #expect(lag.displayedDelta == -3)
        #expect(lag.lastRounded == -3)
        #expect(lag.weekIndex == 2934)
        #expect(lag.levelsAtLastChange == [.vo2Max: 55, .sleepRHR: 52, .sleepRegularity: 88, .walkingSpeed: 1.4, .systolicBP: 112])
    }

    @Test("校准中：displayedDelta 为 nil 且不推进滞后状态；解除后首次周更立即显示")
    func calibratingDoesNotAdvanceLag() {
        var lag = DisplayLagState()
        let calibrating = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), gateIsCalibrating: true, weekIndex: 1)
        #expect(calibrating.isCalibrating)
        #expect(calibrating.displayedDelta == nil)
        #expect(lag == DisplayLagState(), "校准中不动滞后状态")
        #expect(isApproximatelyEqual(calibrating.delta, -3.10943, tolerance: 1e-3), "中心与区间照算，只是不显示（AgeEngine 3.4.0）")
        #expect(calibrating.interval.halfWidth > 2)

        // 解除：首次显示不等待
        let released = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), gateIsCalibrating: false, weekIndex: 2)
        #expect(released.displayedDelta == -3)
        #expect(lag.displayedDelta == -3)
    }

    @Test("解除是一次性的：已显示过的用户窗内计数跌破门槛（门又判校准中）仍不回校准中，滞后照常推进")
    func exitedUserStaysReleasedWhenGateDrops() {
        var lag = DisplayLagState()
        let first = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), gateIsCalibrating: false, weekIndex: 10)
        #expect(!first.isCalibrating)
        #expect(first.displayedDelta == -3)

        // 摘表两周、冬季 VO2 估计稀少……门按本周计数又判校准中；锁存为已解除，显示照出、状态照推进。
        let dropped = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), gateIsCalibrating: true, weekIndex: 11)
        #expect(!dropped.isCalibrating)
        #expect(dropped.displayedDelta == -3)
        #expect(lag.weekIndex == 11, "滞后状态照常推进")

        // 锁存之后的滞后规则不变：中心漂过 −3.5 一次不改、两次改。
        var drifted = makeTypicalInputs().metrics
        drifted[.systolicBP] = MetricObservation(value: 107.5, posteriorSD: 5.0)
        let driftedInputs = AgeInputs(profile: makeProfile(), metrics: drifted, vo2MaxCalibrationOffset: 0)
        #expect(WeeklyAgeUpdater.update(&lag, inputs: driftedInputs, gateIsCalibrating: true, weekIndex: 12).displayedDelta == -3)
        #expect(WeeklyAgeUpdater.update(&lag, inputs: driftedInputs, gateIsCalibrating: true, weekIndex: 13).displayedDelta == -4)

        // 从没显示过（`_ageLag` 为空或解不开）的状态照旧按门冻结。
        var fresh = DisplayLagState()
        let stillCalibrating = WeeklyAgeUpdater.update(&fresh, inputs: makeTypicalInputs(), gateIsCalibrating: true, weekIndex: 11)
        #expect(stillCalibrating.isCalibrating)
        #expect(fresh == DisplayLagState())
    }

    @Test("连续周更走滞后规则：中心从 −3.11 漂到 −3.53 一次不改，两次改")
    func consecutiveUpdatesFollowLag() {
        var lag = DisplayLagState()
        _ = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), gateIsCalibrating: false, weekIndex: 1)
        // 把 SBP 112 → 107.5（变化 4.5 < MDC95 5）让中心跨过 −3.5：−3.10943 − 4.5 × 0.5 × 0.186929 = −3.53002
        let drifted = AgeInputs(
            profile: makeProfile(),
            metrics: [
                .vo2Max: MetricObservation(value: 55, posteriorSD: 2.0),
                .sleepRHR: MetricObservation(value: 52, posteriorSD: 1.5),
                .sleepRegularity: MetricObservation(value: 88, posteriorSD: 3.0),
                .walkingSpeed: MetricObservation(value: 1.4, posteriorSD: 0.05),
                .systolicBP: MetricObservation(value: 107.5, posteriorSD: 5.0),
            ],
            vo2MaxCalibrationOffset: 0
        )
        let second = WeeklyAgeUpdater.update(&lag, inputs: drifted, gateIsCalibrating: false, weekIndex: 2)
        #expect(second.delta < -3.5)
        #expect(second.displayedDelta == -3, "单次越过 x.5 不改")
        let third = WeeklyAgeUpdater.update(&lag, inputs: drifted, gateIsCalibrating: false, weekIndex: 3)
        #expect(third.displayedDelta == -4, "连续两次同侧改")
    }

    @Test("levels 取字典里每个观测的原值（含 stale），缺失不出现")
    func levelsFromInputs() {
        let inputs = AgeInputs(
            profile: makeProfile(),
            metrics: [.vo2Max: observation(41, isStale: true), .systolicBP: observation(130)]
        )
        #expect(WeeklyAgeUpdater.levels(from: inputs) == [.vo2Max: 41, .systolicBP: 130])
    }
}
