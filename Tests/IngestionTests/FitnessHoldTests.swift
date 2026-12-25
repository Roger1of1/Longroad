import AgeEngine
import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// How long a cardio fitness reading counts in a body age (AgeEngine 3.8.0; the plan of 24 December 2026, 4.1 and 4.3): the mean of the last
/// 60 days; without one, the latest reading of the last 90 days in full; after that there is no body age. Until 3.7.1 a reading counted
/// nothing once it was 29 days old, and most people then read their own age.
@Suite("How long a fitness reading counts")
struct FitnessHoldTests {

    private static let now = EngineFixtures.date(day: 200, hour: 7.5)
    private let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)

    private static func reading(daysAgo: Double, _ value: Double) -> (date: Date, value: Double) {
        (now.addingTimeInterval(-daysAgo * 86_400), value)
    }

    /// The inputs of a person with these readings, ten nights at 52 bpm and nothing else.
    private func inputs(
        _ readings: [(date: Date, value: Double)], workouts: [WorkoutRecord] = [], settings: ProfileSettings = ProfileSettings()
    ) -> AgeInputs {
        let cycles = (190..<200).map { EngineFixtures.cycle(day: $0) }
        let recoveries = Dictionary(uniqueKeysWithValues: (190..<200).map { (CycleID("\($0 + 1)"), EngineFixtures.recovery(day: $0, rhr: 52)) })
        return AgeInputsBuilder.inputs(
            profile: profile, settings: settings, outputs: [], nights: AgeInputsBuilder.nights(cycles: cycles, recoveries: recoveries, outputs: []),
            scoredNights: 10, firstScoredCycleStart: nil, appleDailies: [], vo2MaxSamples: readings, sleeps: [], workouts: workouts,
            now: Self.now, calendar: Calendar.deterministic(offset: 0)
        ).inputs
    }

    /// What the page gets for a person who has had a number before.
    private func estimate(_ inputs: AgeInputs) -> BaselineAgeEstimate {
        var lag = DisplayLagState()
        return WeeklyAgeUpdater.update(&lag, inputs: inputs, scoredNights: 200, gateIsCalibrating: false, weekIndex: 1)
    }

    @Test("One reading of 47.1 gives the same number today and 28, 29, 60, 61 and 90 days later", arguments: [0.0, 28, 29, 60, 61, 90])
    func countsInFullForNinetyDays(daysAgo: Double) {
        let inputs = inputs([Self.reading(daysAgo: daysAgo, 47.1)])
        #expect(inputs.metrics[.vo2Max] == MetricObservation(value: 47.1, posteriorSD: AgeInputsBuilder.vo2MaxSampleSD))
        let estimate = estimate(inputs)
        #expect(estimate.missing == nil && !estimate.isCalibrating)
        // −2.228193 for 7 mL/kg/min above the median of 40, −0.679972 for 8 bpm under 60.
        #expect(isApproximatelyEqual(estimate.delta, -2.908165, tolerance: 1e-5))
        #expect(estimate.displayedDelta == -3)
    }

    @Test("On the 91st day there is no fitness reading, and so no body age", arguments: [90.01, 91, 200])
    func thenThereIsNone(daysAgo: Double) {
        let inputs = inputs([Self.reading(daysAgo: daysAgo, 47.1)])
        #expect(inputs.metrics[.vo2Max] == nil)
        let estimate = estimate(inputs)
        #expect(estimate.missing == .cardioFitness && estimate.isCalibrating && estimate.displayedDelta == nil)
    }

    @Test("The mean while there is a reading in 60 days; then the latest one alone, not a mean of old ones")
    func meanThenLatest() {
        func fitness(_ readings: [(date: Date, value: Double)]) -> MetricObservation? { inputs(readings).metrics[.vo2Max] }
        let old = [Self.reading(daysAgo: 85, 38), Self.reading(daysAgo: 70, 50), Self.reading(daysAgo: 65, 44)]
        #expect(fitness(old) == MetricObservation(value: 44, posteriorSD: 1.2))
        #expect(fitness(old.reversed()) == MetricObservation(value: 44, posteriorSD: 1.2), "whatever the order they come in")
        #expect(fitness(old + [Self.reading(daysAgo: 60, 47)]) == MetricObservation(value: 47, posteriorSD: 1.2), "one new reading replaces them")
        let recent = [Self.reading(daysAgo: 59, 50), Self.reading(daysAgo: 30, 46)]
        #expect(fitness(old + recent) == MetricObservation(value: 48, posteriorSD: 1.2 / 2.0.squareRoot()))
        // A reading outside the credible range, or from later than now, is none.
        #expect(fitness([Self.reading(daysAgo: 70, 12), Self.reading(daysAgo: -1, 47)]) == nil)
    }

    @Test("A reading after a run at 30 °C or more counts in neither window: the one before it is held instead")
    func hotRunsStayOut() {
        let hotRun = Self.now.addingTimeInterval(-70 * 86_400)
        let workout = WorkoutRecord(
            workoutID: WorkoutID("hot"), start: hotRun.addingTimeInterval(-3_600), end: hotRun, sport: "running", strain: nil, zoneDurations: [],
            source: .appleWatch, activityKind: .ambulatory, averageMETs: 9, weatherTemperatureCelsius: 33
        )
        let afterIt: (date: Date, value: Double) = (hotRun.addingTimeInterval(1_800), 39)
        #expect(inputs([Self.reading(daysAgo: 80, 45), afterIt], workouts: [workout]).metrics[.vo2Max]?.value == 45)
        #expect(inputs([afterIt], workouts: [workout]).metrics[.vo2Max] == nil)
        #expect(inputs([afterIt]).metrics[.vo2Max]?.value == 39)
    }

    @Test("A lab value is set against the reading that counts at the time, a held one too; with none there is no offset")
    func labValueAgainstTheHeldReading() {
        let settings = ProfileSettings(vo2MaxCalibration: 52)
        let held = [Self.reading(daysAgo: 85, 40), Self.reading(daysAgo: 75, 47)]
        #expect(inputs(held, settings: settings).vo2MaxCalibrationOffset == 5)
        #expect(AgeInputsBuilder.vo2MaxCalibrationOffset(calibration: 52, samples: held, now: Self.now) == 5)
        let gone = [Self.reading(daysAgo: 91, 47)]
        #expect(inputs(gone, settings: settings).vo2MaxCalibrationOffset == nil)
        #expect(AgeInputsBuilder.vo2MaxCalibrationOffset(calibration: 52, samples: gone, now: Self.now) == nil)
    }
}
