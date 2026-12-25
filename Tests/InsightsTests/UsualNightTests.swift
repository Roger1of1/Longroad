import Foundation
import Testing
import VitalsCore
@testable import Insights

/// The one rule for the person's usual night (25 December 2026, D-UI-25).
@Suite("The usual night")
struct UsualNightTests {

    private let today = LocalDay(year: 2026, month: 12, day: 25)

    /// A sleep series over the usual's own days, `value` hours on the night `back` nights before `today`.
    private func series(_ value: (Int) -> Double?) -> MetricSeries {
        let days: ClosedRange<LocalDay> = UsualNight.days(today: today)
        let count: Int = LocalDay.days(from: days.lowerBound, to: days.upperBound) + 1
        let points: [SeriesPoint] = (0..<count).map { index in
            let day: LocalDay = days.lowerBound.adding(days: index)
            return SeriesPoint(
                day: day, value: value(LocalDay.days(from: day, to: today)), rolling7: nil, lnValue: nil, band: nil, uncertainty: nil,
                outlier: nil, excludedFromBaseline: false, source: nil, deviceEpoch: 0, annotationIDs: []
            )
        }
        return MetricSeries(
            metric: .sleepDuration, style: MetricStyleCatalog.style(for: .sleepDuration), days: days, points: points, annotations: [],
            summary: SeriesSummarizer.summary(metric: .sleepDuration, points: points, days: days, deviceChanges: [])
        )
    }

    @Test("The four weeks before the latest one: a bad week, last night with it, is not what it is measured against")
    func theWeeksBeforeTheLatest() throws {
        let days = UsualNight.days(today: today)
        #expect(days.upperBound == today.adding(days: -1), "last night began yesterday evening")
        #expect(LocalDay.days(from: days.lowerBound, to: days.upperBound) + 1 == UsualNight.lookbackDays + 1)
        let hours: Double = try #require(UsualNight(sleep: series { back in back <= 7 ? 5 : 7.6 }).hours)
        #expect(abs(hours - 7.6) < 1e-9)
    }

    @Test("None without a night before the latest week, and none from a mean that is no time asleep")
    func none() {
        #expect(UsualNight(sleep: series { back in back <= 7 ? 7 : nil }).hours == nil)
        #expect(UsualNight(sleep: series { _ in nil }).hours == nil)
        #expect(UsualNight(sleep: series { _ in 0 }).hours == nil)
    }
}
