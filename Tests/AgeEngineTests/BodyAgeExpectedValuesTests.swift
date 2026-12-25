import Foundation
import ModelEngine
import Testing
@testable import AgeEngine

/// The table of the preregistration of AgeEngine 3.8.0 (docs/plans/2026-12-25-age-engine-3-8-preregistration.md; the plan of 24 December
/// 2026, 4.5): what people get from the new formula, written down before there was code, beside what the same readings gave until 3.7.1.
/// Both columns come from a Python script that shares no code with the engine (tools/age-sim/golden.py).
@Suite("Body age: the table of the preregistration")
struct BodyAgeExpectedValuesTests {

    struct Person: CustomTestStringConvertible, Sendable {
        let name: String
        let sex: Sex
        let age: Double
        let vo2Max: Double
        let heartRate: Double
        let sleepRegularity: Double
        let walkingSpeed: Double
        /// Until 3.7.1; nil where the plan gives none.
        let before: Double?
        let after: Double
        let shown: Int

        var testDescription: String { name }

        var inputs: AgeInputs {
            AgeInputs(profile: makeProfile(sex: sex, ageYears: age), metrics: [
                .vo2Max: observation(vo2Max), .sleepRHR: observation(heartRate),
                .sleepRegularity: observation(sleepRegularity), .walkingSpeed: observation(walkingSpeed),
            ])
        }
    }

    static let people: [Person] = [
        Person(name: "man 40, 7 above the reference", sex: .male, age: 40, vo2Max: 47.10, heartRate: 52, sleepRegularity: 93, walkingSpeed: 1.5,
               before: nil, after: -3.428716, shown: -3),
        Person(name: "man 40, 7 above the old reference", sex: .male, age: 40, vo2Max: 55.15, heartRate: 52, sleepRegularity: 93, walkingSpeed: 1.5,
               before: -2.449803, after: -5.991138, shown: -6),
        Person(name: "man 70, 7 above the reference", sex: .male, age: 70, vo2Max: 33.30, heartRate: 52, sleepRegularity: 93, walkingSpeed: 1.5,
               before: nil, after: -4.209919, shown: -4),
        Person(name: "man 36, 48 / 54 / 85", sex: .male, age: 36, vo2Max: 48, heartRate: 54, sleepRegularity: 85, walkingSpeed: 1.3,
               before: -0.305026, after: -2.730620, shown: -3),
        Person(name: "man 36, 55 / 50 / 86", sex: .male, age: 36, vo2Max: 55, heartRate: 50, sleepRegularity: 86, walkingSpeed: 1.3,
               before: -2.235510, after: -5.351089, shown: -5),
        Person(name: "man 36, 34 / 64 / 72", sex: .male, age: 36, vo2Max: 34, heartRate: 64, sleepRegularity: 72, walkingSpeed: 1.3,
               before: 4.454013, after: 3.935902, shown: 4),
        Person(name: "woman 30, 38 / 56 / 81", sex: .female, age: 30, vo2Max: 38, heartRate: 56, sleepRegularity: 81, walkingSpeed: 1.3,
               before: 0.382258, after: -1.985057, shown: -2),
        Person(name: "man 45, 36 / 56 / 80", sex: .male, age: 45, vo2Max: 36, heartRate: 56, sleepRegularity: 80, walkingSpeed: 1.3,
               before: 2.253434, after: 0.323604, shown: 0),
        Person(name: "man 25, 42 / 56 / 78", sex: .male, age: 25, vo2Max: 42, heartRate: 56, sleepRegularity: 78, walkingSpeed: 1.3,
               before: 2.903804, after: 1.842131, shown: 2),
        Person(name: "woman 60, 24 / 60 / 83 / 1.2", sex: .female, age: 60, vo2Max: 24, heartRate: 60, sleepRegularity: 83, walkingSpeed: 1.2,
               before: 1.604392, after: -0.983577, shown: -1),
    ]

    @Test("Every person of the table: the centre to 1e-5, the years shown, and what the same readings gave until 3.7.1", arguments: people)
    func table(person: Person) {
        let after = BaselineAgeCalculator.center(person.inputs)
        #expect(isApproximatelyEqual(after, person.after, tolerance: 1e-5), "\(after)")
        if let expected = person.before {
            let before = BaselineAgeCalculator.Legacy.center(person.inputs)
            #expect(isApproximatelyEqual(before, expected, tolerance: 1e-5), "until 3.7.1: \(before)")
        }

        // The number a new person sees: early while the gate is closed, then the same one as the regular number.
        var lag = DisplayLagState()
        let early = WeeklyAgeUpdater.update(&lag, inputs: person.inputs, scoredNights: 7, gateIsCalibrating: true, weekIndex: 1)
        #expect(early.displayedDelta == nil)
        #expect(early.earlyDelta(ageYears: person.age) == person.shown)
        let regular = WeeklyAgeUpdater.update(&lag, inputs: person.inputs, scoredNights: 30, gateIsCalibrating: false, weekIndex: 2)
        #expect(regular.displayedDelta == person.shown)
        #expect(regular.earlyDelta(ageYears: person.age) == nil)
    }

    @Test("The terms of the first person: fitness −2.228193, heart rate −0.679972, sleep regularity −0.520550, walking speed 0 under 50")
    func termsOfTheFirstPerson() {
        let years = BaselineAgeCalculator.contributions(Self.people[0].inputs, b: AgeParameters.Gompertz.b, retention: .mid).map(\.years)
        for (value, expected) in zip(years, [-2.228193, -0.679972, -0.520550, 0]) {
            #expect(isApproximatelyEqual(value, expected, tolerance: 1e-5), "\(value)")
        }
        #expect(years.count == 4 && years[3] == 0)
    }

    /// The slopes the preregistration states, from the outside: a reading moved by one unit moves the centre by this much, for everyone.
    @Test("One mL/kg/min is −0.318313 years and one bpm +0.084997, for both sexes from 20 to 80")
    func slopes() {
        for sex in Sex.allCases {
            for age in stride(from: 20.0, through: 80, by: 10) {
                func center(vo2Max: Double, heartRate: Double) -> Double {
                    BaselineAgeCalculator.center(AgeInputs(
                        profile: makeProfile(sex: sex, ageYears: age),
                        metrics: [.vo2Max: observation(vo2Max), .sleepRHR: observation(heartRate)]
                    ))
                }
                let base = center(vo2Max: 35, heartRate: 60)
                #expect(isApproximatelyEqual(center(vo2Max: 36, heartRate: 60) - base, -0.318313, tolerance: 1e-6), "\(sex) \(age)")
                #expect(isApproximatelyEqual(center(vo2Max: 35, heartRate: 61) - base, 0.084997, tolerance: 1e-6), "\(sex) \(age)")
            }
        }
    }

    @Test("Sleep regularity's term runs from −0.520550 at 89.8 and above to +2.174327 at 65.1 and below, and is 0 at 81")
    func sleepRegularityRange() {
        func years(_ sri: Double) -> Double {
            BaselineAgeCalculator.center(AgeInputs(profile: makeProfile(), metrics: [.sleepRegularity: observation(sri)]))
        }
        for sri in [89.8, 93, 95, 100] { #expect(isApproximatelyEqual(years(sri), -0.520550, tolerance: 1e-6), "\(sri)") }
        for sri in [65.1, 60, 40] { #expect(isApproximatelyEqual(years(sri), 2.174327, tolerance: 1e-6), "\(sri)") }
        #expect(years(81) == 0)
    }
}
