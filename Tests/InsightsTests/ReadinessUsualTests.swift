import Foundation
import Testing
import VitalsCore
@testable import Insights

/// The one rule for how far the week's nights stand from the person's usual (25 December 2026, D-UI-25).
@Suite("The week's recovery beside the usual")
struct ReadinessUsualTests {

    private func summary(week: Double?, usual: Double?, halfWidth: Double = 0.06) -> ReadinessSummary {
        let band: ClosedRange<Double>? = usual.map { (log($0) - halfWidth)...(log($0) + halfWidth) }
        return ReadinessSummary(
            displayTier: .care, sustainedTier: .care, rawTier: .care, displayAdjustment: nil, bandPosition: nil,
            rolling7LnRMSSD: week.map { log($0) }, band: band, contributors: [], driver: .noClearDriver, tierChange: nil
        )
    }

    @Test("44 ms over a week beside a usual 50 is 12% below, 54.5 is 9% above; how wide the usual range is changes nothing")
    func share() throws {
        for halfWidth: Double in [0.06, 0.3] {
            let below: Double = try #require(summary(week: 44, usual: 50, halfWidth: halfWidth).shareOffUsual())
            #expect(abs(below + 0.12) < 1e-9)
            let above: Double = try #require(summary(week: 54.5, usual: 50, halfWidth: halfWidth).shareOffUsual())
            #expect(abs(above - 0.09) < 1e-9)
        }
        #expect(summary(week: 44, usual: 50).percentOffUsual() == -12)
        #expect(summary(week: 54.5, usual: 50).percentOffUsual() == 9)
        #expect(summary(week: 50, usual: 50).percentOffUsual() == 0)
    }

    @Test("Whole per cent by the nearest one: 47.7 beside 50 is already the least that is printed, 47.8 is as usual")
    func leastPrinted() throws {
        #expect(summary(week: 47.7, usual: 50).percentOffUsual() == -ReadinessSummary.leastPercentOffUsual)
        let nearer: Int = try #require(summary(week: 47.8, usual: 50).percentOffUsual())
        #expect(abs(nearer) < ReadinessSummary.leastPercentOffUsual)
    }

    @Test("The report's own band is the usual; the series' band stands in only while the report has none")
    func bandFallback() {
        let series: ClosedRange<Double> = log(40.0) - 0.1...log(40.0) + 0.1
        #expect(summary(week: 44, usual: 50).percentOffUsual(bandFallback: series) == -12)
        #expect(summary(week: 44, usual: nil).percentOffUsual(bandFallback: series) == 10)
    }

    @Test("No number without the week's mean, without a usual, or from numbers that are none")
    func none() {
        #expect(summary(week: nil, usual: 50).shareOffUsual() == nil)
        #expect(summary(week: 44, usual: nil).shareOffUsual() == nil)
        #expect(summary(week: 44, usual: nil).percentOffUsual() == nil)
        #expect(summary(week: .infinity, usual: 50).shareOffUsual() == nil)
        #expect(summary(week: .nan, usual: 50).percentOffUsual() == nil)
    }
}
