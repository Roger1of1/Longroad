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

    private static func steps(_ values: [Double], from back: Int = 1, isExcluded: Bool = false) -> [(back: Int, value: Double?, isExcluded: Bool)] {
        values.enumerated().map { (back: back + $0.offset, value: $0.element, isExcluded: isExcluded) }
    }

    private static func typical(_ values: [(back: Int, value: Double?, isExcluded: Bool)]) -> Double? {
        HomeUsuals.make(today: today, sleep: nil, steps: series(.steps, values)).steps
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

    @Test("A typical day is the median of the four weeks before today")
    func typicalDay() {
        let ordinary: [Double] = (0..<28).map { 5_000 + 100 * Double($0) }
        #expect(Self.typical(Self.steps(ordinary)) == 6_350)
        // Neither today's steps so far nor a day before the four weeks moves it.
        #expect(Self.typical(Self.steps(ordinary) + [(0, 200, false), (29, 40_000, false), (30, 40_000, false)]) == 6_350)
    }

    @Test("Two weeks of days, or none; travel and unwell days do not count")
    func enoughDays() {
        #expect(Self.typical(Self.steps(Array(repeating: 6_000, count: 14))) == 6_000)
        #expect(Self.typical(Self.steps(Array(repeating: 6_000, count: 13))) == nil)
        let away = Self.steps(Array(repeating: 19_000, count: 9), from: 15, isExcluded: true)
        #expect(Self.typical(Self.steps(Array(repeating: 6_000, count: 14)) + away) == 6_000)
        #expect(Self.typical(Self.steps(Array(repeating: 6_000, count: 13)) + away) == nil)
        #expect(Self.typical(Self.steps(Array(repeating: 6_000, count: 13)) + [(20, nil, false), (21, .nan, false)]) == nil)
    }
}
