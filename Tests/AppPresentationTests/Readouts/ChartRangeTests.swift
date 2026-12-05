import Foundation
import Testing
@testable import AppPresentation

/// The range choice of the Recovery chart: which nights, which dots, which axis days, and when a range is short. Pure types only:
/// also built and run in the cloud's probe package.
@Suite("ChartRange: window, dots, axis days, short ranges")
struct ChartRangeTests {

    @Test("The three ranges, 28 the default")
    func ranges() {
        #expect(ChartRange.allCases.map(\.nights) == [7, 28, 90])
        #expect(ChartRange.standard == .month)
    }

    @Test("The window is the last nights, or all of them when fewer exist")
    func window() {
        #expect(ChartRange.week.window(count: 28) == 21..<28)
        #expect(ChartRange.month.window(count: 28) == 0..<28)
        #expect(ChartRange.quarter.window(count: 90) == 0..<90)
        #expect(ChartRange.quarter.window(count: 120) == 30..<120)
        #expect(ChartRange.quarter.window(count: 12) == 0..<12)
        #expect(ChartRange.week.window(count: 0) == 0..<0)
    }

    @Test("A range is short when fewer nights exist than it asks for")
    func short() {
        #expect(ChartRange.quarter.isShort(count: 12))
        #expect(ChartRange.quarter.shown(count: 12) == 12)
        #expect(!ChartRange.quarter.isShort(count: 90))
        #expect(!ChartRange.week.isShort(count: 7))
        #expect(ChartRange.month.isShort(count: 27))
        #expect(ChartRange.month.shown(count: 27) == 27)
    }

    @Test("Only a range longer than what is loaded needs a longer series")
    func lazyLoad() {
        #expect(!ChartRange.week.needsLongerSeries(loaded: 28))
        #expect(!ChartRange.month.needsLongerSeries(loaded: 28))
        #expect(ChartRange.quarter.needsLongerSeries(loaded: 28))
        #expect(!ChartRange.quarter.needsLongerSeries(loaded: 90))
    }

    @Test("28 nights keep every dot; 90 thin to at most 45 and keep the latest night")
    func dots() {
        #expect(ChartRange.dotIndices(count: 28) == Array(0..<28))
        #expect(ChartRange.dotIndices(count: 7) == Array(0..<7))
        #expect(ChartRange.dotIndices(count: 45) == Array(0..<45))
        let thinned: [Int] = ChartRange.dotIndices(count: 90)
        #expect(thinned.count <= ChartRange.maxDots)
        #expect(thinned.last == 89)
        #expect(thinned == thinned.sorted())
        #expect(thinned == Array(stride(from: 1, through: 89, by: 2)))
        #expect(ChartRange.dotIndices(count: 0) == [])
        #expect(ChartRange.dotIndices(count: 10, maxDots: 0) == Array(0..<10))
    }

    @Test("The axis days: first, middle and last; fewer for tiny ranges")
    func axis() {
        let picks: [ChartRange.AxisPick] = ChartRange.axisPicks(count: 28)
        #expect(picks == [
            ChartRange.AxisPick(index: 0, place: .leading), ChartRange.AxisPick(index: 14, place: .center),
            ChartRange.AxisPick(index: 27, place: .trailing),
        ])
        #expect(ChartRange.axisPicks(count: 2) == [
            ChartRange.AxisPick(index: 0, place: .leading), ChartRange.AxisPick(index: 1, place: .trailing),
        ])
        #expect(ChartRange.axisPicks(count: 1) == [ChartRange.AxisPick(index: 0, place: .center)])
        #expect(ChartRange.axisPicks(count: 0) == [])
    }

    // MARK: - Nights with values (outside review A-4)

    @Test("A series with a point every day, the first 78 of 90 empty: 90 draws the last 12, and the stamp says 12 of 90")
    func leadingEmptyNights() {
        let hasData: [Bool] = Array(repeating: false, count: 78) + Array(repeating: true, count: 12)
        let drawn: Range<Int> = ChartRange.quarter.drawn(hasData: hasData)
        #expect(drawn == 78..<90)
        #expect(ChartRange.quarter.stamp(valued: drawn.count, longSeries: .read) == .partial(valued: 12))
        // 28 of the same nights: the last 28 hold the 12 as well.
        let month: Range<Int> = ChartRange.month.drawn(hasData: hasData)
        #expect(month == 78..<90)
        #expect(ChartRange.month.stamp(valued: month.count, longSeries: .notNeeded) == .partial(valued: 12))
    }

    @Test("Empty nights after the first with data are gaps and stay; a range with no data draws nothing")
    func gapsStay() {
        let hasData: [Bool] = [false, false, true, false, true, true, false]
        #expect(ChartRange.week.drawn(hasData: hasData) == 2..<7)
        #expect(ChartRange.week.drawn(hasData: Array(repeating: false, count: 7)).isEmpty)
        #expect(ChartRange.week.drawn(hasData: []).isEmpty)
        // The window comes first: a night with data before the last 7 does not widen it.
        #expect(ChartRange.week.drawn(hasData: [true] + Array(repeating: false, count: 8) + [true]) == 9..<10)
    }

    @Test("A full range shows its span; nights without a value of their own make it partial")
    func spanOrPartial() {
        #expect(ChartRange.month.stamp(valued: 28, longSeries: .notNeeded) == .span)
        #expect(ChartRange.month.stamp(valued: 25, longSeries: .notNeeded) == .partial(valued: 25))
        #expect(ChartRange.quarter.stamp(valued: 90, longSeries: .read) == .span)
    }

    @Test("While the 90 nights are read the stamp says so, and if they cannot be read it says what is shown, never 28 of 90")
    func longSeriesStates() {
        #expect(ChartRange.quarter.stamp(valued: 28, longSeries: .reading) == .reading)
        #expect(ChartRange.quarter.stamp(valued: 20, longSeries: .unavailable) == .unavailable(shown: 20))
    }
}
