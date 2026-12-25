import ActionEngine
import Foundation
import Insights
import Testing
import VitalsCore
@testable import AppCore

/// The steps of a typical day, one rule for Home and the Home Screen widget (25 December 2026, D-UI-25). Pure: it runs on Linux too.
@Suite("The steps of a typical day")
struct TypicalStepsTests {

    private static let today = LocalDay(year: 2026, month: 12, day: 25)

    private struct Entry {
        var back: Int
        var value: Double?
        var isExcluded = false
        var outlier: OutlierReason?
    }

    private static func series(_ entries: [Entry]) -> MetricSeries {
        let points: [SeriesPoint] = entries.sorted { $0.back > $1.back }.map { entry in
            SeriesPoint(
                day: today.adding(days: -entry.back), value: entry.value, rolling7: nil, lnValue: nil, band: nil, uncertainty: nil,
                outlier: entry.outlier, excludedFromBaseline: entry.isExcluded, source: .appleWatch, deviceEpoch: 0, annotationIDs: []
            )
        }
        let summary = SeriesSummary(
            latestWeekMean: nil, previousFourWeekMean: nil, change: nil, verdict: .notEnoughChangeToCall, validDays: points.count, coverage: 1
        )
        return MetricSeries(
            metric: .steps, style: MetricStyleCatalog.style(for: .steps), days: today.adding(days: -40)...today, points: points,
            annotations: [], summary: summary
        )
    }

    private static func days(_ values: [Double?], from back: Int = 1, isExcluded: Bool = false) -> [Entry] {
        values.enumerated().map { Entry(back: back + $0.offset, value: $0.element, isExcluded: isExcluded) }
    }

    private static func typical(_ entries: [Entry]) -> Double? {
        TypicalSteps.of(series(entries), today: today)
    }

    @Test("The median of the four weeks before today: neither today's steps so far nor an older day moves it")
    func fourWeeks() {
        let ordinary: [Double?] = (0..<28).map { 5_000 + 100 * Double($0) }
        #expect(Self.typical(Self.days(ordinary)) == 6_350)
        let around: [Entry] = [Entry(back: 0, value: 200), Entry(back: 29, value: 40_000), Entry(back: 30, value: 40_000)]
        #expect(Self.typical(Self.days(ordinary) + around) == 6_350)
    }

    @Test("From two weeks of days up; days of travel or unwell, days left out for the heat and days without a number do not count")
    func enoughDays() {
        let enough: [Double?] = Array(repeating: 6_000, count: 14)
        let tooFew: [Double?] = Array(repeating: 6_000, count: 13)
        #expect(Self.typical(Self.days(enough)) == 6_000)
        #expect(Self.typical(Self.days(tooFew)) == nil)
        #expect(TypicalSteps.of(nil, today: Self.today) == nil)
        let away: [Entry] = Self.days(Array(repeating: 19_000, count: 9), from: 15, isExcluded: true)
        #expect(Self.typical(Self.days(enough) + away) == 6_000)
        #expect(Self.typical(Self.days(tooFew) + away) == nil)
        let none: [Entry] = [
            Entry(back: 20, value: nil), Entry(back: 21, value: .nan), Entry(back: 22, value: 6_000, outlier: .heatExcluded),
        ]
        #expect(Self.typical(Self.days(tooFew) + none) == nil)
    }

    @Test("The steps behind a walk: only where they gave it its length, and are under the goal")
    func behindWalk() throws {
        let steps = try #require(TypicalSteps.behindWalk(minutes: 25, typical: 5_640, ageYears: 41))
        #expect(steps.typical == 5_600 && steps.goal == 8_000)
        // The first months' 25 minutes, for someone whose own steps would give 40.
        #expect(TypicalSteps.behindWalk(minutes: 25, typical: 4_000, ageYears: 41) == nil)
        // At the goal the walk is the shortest there is, and the steps explain nothing.
        #expect(ActionParameterCalculator.walkMinutes(typicalSteps: 8_500, ageYears: 41) == 15)
        #expect(TypicalSteps.behindWalk(minutes: 15, typical: 8_500, ageYears: 41) == nil)
        // From sixty the goal is another one.
        #expect(TypicalSteps.behindWalk(minutes: 20, typical: 4_000, ageYears: 65)?.goal == 6_000)
        #expect(TypicalSteps.behindWalk(minutes: 25, typical: nil, ageYears: 41) == nil)
        #expect(TypicalSteps.behindWalk(minutes: 25, typical: 5_640, ageYears: nil) == nil)
    }
}
