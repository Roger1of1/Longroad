import AgeEngine
import AppCore
import Foundation
import Ingestion
import VitalsCore

/// The person every sample day is about (`ExampleDay`, `ExampleHome`). Nobody real: a man born on 20 May 1986 who wears an Apple
/// Watch at night. Its last weeks give a cardio fitness of 47 mL/kg/min, a sleeping heart rate of 54 bpm and a sleep regularity of
/// 84 (D-UI-25, `docs/plans/2026-12-24-clear-first-minute.md`, 4.7).
///
/// His body age is never typed in: the app's own formula works it out of these measurements at the age he has on the day (`estimate`),
/// so a sample can never show a number the formula would not give, and it changes by itself when the formula does. It is the same on
/// every sample day, because body age moves over months and the days differ by a week of nights.
enum ExamplePerson {

    static let healthFacts = HealthProfileFacts(
        sex: .male, dateOfBirth: DateComponents(year: 1986, month: 5, day: 20), menstrualCycleLengthDays: nil
    )

    /// What the formula reads. Walking speed is there and does not count under 50.
    static let measurements: [AgeMetric: MetricObservation] = [
        .vo2Max: MetricObservation(value: 47, posteriorSD: 0.5),
        .sleepRHR: MetricObservation(value: 54, posteriorSD: 0.6),
        .sleepRegularity: MetricObservation(value: 84, posteriorSD: 1),
        .walkingSpeed: MetricObservation(value: 1.35, posteriorSD: 0.03),
    ]

    /// The scored nights behind him: what his calibration gate counts.
    static let scoredNights = 96

    /// His body age in the week of `date`: the weekly update of a person who has not been shown a number before. `isCalibrating`:
    /// the calibration gate is still closed, so the estimate has no displayed number yet.
    static func estimate(on date: Date, calendar: Calendar, weekIndex: Int, isCalibrating: Bool) -> BaselineAgeEstimate? {
        let profile = UserProfileBuilder.profile(
            sex: healthFacts.sex, dateOfBirth: healthFacts.dateOfBirth, settings: ProfileSettings(nightSource: .appleWatch),
            menstrualCycleLengthDays: healthFacts.menstrualCycleLengthDays, on: date, calendar: calendar, nightSource: .appleWatch
        )
        guard let profile else { return nil }
        var nothingShownYet = DisplayLagState()
        return WeeklyAgeUpdater.update(
            &nothingShownYet, inputs: AgeInputs(profile: profile, metrics: measurements), scoredNights: scoredNights,
            gateIsCalibrating: isCalibrating, weekIndex: weekIndex
        )
    }
}
