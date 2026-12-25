import Foundation
import Insights
import Testing
@testable import AppPresentation

/// The body-age page's chart in numbers (D-UI-25, 25 December 2026): one line through the weekly body ages, one dashed line at the
/// real age, and nothing when there is no line to draw.
@Suite("Readouts: the body-age chart's line (WeeklyAgeLine)")
struct WeeklyAgeLineTests {

    /// A weekly series, seven days apart, ending on `ReadoutFixtures.today`; nil: a week without a shown difference.
    private func series(_ differences: [Double?], annotations: [AnnotationKind] = []) -> MetricSeries {
        let today: LocalDay = ReadoutFixtures.today
        let points: [SeriesPoint] = differences.enumerated().map { index, difference in
            SeriesPoint(
                day: today.adding(days: 7 * (index + 1 - differences.count)), value: difference, rolling7: nil, lnValue: nil, band: nil,
                uncertainty: nil, outlier: nil, excludedFromBaseline: false, source: nil, deviceEpoch: 0, annotationIDs: []
            )
        }
        return MetricSeries(
            metric: .bodyAge, style: MetricStyleCatalog.style(for: .bodyAge), days: today.adding(days: -84)...today, points: points,
            annotations: annotations.map { SeriesAnnotation(id: $0.rawValue, kind: $0, days: today...today, detailKey: nil) },
            summary: SeriesSummary(
                latestWeekMean: nil, previousFourWeekMean: nil, change: nil, verdict: .notEnoughChangeToCall, validDays: points.count, coverage: 1
            )
        )
    }

    @Test("Each week is the real age plus that week's difference, so the line ends at the number on the page")
    func weeks() throws {
        let line = try #require(WeeklyAgeLine.make(series: series([1, nil, 0, -2, -3]), actualAge: 36))
        #expect(line.weeks.map(\.years) == [37, 36, 34, 33], "a week without a number is left out")
        #expect(line.weeks.last?.day == ReadoutFixtures.today && line.actualAge == 36)
        #expect(line.weeks.last?.years == BodyAgeFigures(actualAge: 36, delta: -3, weekIndex: 1).point)
        #expect(line.weeks.map(line.place) == [0, 0.5, 0.75, 1], "each week at its day: the one left out leaves its gap")
    }

    @Test("No line without a birthday, without a series, or with fewer than two weeks")
    func noLine() {
        #expect(WeeklyAgeLine.make(series: series([-1, -2]), actualAge: nil) == nil)
        #expect(WeeklyAgeLine.make(series: nil, actualAge: 36) == nil)
        #expect(WeeklyAgeLine.make(series: series([]), actualAge: 36) == nil)
        #expect(WeeklyAgeLine.make(series: series([nil, -2]), actualAge: 36) == nil)
        #expect(WeeklyAgeLine.make(series: series([-2, -2]), actualAge: 36) != nil)
    }

    /// "From this formula on" under the chart is for someone whose earlier weeks were left out; to everybody else it would speak of a
    /// formula they never had.
    @Test("The line says that it begins with a new formula only when the series does")
    func newFormula() throws {
        let plain = try #require(WeeklyAgeLine.make(series: series([-2, -3], annotations: [.deviceChange, .travel]), actualAge: 36))
        #expect(!plain.beginsWithNewFormula)
        let updated = try #require(WeeklyAgeLine.make(series: series([-2, -3], annotations: [.travel, .formulaChange]), actualAge: 36))
        #expect(updated.beginsWithNewFormula && updated.weeks == plain.weeks)
    }

    /// The new number comes with the first settlement after the update, on any day of the week. That week has no line to say where it
    /// begins, so the page says under the number why it may have jumped; from the second week on the line says it.
    @Test("The first week of a new formula is told apart: from its later weeks, and from a person who has only had this one")
    func firstWeekOfANewFormula() {
        #expect(WeeklyAgeLine.isFirstWeekOfNewFormula(series([nil, -3], annotations: [.formulaChange])))
        #expect(!WeeklyAgeLine.isFirstWeekOfNewFormula(series([-3, -3], annotations: [.formulaChange])), "the line says it now")
        #expect(!WeeklyAgeLine.isFirstWeekOfNewFormula(series([-3], annotations: [.travel])), "a first number, and no older formula")
        #expect(!WeeklyAgeLine.isFirstWeekOfNewFormula(nil))
    }

    /// The words "Real age 36" stand between the dashed line and the plot's edge, which has to leave them room.
    @Test("The dashed line stands at least a sixth of the plot from its edges, whatever the weeks")
    func dashedLineKeepsRoom() throws {
        for differences: [Double?] in [[0, 0], [-3, -3], [4, 4], [-10, -2], [2, 12], [-6, 6], [-1, -2, -3]] {
            let line = try #require(WeeklyAgeLine.make(series: series(differences), actualAge: 36))
            let span: Double = line.domain.upperBound - line.domain.lowerBound
            #expect(span >= 6, "a flat line is not blown up: \(differences)")
            let place: Double = (36 - line.domain.lowerBound) / span
            #expect(place > 1.0 / 6 - 1e-9 && place < 5.0 / 6 + 1e-9, "\(differences): \(place)")
            #expect(line.weeks.allSatisfy { week in line.domain.contains(Double(week.years)) })
        }
    }

    @Test("The words stand over the dashed line, or under it when the first half of the weeks runs over it", arguments: [
        ([-1, -2, -3, -3], false), ([2, 3, 4, 4], true), ([0, 0, 0, 0], false), ([2, 1, 0, -1], true), ([1, 0, -1, -2], true),
        ([1, 0, -1, -2, -3], false), ([-2, -1, 1, 3], false),
    ] as [([Double], Bool)])
    func wordsKeepClearOfTheLine(_ differences: [Double], goUnder: Bool) throws {
        let line = try #require(WeeklyAgeLine.make(series: series(differences), actualAge: 36))
        #expect(line.wordsGoUnder == goUnder)
    }
}
