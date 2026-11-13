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
}
