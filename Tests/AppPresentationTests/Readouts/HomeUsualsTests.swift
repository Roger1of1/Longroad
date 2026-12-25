import AppCore
import AppPresentation
import Foundation
import Insights
import Testing
import VitalsCore

/// The usual night and the typical day behind Home's facts (D-UI-25, 25 December 2026).
struct HomeUsualsTests {

    private static let today = ReadoutFixtures.today

    private static func series(
        _ metric: MetricID, _ values: [(back: Int, value: Double?, isExcluded: Bool)], usual: Double? = nil
    ) -> MetricSeries {
        let points: [SeriesPoint] = values.sorted { $0.back > $1.back }.map { entry in
            SeriesPoint(
                day: today.adding(days: -entry.back), value: entry.value, rolling7: nil, lnValue: nil, band: nil, uncertainty: nil,
                outlier: nil, excludedFromBaseline: entry.isExcluded, source: .appleWatch, deviceEpoch: 0, annotationIDs: []
            )
        }
        let summary = SeriesSummary(
            latestWeekMean: nil, previousFourWeekMean: usual, change: nil, verdict: .notEnoughChangeToCall, validDays: points.count, coverage: 1
        )
        return MetricSeries(
            metric: metric, style: MetricStyleCatalog.style(for: metric),
            days: today.adding(days: -40)...today, points: points, annotations: [], summary: summary
        )
    }

    @Test("The usual night is the week tab's: the sleep series' own summary, or nothing")
    func usualNight() {
        let night = Self.series(.sleepDuration, [(1, 5.8, false)], usual: 7.6)
        let usuals = HomeUsuals.make(today: Self.today, sleep: night, steps: nil)
        #expect(usuals.sleepHours == 7.6 && usuals.steps == nil)
        #expect(NotebookWeek.make(today: Self.today, tiers: [:], sleep: night, steps: nil).sleep?.usual == usuals.sleepHours)
        for none in [nil, 0, -.infinity] as [Double?] {
            #expect(HomeUsuals.make(today: Self.today, sleep: Self.series(.sleepDuration, [], usual: none), steps: nil).sleepHours == nil)
        }
        #expect(HomeUsuals.make(today: Self.today, sleep: nil, steps: nil).sleepHours == nil)
    }

    @Test("The typical day is the rule the widget's line goes by too (`TypicalSteps`, with its own tests in AppCore)")
    func typicalDay() {
        let days = Self.series(.steps, (0..<28).map { (back: 1 + $0, value: 5_000 + 100 * Double($0), isExcluded: false) })
        #expect(HomeUsuals.make(today: Self.today, sleep: nil, steps: days).steps == 6_350)
        #expect(TypicalSteps.of(days, today: Self.today) == 6_350)
    }
}
