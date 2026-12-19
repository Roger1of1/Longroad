import Foundation
import Testing
@testable import AppPresentation

/// The rules behind reading a chart with a finger: where a touch lands on the plot, the nearest point, whether a drag is a
/// scrub, and the readout's side. Pure types only: also built and run in the cloud's probe package.
@Suite("ChartScrub: touch fraction, nearest point, sideways only, readout side")
struct ChartScrubTests {

    @Test("A touch maps to a fraction of the plot and is kept inside it")
    func fractionOfTouch() {
        #expect(ChartScrub.fraction(ofX: 50, plotMinX: 0, plotWidth: 100) == 0.5)
        #expect(ChartScrub.fraction(ofX: 28, plotMinX: 28, plotWidth: 300) == 0)
        #expect(ChartScrub.fraction(ofX: -40, plotMinX: 28, plotWidth: 300) == 0)
        #expect(ChartScrub.fraction(ofX: 900, plotMinX: 28, plotWidth: 300) == 1)
        #expect(ChartScrub.fraction(ofX: 10, plotMinX: 0, plotWidth: 0) == 0)
        #expect(ChartScrub.fraction(ofX: .nan, plotMinX: 0, plotWidth: 100) == 0)
    }

    @Test("The nearest point of evenly spaced nights")
    func nearestEven() {
        let positions: [Double] = ChartScrub.evenPositions(count: 5)
        #expect(positions == [0, 0.25, 0.5, 0.75, 1])
        #expect(ChartScrub.nearestIndex(to: 0, in: positions) == 0)
        #expect(ChartScrub.nearestIndex(to: 0.12, in: positions) == 0)
        #expect(ChartScrub.nearestIndex(to: 0.13, in: positions) == 1)
        #expect(ChartScrub.nearestIndex(to: 0.99, in: positions) == 4)
        #expect(ChartScrub.nearestIndex(to: 0.375, in: positions) == 1)
    }

    @Test("The nearest point of uneven moments, and the degenerate cases")
    func nearestUneven() {
        let positions: [Double] = [0, 0.1, 0.8, 1]
        #expect(ChartScrub.nearestIndex(to: 0.4, in: positions) == 1)
        #expect(ChartScrub.nearestIndex(to: 0.5, in: positions) == 2)
        #expect(ChartScrub.nearestIndex(to: 0.5, in: []) == nil)
        #expect(ChartScrub.nearestIndex(to: .nan, in: positions) == nil)
        #expect(ChartScrub.evenPositions(count: 0) == [])
        #expect(ChartScrub.evenPositions(count: 1) == [0.5])
        #expect(ChartScrub.nearestIndex(to: 0.9, in: [0.5]) == 0)
    }

    @Test("Only a clearly sideways drag is a scrub")
    func scrubNeedsSideways() {
        #expect(ChartScrub.isScrub(dx: 30, dy: 4))
        #expect(ChartScrub.isScrub(dx: -30, dy: 10))
        #expect(!ChartScrub.isScrub(dx: 6, dy: 30))
        #expect(!ChartScrub.isScrub(dx: 20, dy: 20))
        #expect(!ChartScrub.isScrub(dx: 0, dy: 0))
    }

    @Test("The readout keeps clear of the plot's edges")
    func readoutSide() {
        #expect(ChartScrub.readoutSide(at: 0) == .trailing)
        #expect(ChartScrub.readoutSide(at: 0.21) == .trailing)
        #expect(ChartScrub.readoutSide(at: 0.5) == .center)
        #expect(ChartScrub.readoutSide(at: 0.77) == .center)
        #expect(ChartScrub.readoutSide(at: 0.8) == .leading)
        #expect(ChartScrub.readoutSide(at: 1) == .leading)
    }
}
