import AgeEngine
import Foundation
import Testing
@testable import Ingestion

/// When a settlement works the body age out again, and when that leaves an event (AgeEngine 3.7.1; the plan of 24 December 2026, 4.3).
/// `AgeServiceTests` runs the same rules over a store on the Mac.
@Suite("WeeklyAgeRhythm: a number once a week, no number asked for again every day")
struct WeeklyAgeRhythmTests {

    /// An estimate with the given signals counted.
    private func estimate(
        week: Int, missing: BaselineAgeEstimate.Missing? = nil, early: Bool = false, counted: [AgeMetric] = [.vo2Max, .sleepRHR], delta: Double = -1.2
    ) -> BaselineAgeEstimate {
        let contributions = AgeMetric.allCases.map { metric in
            MetricContribution(metric: metric, deviation: 1, years: 0, weight: 1, retention: 1, isGreyed: !counted.contains(metric))
        }
        let hasNumber = missing == nil && !early
        return BaselineAgeEstimate(
            delta: delta, interval: AgeInterval(systematic: delta...delta, statisticalHalfWidth: 0, biasHalfWidth: 0),
            displayedDelta: hasNumber ? -1 : nil, isCalibrating: !hasNumber, missing: missing, contributions: contributions, weekIndex: week
        )
    }

    @Test("A number, an early one too, stands for its week; the next week is worked out again")
    func aNumberStandsForItsWeek() {
        for stored in [estimate(week: 10), estimate(week: 10, early: true)] {
            #expect(WeeklyAgeRhythm.reuses(stored, weekIndex: 10, hasOutput: true))
            #expect(!WeeklyAgeRhythm.reuses(stored, weekIndex: 11, hasOutput: true))
        }
    }

    @Test("Without a number every settlement asks again, in the same week too", arguments: BaselineAgeEstimate.Missing.allCases)
    func noNumberIsAskedForAgain(missing: BaselineAgeEstimate.Missing) {
        let stored = estimate(week: 10, missing: missing)
        #expect(!WeeklyAgeRhythm.reuses(stored, weekIndex: 10, hasOutput: true))
        #expect(!WeeklyAgeRhythm.reuses(stored, weekIndex: 11, hasOutput: true))
    }

    @Test("Without an engine output, or with a clock behind the stored week, the stored estimate stands, number or not")
    func theStoredEstimateStandsWithoutAnOutput() {
        for stored in [estimate(week: 10), estimate(week: 10, missing: .nights)] {
            #expect(WeeklyAgeRhythm.reuses(stored, weekIndex: 11, hasOutput: false))
            #expect(WeeklyAgeRhythm.reuses(stored, weekIndex: 9, hasOutput: true))
        }
    }

    @Test("An event for a new week, for a first estimate and for a changed answer; not for the same answer the next day")
    func eventsOnlyForNews() {
        let waiting = estimate(week: 10, missing: .nights, counted: [.vo2Max])
        #expect(WeeklyAgeRhythm.isNews(waiting, after: nil))
        // The day after: still waiting for nights, a slightly different centre.
        #expect(!WeeklyAgeRhythm.isNews(estimate(week: 10, missing: .nights, counted: [.vo2Max], delta: -1.3), after: waiting))
        // The week turns, the number comes, the fitness reading goes instead.
        #expect(WeeklyAgeRhythm.isNews(estimate(week: 11, missing: .nights, counted: [.vo2Max]), after: waiting))
        #expect(WeeklyAgeRhythm.isNews(estimate(week: 10, early: true), after: waiting))
        #expect(WeeklyAgeRhythm.isNews(estimate(week: 10, missing: .cardioFitness, counted: [.sleepRHR]), after: waiting))
        // Another signal counts: the page's rows change.
        #expect(WeeklyAgeRhythm.isNews(estimate(week: 10, missing: .nights, counted: [.vo2Max, .sleepRegularity]), after: waiting))
    }
}
