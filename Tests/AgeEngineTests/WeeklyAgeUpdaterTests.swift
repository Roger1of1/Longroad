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
        let estimate = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), scoredNights: 30, gateIsCalibrating: false, weekIndex: 2934)
        #expect(isApproximatelyEqual(estimate.delta, BaselineAgeCalculator.center(makeTypicalInputs()), tolerance: 0))
        #expect(estimate.interval == AgeIntervalPropagator.interval(makeTypicalInputs()))
        #expect(estimate.displayedDelta == -2)
        #expect(!estimate.isCalibrating)
        #expect(estimate.weekIndex == 2934)
        #expect(estimate.contributions.map(\.metric) == AgeMetric.allCases)
        #expect(estimate.contributions.allSatisfy { !$0.isGreyed })
        #expect(lag.displayedDelta == -2)
        #expect(lag.lastRounded == -2)
        #expect(lag.weekIndex == 2934)
        #expect(lag.levelsAtLastChange == [.vo2Max: 55, .sleepRHR: 52, .sleepRegularity: 88, .walkingSpeed: 1.4])
    }

    @Test("校准中：displayedDelta 为 nil 且不推进滞后状态；解除后首次周更立即显示")
    func calibratingDoesNotAdvanceLag() {
        var lag = DisplayLagState()
        let calibrating = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), scoredNights: 30, gateIsCalibrating: true, weekIndex: 1)
        #expect(calibrating.isCalibrating)
        #expect(calibrating.displayedDelta == nil)
        #expect(lag == DisplayLagState(), "校准中不动滞后状态")
        #expect(isApproximatelyEqual(calibrating.delta, -2.36171, tolerance: 1e-3), "中心与区间照算，只是不显示（AgeEngine 3.7.0）")
        #expect(calibrating.interval.halfWidth > 1.5)

        // 解除：首次显示不等待
        let released = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), scoredNights: 30, gateIsCalibrating: false, weekIndex: 2)
        #expect(released.displayedDelta == -2)
        #expect(lag.displayedDelta == -2)
    }

    @Test("解除是一次性的：已显示过的用户窗内计数跌破门槛（门又判校准中）仍不回校准中，滞后照常推进")
    func exitedUserStaysReleasedWhenGateDrops() {
        var lag = DisplayLagState()
        let first = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), scoredNights: 30, gateIsCalibrating: false, weekIndex: 10)
        #expect(!first.isCalibrating)
        #expect(first.displayedDelta == -2)

        // 摘表两周、冬季 VO2 估计稀少……门按本周计数又判校准中；锁存为已解除，显示照出、状态照推进。
        let dropped = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), scoredNights: 30, gateIsCalibrating: true, weekIndex: 11)
        #expect(!dropped.isCalibrating)
        #expect(dropped.displayedDelta == -2)
        #expect(lag.weekIndex == 11, "滞后状态照常推进")

        // 锁存之后的滞后规则不变：中心漂过 −2.5 一次不改、两次改。
        var drifted = makeTypicalInputs().metrics
        drifted[.sleepRHR] = MetricObservation(value: 49, posteriorSD: 1.5)
        let driftedInputs = AgeInputs(profile: makeProfile(), metrics: drifted, vo2MaxCalibrationOffset: 0)
        #expect(WeeklyAgeUpdater.update(&lag, inputs: driftedInputs, scoredNights: 30, gateIsCalibrating: true, weekIndex: 12).displayedDelta == -2)
        #expect(WeeklyAgeUpdater.update(&lag, inputs: driftedInputs, scoredNights: 30, gateIsCalibrating: true, weekIndex: 13).displayedDelta == -3)

        // 从没显示过（`_ageLag` 为空或解不开）的状态照旧按门冻结。
        var fresh = DisplayLagState()
        let stillCalibrating = WeeklyAgeUpdater.update(&fresh, inputs: makeTypicalInputs(), scoredNights: 30, gateIsCalibrating: true, weekIndex: 11)
        #expect(stillCalibrating.isCalibrating)
        #expect(fresh == DisplayLagState())
    }

    @Test("连续周更走滞后规则：中心从 −2.36 漂到 −2.53 一次不改，两次改")
    func consecutiveUpdatesFollowLag() {
        var lag = DisplayLagState()
        _ = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), scoredNights: 30, gateIsCalibrating: false, weekIndex: 1)
        // 把睡眠 RHR 52 → 49（变化 3 < MDC95 4.7）让中心跨过 −2.5：−2.36171 − 3 × 0.75 × 0.6 × 0.125921 = −2.53170
        let drifted = AgeInputs(
            profile: makeProfile(),
            metrics: [
                .vo2Max: MetricObservation(value: 55, posteriorSD: 2.0),
                .sleepRHR: MetricObservation(value: 49, posteriorSD: 1.5),
                .sleepRegularity: MetricObservation(value: 88, posteriorSD: 3.0),
                .walkingSpeed: MetricObservation(value: 1.4, posteriorSD: 0.05),
            ],
            vo2MaxCalibrationOffset: 0
        )
        let second = WeeklyAgeUpdater.update(&lag, inputs: drifted, scoredNights: 30, gateIsCalibrating: false, weekIndex: 2)
        #expect(second.delta < -2.5)
        #expect(isApproximatelyEqual(second.delta, -2.53170, tolerance: 1e-4))
        #expect(second.displayedDelta == -2, "单次越过 x.5 不改")
        let third = WeeklyAgeUpdater.update(&lag, inputs: drifted, scoredNights: 30, gateIsCalibrating: false, weekIndex: 3)
        #expect(third.displayedDelta == -3, "连续两次同侧改")
    }

    // MARK: - No number (AgeEngine 3.7.1, the plan of 24 December 2026, 4.3)

    /// `makeTypicalInputs` with some of its signals changed.
    private func typicalInputs(changing changes: [AgeMetric: MetricObservation?]) -> AgeInputs {
        var metrics = makeTypicalInputs().metrics
        for (metric, value) in changes { metrics[metric] = value }
        return AgeInputs(profile: makeProfile(), metrics: metrics, vo2MaxCalibrationOffset: 0)
    }

    @Test("Six scored nights: no number, the nights are missing. Seven: the early number, and the lag state is still untouched")
    func sixAndSevenNights() {
        var lag = DisplayLagState()
        let six = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), scoredNights: 6, gateIsCalibrating: true, weekIndex: 1)
        #expect(six.missing == .nights && six.isCalibrating && six.displayedDelta == nil)
        let seven = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), scoredNights: 7, gateIsCalibrating: true, weekIndex: 1)
        #expect(seven.missing == nil && seven.isCalibrating && seven.displayedDelta == nil, "early: the page rounds delta")
        #expect(seven.delta == six.delta, "the arithmetic does not depend on the nights")
        #expect(lag == DisplayLagState())
    }

    @Test("No fitness, or one too old to count: no number, though the gate is open; the first reading gives one")
    func noFitnessThenAFirstReading() {
        var lag = DisplayLagState()
        let stale = MetricObservation(value: 55, posteriorSD: 2, isStale: true)
        for inputs in [typicalInputs(changing: [.vo2Max: MetricObservation?.none]), typicalInputs(changing: [.vo2Max: stale])] {
            let estimate = WeeklyAgeUpdater.update(&lag, inputs: inputs, scoredNights: 30, gateIsCalibrating: false, weekIndex: 1)
            #expect(estimate.missing == .cardioFitness && estimate.isCalibrating && estimate.displayedDelta == nil)
        }
        #expect(lag == DisplayLagState())
        let first = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), scoredNights: 30, gateIsCalibrating: false, weekIndex: 1)
        #expect(first.missing == nil && !first.isCalibrating && first.displayedDelta == -2, "the same week")
    }

    @Test("No sleeping heart rate, or one too old to count: no number; the nights are missing")
    func noSleepingHeartRate() {
        var lag = DisplayLagState()
        let stale = MetricObservation(value: 52, posteriorSD: 1.5, isStale: true)
        for inputs in [typicalInputs(changing: [.sleepRHR: MetricObservation?.none]), typicalInputs(changing: [.sleepRHR: stale])] {
            let estimate = WeeklyAgeUpdater.update(&lag, inputs: inputs, scoredNights: 30, gateIsCalibrating: false, weekIndex: 1)
            #expect(estimate.missing == .nights && estimate.isCalibrating && estimate.displayedDelta == nil)
        }
        // Sleep regularity and walking speed are not needed for a number.
        let without = typicalInputs(changing: [.sleepRegularity: MetricObservation?.none, .walkingSpeed: MetricObservation?.none])
        let estimate = WeeklyAgeUpdater.update(&lag, inputs: without, scoredNights: 7, gateIsCalibrating: true, weekIndex: 1)
        #expect(estimate.missing == nil)
    }

    @Test("Fitness and nights both missing: fitness is named, because a week of nights alone gives no number")
    func fitnessIsNamedFirst() {
        var lag = DisplayLagState()
        let nothing = AgeInputs(profile: makeProfile(), metrics: [:])
        #expect(WeeklyAgeUpdater.update(&lag, inputs: nothing, scoredNights: 0, gateIsCalibrating: true, weekIndex: 1).missing == .cardioFitness)
    }

    @Test("Someone who has had a number for months loses it with the fitness reading, and gets it back as it left")
    func aReleasedNumberGoesAndComesBack() {
        var lag = DisplayLagState()
        #expect(WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), scoredNights: 200, gateIsCalibrating: false, weekIndex: 10).displayedDelta == -2)
        let before = lag

        let stale = typicalInputs(changing: [.vo2Max: MetricObservation(value: 55, posteriorSD: 2, isStale: true)])
        for week in 11...14 {
            let estimate = WeeklyAgeUpdater.update(&lag, inputs: stale, scoredNights: 200, gateIsCalibrating: false, weekIndex: week)
            #expect(estimate.missing == .cardioFitness && estimate.isCalibrating && estimate.displayedDelta == nil)
            #expect(abs(estimate.delta) < 1.5, "what is left without fitness: about the real age")
        }
        #expect(lag == before, "the lag state is not advanced by a week without a number")

        // Back with the same readings: the same number. The gate is not asked again.
        let back = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), scoredNights: 200, gateIsCalibrating: true, weekIndex: 15)
        #expect(back.missing == nil && !back.isCalibrating && back.displayedDelta == -2)
        #expect(lag.weekIndex == 15)
    }

    @Test("levels 取字典里每个观测的原值（含 stale），缺失不出现")
    func levelsFromInputs() {
        let inputs = AgeInputs(
            profile: makeProfile(),
            metrics: [.vo2Max: observation(41, isStale: true), .sleepRegularity: observation(77)]
        )
        #expect(WeeklyAgeUpdater.levels(from: inputs) == [.vo2Max: 41, .sleepRegularity: 77])
    }
}
