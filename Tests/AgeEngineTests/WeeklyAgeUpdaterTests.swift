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
        let estimate = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), isCalibrating: false, weekIndex: 2934)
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
        let calibrating = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), isCalibrating: true, weekIndex: 1)
        #expect(calibrating.isCalibrating)
        #expect(calibrating.displayedDelta == nil)
        #expect(lag == DisplayLagState(), "校准中不动滞后状态")
        #expect(isApproximatelyEqual(calibrating.delta, -3.36247, tolerance: 1e-3), "中心与区间照算，只是不显示")
        #expect(calibrating.interval.halfWidth > 2)

        // 已显示过的用户回到校准中（例如长期缺数据）：状态同样冻结
        var shown = DisplayLagState()
        IntegerLag.update(&shown, delta: -2.2, levels: [.sleepRHR: 60], weekIndex: 5)
        let frozen = shown
        _ = WeeklyAgeUpdater.update(&shown, inputs: makeTypicalInputs(), isCalibrating: true, weekIndex: 6)
        #expect(shown == frozen)

        // 解除：首次显示不等待
        let released = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), isCalibrating: false, weekIndex: 2)
        #expect(released.displayedDelta == -3)
        #expect(lag.displayedDelta == -3)
    }

    @Test("连续周更走滞后规则：中心从 −3.36 漂到 −3.6 一次不改，两次改")
    func consecutiveUpdatesFollowLag() {
        var lag = DisplayLagState()
        _ = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), isCalibrating: false, weekIndex: 1)
        // 把 SBP 112 → 110.2（变化 1.8 < MDC95 5）让中心跨过 −3.5
        let drifted = AgeInputs(
            profile: makeProfile(),
            metrics: [
                .vo2Max: MetricObservation(value: 55, posteriorSD: 2.0, sampleCount: 12),
                .sleepRHR: MetricObservation(value: 52, posteriorSD: 1.5, sampleCount: 60),
                .sleepRegularity: MetricObservation(value: 88, posteriorSD: 3.0, sampleCount: 8),
                .walkingSpeed: MetricObservation(value: 1.4, posteriorSD: 0.05, sampleCount: 30),
                .systolicBP: MetricObservation(value: 110.2, posteriorSD: 5.0, sampleCount: 9),
            ],
            vo2MaxCalibrationOffset: 0
        )
        let second = WeeklyAgeUpdater.update(&lag, inputs: drifted, isCalibrating: false, weekIndex: 2)
        #expect(second.delta < -3.5)
        #expect(second.displayedDelta == -3, "单次越过 x.5 不改")
        let third = WeeklyAgeUpdater.update(&lag, inputs: drifted, isCalibrating: false, weekIndex: 3)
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
