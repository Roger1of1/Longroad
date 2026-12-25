import AgeEngine
import Foundation
import Ingestion
import ModelEngine
import Testing
@testable import InspectCore

/// The before-and-after table of section 5, on which AgeEngine 3.8.0 is decided (its preregistration, section 8). Both people are made up; the
/// cells come from a Python script that shares no code with the engine.
@Suite("lr-inspect section 5: the body-age formula before and after AgeEngine 3.8.0")
struct BodyAgeComparisonTests {

    private let now = Date(timeIntervalSince1970: 1_790_000_000)

    private func inputs(
        age: Double, fitness: Double?, heartRate: Double, regularity: Double, speed: Double, offset: Double? = nil
    ) -> AgeInputs {
        var metrics: [AgeMetric: MetricObservation] = [
            .sleepRHR: MetricObservation(value: heartRate, posteriorSD: 1),
            .sleepRegularity: MetricObservation(value: regularity, posteriorSD: 2),
            .walkingSpeed: MetricObservation(value: speed, posteriorSD: 0.05),
        ]
        if let fitness { metrics[.vo2Max] = MetricObservation(value: fitness, posteriorSD: 1) }
        let profile = UserProfile(sex: .male, ageYears: age, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        return AgeInputs(profile: profile, metrics: metrics, vo2MaxCalibrationOffset: offset)
    }

    private func readings(daysAgo: [Double], _ value: Double) -> [(date: Date, value: Double)] {
        daysAgo.map { (now.addingTimeInterval(-$0 * 86_400), value) }
    }

    private func lines(_ inputs: AgeInputs, readings: [(date: Date, value: Double)], lastShown: (delta: Int, version: String)? = nil) -> [String] {
        var lag = DisplayLagState()
        let estimate = WeeklyAgeUpdater.update(&lag, inputs: inputs, scoredNights: 60, gateIsCalibrating: false, weekIndex: 1)
        let former = BodyAgeComparison.formerInputs(inputs, vo2MaxSamples: readings, now: now)
        let text = BodyAgeComparison.lines(inputs: inputs, formerInputs: former, estimate: estimate, lastShown: lastShown)
        return text.joined(separator: "\n").components(separatedBy: "\n")
    }

    @Test("Every signal with its reading, reference, factor and years under both, then the sums and the numbers shown")
    func theTable() {
        let person = inputs(age: 36, fitness: 48, heartRate: 54, regularity: 85, speed: 1.3)
        let text = lines(person, readings: readings(daysAgo: [3], 48), lastShown: (delta: -1, version: "3.7.0"))
        for row in [
            "| VO2 max | 48.0 | 48.9 | 0.6 | +0.22 | 41.9 | 0.8 | -1.93 |",
            "| 睡眠 RHR | 54.0 | 60.0 | 0.6 | -0.34 | 60.0 | 0.9 | -0.51 |",
            "| SRI | 85.0 | 81.0 | 0.5 | -0.18 | 81.0 | 0.8 | -0.29 |",
            "| 步速 | 1.30 | 1.30 | 0.0 | 0.00 | 1.30 | 0.0 | 0.00 |",
            "| 相加 |  |  |  | -0.31 |  |  | -2.73 |",
            "| × s(年龄) |  |  |  | 1.0 |  |  | 不再乘 |",
            "| 合计（截到 ±10） |  |  |  | -0.31 |  |  | -2.73 |",
            "| 显示 |  |  |  | 0（36 岁） |  |  | -3（33 岁） |",
        ] {
            #expect(text.contains(row), "\(row)")
        }
        #expect(text.contains { $0.contains("由旧公式显示的是 -1（35 岁）（AgeEngine 3.7.0）") })
        #expect(!lines(person, readings: readings(daysAgo: [3], 48)).contains { $0.contains("由旧公式显示的是") })
    }

    @Test("A fitness reading of 40 days ago: 0 years until 3.7.1, counted now; one of 75 days ago was not among the signals at all")
    func howLongAReadingCounted() {
        let person = inputs(age: 66, fitness: 30, heartRate: 58, regularity: 78, speed: 1.2, offset: 3)
        let recent = BodyAgeComparison.formerInputs(person, vo2MaxSamples: readings(daysAgo: [40, 20], 30), now: now)
        #expect(recent == person)
        let stale = BodyAgeComparison.formerInputs(person, vo2MaxSamples: readings(daysAgo: [40], 30), now: now)
        #expect(stale.metrics[.vo2Max] == MetricObservation(value: 30, posteriorSD: 1, isStale: true))
        #expect(stale.vo2MaxCalibrationOffset == 3 && stale.metrics[.sleepRHR] == person.metrics[.sleepRHR])
        let gone = BodyAgeComparison.formerInputs(person, vo2MaxSamples: readings(daysAgo: [75], 30), now: now)
        #expect(gone.metrics[.vo2Max] == nil && gone.metrics.count == 3)

        // 33 with the lab offset. Old: (−0.1133 + 0.1701 + 0.3906) × 0.7 = 0.31. New: −1.6489 − 0.1700 + 0.2722 + 0.3906 = −1.16.
        let text = lines(person, readings: readings(daysAgo: [40], 30))
        #expect(text.contains("| VO2 max | 33.0 | 38.8 | 0.6 | 不计 | 27.8 | 0.8 | -1.65 |"))
        #expect(text.contains("| 相加 |  |  |  | +0.45 |  |  | -1.16 |"))
        #expect(text.contains("| × s(年龄) |  |  |  | 0.7 |  |  | 不再乘 |"))
        #expect(text.contains("| 合计（截到 ±10） |  |  |  | +0.31 |  |  | -1.16 |"))
        #expect(text.contains("| 显示 |  |  |  | 0（66 岁） |  |  | -1（65 岁） |"))
    }

    @Test("Without a fitness reading the new column says there is no number, and why; a young person's number stops at 18")
    func noNumberAndTheFloor() {
        let without = lines(inputs(age: 36, fitness: nil, heartRate: 54, regularity: 85, speed: 1.3), readings: [])
        #expect(without.contains("| VO2 max | 没有 | 48.9 | 0.6 | 不计 | 41.9 | 0.8 | 不计 |"))
        #expect(without.contains("| 显示 |  |  |  | -1（35 岁） |  |  | 没有数字（缺心肺适能） |"))
        let young = lines(inputs(age: 19, fitness: 60, heartRate: 48, regularity: 90, speed: 1.3), readings: readings(daysAgo: [1], 60))
        #expect(young.contains("| 显示 |  |  |  | -2（17 岁） |  |  | -1（18 岁） |"))
    }
}
