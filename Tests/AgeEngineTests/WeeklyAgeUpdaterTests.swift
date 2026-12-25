import Foundation
import Testing
import ModelEngine
@testable import AgeEngine

/// 周更器：中心 / 区间 / 贡献齐全，校准中不推进滞后，解除后首次立即显示，之后走滞后规则。
///
/// The typical person's centre is −5.859739, shown as −6 (AgeEngine 3.8.0; until 3.7.1 −2.361710, shown as −2: the same rules were pinned
/// here on that number).
@Suite("WeeklyAgeUpdater")
struct WeeklyAgeUpdaterTests {

    @Test("周更给出中心、区间、贡献与显示整数；滞后状态被推进")
    func updateProducesEstimateAndAdvancesLag() {
        var lag = DisplayLagState()
        let estimate = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), scoredNights: 30, gateIsCalibrating: false, weekIndex: 2934)
        #expect(isApproximatelyEqual(estimate.delta, BaselineAgeCalculator.center(makeTypicalInputs()), tolerance: 0))
        #expect(estimate.interval == AgeIntervalPropagator.interval(makeTypicalInputs()))
        #expect(estimate.displayedDelta == -6)
        #expect(!estimate.isCalibrating)
        #expect(estimate.weekIndex == 2934)
        #expect(estimate.contributions.map(\.metric) == AgeMetric.allCases)
        #expect(estimate.contributions.allSatisfy { !$0.isGreyed })
        #expect(lag.displayedDelta == -6)
        #expect(lag.lastRounded == -6)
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
        #expect(isApproximatelyEqual(calibrating.delta, -5.859739, tolerance: 1e-5), "中心与区间照算，只是不显示（AgeEngine 3.8.0）")
        #expect(calibrating.interval.halfWidth > 1.5)

        // 解除：首次显示不等待
        let released = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), scoredNights: 30, gateIsCalibrating: false, weekIndex: 2)
        #expect(released.displayedDelta == -6)
        #expect(lag.displayedDelta == -6)
    }

    @Test("解除是一次性的：已显示过的用户窗内计数跌破门槛（门又判校准中）仍不回校准中，滞后照常推进")
    func exitedUserStaysReleasedWhenGateDrops() {
        var lag = DisplayLagState()
        let first = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), scoredNights: 30, gateIsCalibrating: false, weekIndex: 10)
        #expect(!first.isCalibrating)
        #expect(first.displayedDelta == -6)

        // 摘表两周、冬季 VO2 估计稀少……门按本周计数又判校准中；锁存为已解除，显示照出、状态照推进。
        let dropped = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), scoredNights: 30, gateIsCalibrating: true, weekIndex: 11)
        #expect(!dropped.isCalibrating)
        #expect(dropped.displayedDelta == -6)
        #expect(lag.weekIndex == 11, "滞后状态照常推进")

        // 锁存之后的滞后规则不变：中心漂过 −5.5 一次不改、两次改。
        let drifted = Self.drifted
        #expect(WeeklyAgeUpdater.update(&lag, inputs: drifted, scoredNights: 30, gateIsCalibrating: true, weekIndex: 12).displayedDelta == -6)
        #expect(WeeklyAgeUpdater.update(&lag, inputs: drifted, scoredNights: 30, gateIsCalibrating: true, weekIndex: 13).displayedDelta == -5)

        // 从没显示过（`_ageLag` 为空或解不开）的状态照旧按门冻结。
        var fresh = DisplayLagState()
        let stillCalibrating = WeeklyAgeUpdater.update(&fresh, inputs: makeTypicalInputs(), scoredNights: 30, gateIsCalibrating: true, weekIndex: 11)
        #expect(stillCalibrating.isCalibrating)
        #expect(fresh == DisplayLagState())
    }

    /// The typical person with fitness 55 → 53 (变化 2 < MDC95 3.3): the centre crosses −5.5, −5.859739 + 2 × 0.318313 = −5.223112.
    private static let drifted: AgeInputs = {
        var metrics = makeTypicalInputs().metrics
        metrics[.vo2Max] = MetricObservation(value: 53, posteriorSD: 2.0)
        return AgeInputs(profile: makeProfile(), metrics: metrics, vo2MaxCalibrationOffset: 0)
    }()

    @Test("连续周更走滞后规则：中心从 −5.86 漂到 −5.22 一次不改，两次改")
    func consecutiveUpdatesFollowLag() {
        var lag = DisplayLagState()
        _ = WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), scoredNights: 30, gateIsCalibrating: false, weekIndex: 1)
        let second = WeeklyAgeUpdater.update(&lag, inputs: Self.drifted, scoredNights: 30, gateIsCalibrating: false, weekIndex: 2)
        #expect(second.delta > -5.5)
        #expect(isApproximatelyEqual(second.delta, -5.223112, tolerance: 1e-5))
        #expect(second.displayedDelta == -6, "单次越过 x.5 不改")
        let third = WeeklyAgeUpdater.update(&lag, inputs: Self.drifted, scoredNights: 30, gateIsCalibrating: false, weekIndex: 3)
        #expect(third.displayedDelta == -5, "连续两次同侧改")
    }

    // MARK: - One change of formula, one jump (AgeEngine 3.8.0)

    /// What the store of somebody who has used the app for months holds the day the update arrives: 3.7.1's number, −2, of this very week.
    private static let typicalLevels: [AgeMetric: Double] = [.vo2Max: 55, .sleepRHR: 52, .sleepRegularity: 88, .walkingSpeed: 1.4]
    private static let storedByTheOldFormula = makeLagState(displayed: -2, lastRounded: -2, levels: typicalLevels, weekIndex: 2934)

    @Test("A number made by an older formula is replaced at once, in its own week, and only once: from then on the lag holds the new number")
    func formulaChangeIsShownAtOnceAndOnce() {
        var lag = Self.storedByTheOldFormula
        // Without knowing where the number is from, the same week keeps it: what the lag is for.
        var unaware = lag
        #expect(WeeklyAgeUpdater.update(&unaware, inputs: makeTypicalInputs(), scoredNights: 200, gateIsCalibrating: false, weekIndex: 2934)
            .displayedDelta == -2)

        let first = WeeklyAgeUpdater.update(
            &lag, inputs: makeTypicalInputs(), scoredNights: 200, gateIsCalibrating: false, weekIndex: 2934, lagIsFromOlderFormula: true
        )
        #expect(first.displayedDelta == -6)
        #expect(lag == makeLagState(displayed: -6, lastRounded: -6, levels: Self.typicalLevels, weekIndex: 2934))

        // The state is now this formula's (the caller stores it with this version): the same week again changes nothing, and a crossing
        // waits for its second week as always.
        #expect(WeeklyAgeUpdater.update(&lag, inputs: Self.drifted, scoredNights: 200, gateIsCalibrating: false, weekIndex: 2934).displayedDelta == -6)
        #expect(WeeklyAgeUpdater.update(&lag, inputs: Self.drifted, scoredNights: 200, gateIsCalibrating: false, weekIndex: 2935).displayedDelta == -6)
        #expect(WeeklyAgeUpdater.update(&lag, inputs: Self.drifted, scoredNights: 200, gateIsCalibrating: false, weekIndex: 2936).displayedDelta == -5)
    }

    @Test("The one time waits for a number: without a fitness reading the old state stays as it is, and the change comes with the reading")
    func formulaChangeWaitsForANumber() {
        var lag = Self.storedByTheOldFormula
        let none = typicalInputs(changing: [.vo2Max: MetricObservation?.none])
        let estimate = WeeklyAgeUpdater.update(
            &lag, inputs: none, scoredNights: 200, gateIsCalibrating: false, weekIndex: 2934, lagIsFromOlderFormula: true
        )
        #expect(estimate.missing == .cardioFitness && estimate.displayedDelta == nil)
        #expect(lag == Self.storedByTheOldFormula)
        // The person had a number before, so the gate is not asked again.
        let back = WeeklyAgeUpdater.update(
            &lag, inputs: makeTypicalInputs(), scoredNights: 200, gateIsCalibrating: true, weekIndex: 2937, lagIsFromOlderFormula: true
        )
        #expect(back.displayedDelta == -6 && !back.isCalibrating)
        #expect(lag.weekIndex == 2937)
    }

    @Test("An older formula's state that never showed a number is a first showing: the gate decides, and then the number comes at once")
    func emptyStateOfAnOlderFormula() {
        var lag = DisplayLagState()
        let early = WeeklyAgeUpdater.update(
            &lag, inputs: makeTypicalInputs(), scoredNights: 10, gateIsCalibrating: true, weekIndex: 5, lagIsFromOlderFormula: true
        )
        #expect(early.isCalibrating && early.displayedDelta == nil && early.earlyDelta(ageYears: 40) == -6)
        #expect(lag == DisplayLagState())
        let released = WeeklyAgeUpdater.update(
            &lag, inputs: makeTypicalInputs(), scoredNights: 21, gateIsCalibrating: false, weekIndex: 7, lagIsFromOlderFormula: true
        )
        #expect(released.displayedDelta == -6 && lag.weekIndex == 7)
    }

    // MARK: - No body age under 18 (AgeEngine 3.8.0)

    /// A fit young man: fitness 60, sleeping heart rate 48, sleep regularity 90. 12 above the median of the 20s: Δ −5.360268, −5.
    private func fitYoungMan(of age: Double) -> AgeInputs {
        AgeInputs(profile: makeProfile(ageYears: age), metrics: [
            .vo2Max: observation(60), .sleepRHR: observation(48), .sleepRegularity: observation(90),
        ])
    }

    @Test("The number shown never makes a body age under 18; the lag state keeps the formula's own number", arguments: [
        (16.0, 0), (18, 0), (20, -2), (22, -4), (23, -5), (25, -5),
    ])
    func floorAtEighteen(age: Double, shown: Int) {
        var lag = DisplayLagState()
        let inputs = fitYoungMan(of: age)
        let early = WeeklyAgeUpdater.update(&lag, inputs: inputs, scoredNights: 10, gateIsCalibrating: true, weekIndex: 1)
        #expect(early.earlyDelta(ageYears: age) == shown, "the early number has the same floor")
        let estimate = WeeklyAgeUpdater.update(&lag, inputs: inputs, scoredNights: 30, gateIsCalibrating: false, weekIndex: 1)
        #expect(isApproximatelyEqual(estimate.delta, -5.360268, tolerance: 1e-5), "the centre is not touched")
        #expect(estimate.displayedDelta == shown)
        #expect(lag.displayedDelta == -5)
        // The one-time change goes through the same floor.
        var old = Self.storedByTheOldFormula
        let changed = WeeklyAgeUpdater.update(
            &old, inputs: inputs, scoredNights: 30, gateIsCalibrating: false, weekIndex: 2934, lagIsFromOlderFormula: true
        )
        #expect(changed.displayedDelta == shown && old.displayedDelta == -5)
    }

    /// The page adds the stored difference to today's age and a week's number stands until Monday, so between the birthday and that
    /// Monday someone who stood at 18 reads 19.
    @Test("A birthday lowers the floor with the next week's number: 20 shows 2 years younger, 21 shows 3, with the same readings and no wait")
    func floorMovesWithTheBirthday() {
        var lag = DisplayLagState()
        #expect(WeeklyAgeUpdater.update(&lag, inputs: fitYoungMan(of: 20), scoredNights: 30, gateIsCalibrating: false, weekIndex: 1).displayedDelta == -2)
        #expect(WeeklyAgeUpdater.update(&lag, inputs: fitYoungMan(of: 21), scoredNights: 30, gateIsCalibrating: false, weekIndex: 2).displayedDelta == -3)
    }

    @Test("No early number for an estimate stored without a counted fitness, which 3.7.0 and earlier did not mark, nor for one with something missing")
    func earlyNumberNeedsFitness() throws {
        func stored(_ metrics: [AgeMetric: MetricObservation], missing: BaselineAgeEstimate.Missing?) -> BaselineAgeEstimate {
            let inputs = AgeInputs(profile: makeProfile(), metrics: metrics)
            let contributions = BaselineAgeCalculator.contributions(inputs, b: AgeParameters.Gompertz.b, retention: .mid)
            return BaselineAgeEstimate(
                delta: BaselineAgeCalculator.center(of: contributions), interval: AgeIntervalPropagator.interval(inputs),
                displayedDelta: nil, isCalibrating: true, missing: missing, contributions: contributions, weekIndex: 1
            )
        }
        let heartRateOnly: [AgeMetric: MetricObservation] = [.sleepRHR: observation(52)]
        #expect(stored(heartRateOnly, missing: nil).earlyDelta(ageYears: 40) == nil)
        #expect(stored([.sleepRHR: observation(52), .vo2Max: observation(47, isStale: true)], missing: nil).earlyDelta(ageYears: 40) == nil)
        #expect(stored([.sleepRHR: observation(52), .vo2Max: observation(47)], missing: nil).earlyDelta(ageYears: 40) == -3)
        #expect(stored([.sleepRHR: observation(52), .vo2Max: observation(47)], missing: .nights).earlyDelta(ageYears: 40) == nil)
        // What such an estimate still needs: what it says, and for one that does not say, the reading that is not counted.
        #expect(stored(heartRateOnly, missing: nil).stillNeeds == .cardioFitness)
        #expect(stored([.sleepRHR: observation(52), .vo2Max: observation(47)], missing: nil).stillNeeds == nil)
        #expect(stored([.sleepRHR: observation(52), .vo2Max: observation(47)], missing: .nights).stillNeeds == .nights)
        // Without a birthday there is no age to raise the number to.
        #expect(stored([.sleepRHR: observation(52), .vo2Max: observation(47)], missing: nil).earlyDelta(ageYears: 19) == -1)
        #expect(stored([.sleepRHR: observation(52), .vo2Max: observation(47)], missing: nil).earlyDelta(ageYears: nil) == -3)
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
        #expect(first.missing == nil && !first.isCalibrating && first.displayedDelta == -6, "the same week")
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
        #expect(WeeklyAgeUpdater.update(&lag, inputs: makeTypicalInputs(), scoredNights: 200, gateIsCalibrating: false, weekIndex: 10).displayedDelta == -6)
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
        #expect(back.missing == nil && !back.isCalibrating && back.displayedDelta == -6)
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
