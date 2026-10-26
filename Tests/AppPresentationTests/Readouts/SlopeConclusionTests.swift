import Foundation
import Insights
import SceneEngine
import Testing
import VitalsCore
@testable import AppPresentation

/// The slope detail page's one-line conclusion (D-UI-14, mock E/F): which engine rule set today's slope, for every combination
/// of display tier, engine tier, display rule and position against the usual range that the readout can carry.
@Suite("Readouts: the slope's plain-words conclusion")
struct SlopeConclusionTests {

    private typealias Conclusion = SlopeReadout.Conclusion

    private static func conclusion(
        _ tier: StatusTier, sustained: StatusTier? = nil, adjustment: DisplayAdjustment? = nil, band: SlopeReadout.BandWord?,
        changedToday: Bool = false
    ) -> Conclusion? {
        SlopeReadout.conclusion(
            tier: tier, sustainedTier: sustained ?? tier, adjustment: adjustment, bandWord: band, changedToday: changedToday
        )
    }

    @Test("No display rule: inside and gentle, outside on the matching side, and the hysteresis margin each have their own case")
    func positionAgainstTheRange() {
        #expect(Self.conclusion(.steady, band: .within) == .inside(changedToday: false))
        #expect(Self.conclusion(.steady, band: .within, changedToday: true) == .inside(changedToday: true))
        #expect(Self.conclusion(.go, band: .above) == .outside(.above, changedToday: false))
        #expect(Self.conclusion(.care, band: .below, changedToday: true) == .outside(.below, changedToday: true))
        // The sustained band moves only 0.1 half-widths past an edge (SustainedBandState): gentle just outside, flat or uphill
        // just back inside.
        #expect(Self.conclusion(.steady, band: .above) == .nearEdge(slope: .gentle))
        #expect(Self.conclusion(.steady, band: .below) == .nearEdge(slope: .gentle))
        #expect(Self.conclusion(.go, band: .within) == .nearEdge(slope: .flat))
        #expect(Self.conclusion(.care, band: .within) == .nearEdge(slope: .uphill))
    }

    @Test("Steep without a display rule comes from the overnight layer, whatever the average does")
    func steepFromTheOvernightLayer() {
        for band in [SlopeReadout.BandWord.below, .within, .above] {
            #expect(Self.conclusion(.recover, band: band) == .sleepingHeartRate)
        }
        #expect(Self.conclusion(.recover, band: nil) == .sleepingHeartRate)
    }

    @Test("Display rules: low confidence and 'something may be off' hold the slope at gentle; a confirmed run sets steep")
    func displayRules() {
        #expect(Self.conclusion(.steady, sustained: .go, adjustment: .lowConfidence, band: .above) == .lowConfidence)
        #expect(Self.conclusion(.steady, sustained: .care, adjustment: .lowConfidence, band: .below) == .lowConfidence)
        #expect(Self.conclusion(.steady, sustained: .go, adjustment: .possibleOffSignal, band: .above) == .possiblyOff)
        #expect(Self.conclusion(.recover, sustained: .steady, adjustment: .possibleOffSignal, band: .within) == .offThisWeek)
        #expect(Self.conclusion(.recover, sustained: .go, adjustment: .possibleOffSignal, band: nil) == .offThisWeek)
    }

    @Test("Says nothing when the readout cannot support a sentence: no position, or a combination the rules cannot produce")
    func silentWhenUnsupported() {
        #expect(Self.conclusion(.steady, band: nil) == nil)
        #expect(Self.conclusion(.go, band: .below) == nil)
        #expect(Self.conclusion(.care, band: .above) == nil)
        #expect(Self.conclusion(.recover, sustained: .recover, adjustment: .lowConfidence, band: .below) == nil)
        #expect(Self.conclusion(.steady, sustained: .steady, adjustment: .lowConfidence, band: .within) == nil)
        #expect(Self.conclusion(.care, sustained: .care, adjustment: .possibleOffSignal, band: .below) == nil)
    }

    @Test("make carries the engine tier, the display rule and a change today from the report")
    func makeCarriesTheRules() throws {
        let plain = ReadoutFixtures.report(tier: .steady, bandPosition: -0.2)
        let readout = try #require(Self.reading(SlopeReadout.make(report: plain, sceneIsDashed: false, firstRun: false)))
        #expect(readout.sustainedTier == .steady && readout.displayAdjustment == nil && !readout.changedToday)
        #expect(readout.conclusion == .inside(changedToday: false))

        let held = Self.revised(plain, display: .steady, sustained: .go, adjustment: .lowConfidence, position: 1.4,
                                change: TierChange(from: .go, to: .steady, evaluableDaysHeld: 1))
        let heldReadout = try #require(Self.reading(SlopeReadout.make(report: held, sceneIsDashed: false, firstRun: false)))
        #expect(heldReadout.sustainedTier == .go && heldReadout.displayAdjustment == .lowConfidence && heldReadout.changedToday)
        #expect(heldReadout.conclusion == .lowConfidence)

        let lasting = Self.revised(plain, display: .care, sustained: .care, adjustment: nil, position: -1.6,
                                   change: TierChange(from: .steady, to: .care, evaluableDaysHeld: 3))
        let lastingReadout = try #require(Self.reading(SlopeReadout.make(report: lasting, sceneIsDashed: false, firstRun: false)))
        #expect(!lastingReadout.changedToday)
        #expect(lastingReadout.conclusion == .outside(.below, changedToday: false))
    }

    private static func reading(_ state: SlopeReadout.State) -> SlopeReadout? {
        if case .reading(let readout) = state { return readout }
        return nil
    }

    /// `report` with its readiness replaced (display and engine tier, display rule, band position, tier change).
    private static func revised(
        _ report: DailyReport, display: StatusTier, sustained: StatusTier, adjustment: DisplayAdjustment?, position: Double,
        change: TierChange?
    ) -> DailyReport {
        let base = report.readiness
        let readiness = ReadinessSummary(
            displayTier: display, sustainedTier: sustained, rawTier: sustained, displayAdjustment: adjustment, bandPosition: position,
            rolling7LnRMSSD: base?.rolling7LnRMSSD, band: base?.band, contributors: [], driver: .noClearDriver, tierChange: change
        )
        return report.revised(readiness: readiness, haze: report.haze, confidence: report.confidence, revision: report.revision)
    }
}
