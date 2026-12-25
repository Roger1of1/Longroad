import AgeEngine
import AppCore
import Foundation
import Ingestion
import Insights
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import AppPresentation

/// One whole number a week, wherever it is read (plan of 24 December 2026, 4.6). AgeEngine works it out, lags it and stops it at 18 in
/// one place; the settlement stores it, and the page, the report, the widget's line, the chart and the wellness export only carry it on.
/// macOS only: AppCore and Storage.
@Suite("Body age: the page, the report, the widget's line, the chart and the export carry one number")
struct BodyAgeOneNumberTests {

    struct Person: Sendable, CustomTestStringConvertible {
        let testDescription: String
        let age: Int
        let fitness: Double
        let heartRate: Double
        let regularity: Double
        let shown: Int
    }

    static let people: [Person] = [
        Person(testDescription: "a man of 36, fitter than typical", age: 36, fitness: 48, heartRate: 54, regularity: 85, shown: -3),
        // The formula's own number is −5, a body age of 14: every reader has to show the one that stops at 18.
        Person(testDescription: "a very fit man of 19", age: 19, fitness: 60, heartRate: 48, regularity: 90, shown: -1),
    ]

    /// The week's estimate as `AgeService` works it out for a person past calibration.
    private func estimate(_ person: Person) -> BaselineAgeEstimate {
        let profile = UserProfile(sex: .male, ageYears: Double(person.age), isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        let metrics: [AgeMetric: MetricObservation] = [
            .vo2Max: MetricObservation(value: person.fitness, posteriorSD: 1),
            .sleepRHR: MetricObservation(value: person.heartRate, posteriorSD: 1),
            .sleepRegularity: MetricObservation(value: person.regularity, posteriorSD: 2),
        ]
        var lag = DisplayLagState()
        return WeeklyAgeUpdater.update(
            &lag, inputs: AgeInputs(profile: profile, metrics: metrics), scoredNights: 60, gateIsCalibrating: false, weekIndex: 352
        )
    }

    /// The settlement's row with that estimate, as `SettlementCoordinator` writes it.
    private func settlement(_ estimate: BaselineAgeEstimate, ageLine: String) -> DailySettlementSnapshot {
        DailySettlementSnapshot(
            cycleID: "c1", sleepID: "s1", sourceUpdatedAt: ReadoutFixtures.now, settledAt: ReadoutFixtures.now, microlives: 0, microlivesLower: 0,
            microlivesUpper: 0, baselineAgeLower: estimate.interval.lower, baselineAgeUpper: estimate.interval.upper,
            statusTier: StatusTier.steady.rawValue, contextLabels: [], headline: "", advice: "", dataQuality: .complete, isProvisional: false,
            ageDelta: estimate.delta, ageDisplayDelta: estimate.displayedDelta, ageIsCalibrating: estimate.isCalibrating, ageLine: ageLine,
            ageWeekIndex: estimate.weekIndex, ageEngineVersion: AgeEngine.version
        )
    }

    @Test("The same whole number in all five", arguments: people)
    func oneNumber(_ person: Person) throws {
        let estimate = estimate(person)
        let ageLine = AgeLineFormatter.line(actualAgeYears: person.age, estimate: estimate, statusAdjustment: 0)
        let settlement = settlement(estimate, ageLine: ageLine)
        let shown = BodyAgeFigures(actualAge: person.age, delta: person.shown, weekIndex: 352)

        let summary: BodyAgeSummary = try #require(InsightsInputsBuilder.bodyAge(settlement: settlement))
        #expect(summary.displayDelta == person.shown, "the report")
        #expect(BodyAgeFigures.state(summary: summary, latestEstimate: nil, actualAge: person.age) == .released(shown), "the page")
        #expect(
            BodyAgeFigures.state(summary: nil, latestEstimate: estimate, actualAge: person.age) == .released(shown),
            "the page before the day has a report"
        )
        guard case .estimate(let delta, _, _)? = AgeLine(storedText: ageLine) else {
            Issue.record("the widget's line has a number")
            return
        }
        #expect(delta == person.shown, "the widget's line")

        // The chart and the export read one series, made from the stored settlements.
        let days = ReadoutFixtures.today.adding(days: -7)...ReadoutFixtures.today
        let series = SeriesInputsAssembler.inputs(
            days: days, cycles: [], sleeps: [], recoveries: [:], appleDailies: [], settlements: [settlement], outputs: [:], relabels: [:],
            reports: [], hardwareChanges: [], holidays: .weekdayOnly, baselineOptions: .standard, vo2SampleSD: 1
        )
        let chart = MetricSeriesBuilder.series(.bodyAge, inputs: series, days: days)
        #expect(chart.points.compactMap(\.value) == [Double(person.shown)], "the chart")
        let export = WellnessExportBuilder.build(
            WellnessExportInputs(generatedAt: ReadoutFixtures.now, days: days, audience: .personal, series: series)
        )
        #expect(export.monthly[.bodyAge]?.compactMap(\.median) == [Double(person.shown)], "the export")
    }
}
