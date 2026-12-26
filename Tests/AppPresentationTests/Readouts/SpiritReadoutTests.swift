import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import AppPresentation

/// The Energy readout (LP4 Step C, SceneEngine 3.11.0): it says what the figure's spirit draws now, from the drawn reading only.
@Suite("Readouts: Energy (SpiritReadout)")
struct SpiritReadoutTests {

    private typealias F = ReadoutFixtures

    private static func at(_ hours: Double) -> Date { F.now.addingTimeInterval(F.hours(hours)) }

    @Test("Reported: the band, the answer and its end; estimated: the band, the expired answer, the next change")
    func readings() {
        let reported = SpiritReading(source: .reported, band: .high, value: 5, observedAt: Self.at(-0.5), expiresAt: Self.at(2.5))
        #expect(SpiritReadout.make(reading: reported) == .reading(SpiritReadout(
            band: .high, source: .reported(value: 5, observedAt: Self.at(-0.5)), until: Self.at(2.5), heldBack: false
        )))
        let estimated = SpiritReading(
            source: .predicted, band: .low, observedAt: Self.at(-2), expiresAt: Self.at(3), noReport: .expired, lastReportAt: Self.at(-4)
        )
        #expect(SpiritReadout.make(reading: estimated) == .reading(SpiritReadout(
            band: .low, source: .estimated(lastAnswerAt: Self.at(-4)), until: Self.at(3), heldBack: false
        )))
    }

    @Test("Unknown is never steady: not noted, or expired with the answer's time; line art and no reading wait")
    func unknownAndWaiting() {
        #expect(SpiritReadout.make(reading: SpiritReading(source: .unknown, noReport: .notReported)) == .unknown(lastAnswerAt: nil))
        #expect(SpiritReadout.make(reading: SpiritReading(source: .unknown, noReport: .expired, lastReportAt: Self.at(-5)))
            == .unknown(lastAnswerAt: Self.at(-5)))
        #expect(SpiritReadout.make(reading: .notAssessed) == .waiting)
        #expect(SpiritReadout.make(snapshot: nil, at: F.now) == .waiting)
        #expect(SpiritReadout.make(snapshot: F.snapshot(), at: F.now) == .waiting, "a snapshot without a reading (legacy policy)")
    }

    @Test("Strain day: the drawn band is the ceiling and the readout says it is held back")
    func heldBack() {
        let capped = SpiritReading(source: .reported, band: .high, value: 5, observedAt: Self.at(-1), expiresAt: Self.at(2))
            .capped(at: SceneConstants.Scene.CurrentEnergy.strainCeiling)
        guard case .reading(let readout) = SpiritReadout.make(reading: capped) else {
            Issue.record("expected a reading")
            return
        }
        #expect(readout.band == .steady && readout.heldBack)
        #expect(readout.ownBand == .high, "what they said, which the words keep")
        let free = SpiritReading(source: .reported, band: .low, value: 2, observedAt: Self.at(-1), expiresAt: Self.at(2))
            .capped(at: SceneConstants.Scene.CurrentEnergy.strainCeiling)
        #expect(SpiritReadout.make(reading: free) == .reading(SpiritReadout(
            band: .low, source: .reported(value: 2, observedAt: Self.at(-1)), until: Self.at(2), heldBack: false
        )))
    }

    /// `ownBand` rests on it: the readout does not hand on the band that was lowered.
    @Test("Only the highest band stands over the ceiling of a strain day")
    func onlyHighIsLowered() {
        for band in SpiritBand.allCases {
            let reading = SpiritReading(source: .reported, band: band, value: 3, observedAt: Self.at(-1), expiresAt: Self.at(2))
                .capped(at: SceneConstants.Scene.CurrentEnergy.strainCeiling)
            guard case .reading(let readout) = SpiritReadout.make(reading: reading) else {
                Issue.record("expected a reading")
                continue
            }
            #expect(readout.ownBand == band && readout.heldBack == (band == .high))
        }
    }

    @Test("From the drawn snapshot: the answer until it expires, then the body's estimate (the picture is the referee)")
    func followsTheDrawnSnapshot() {
        let report = CurrentEnergyReport(
            value: 1, observedAt: Self.at(-0.5), availableAt: Self.at(-0.5), surface: "app", questionVersion: 1, recordID: "r1"
        )
        let inputs = CurrentEnergyInputs(
            reports: [report], knownSleepStarts: [], horizon: Self.at(18),
            predicted: [SpiritTransition(at: Self.at(-3), band: .high), SpiritTransition(at: Self.at(4), band: .steady)]
        )
        let base = F.snapshot().base
        let drawn = inputs.drawnReading(at: F.now)
        let snapshot = SceneSnapshot(
            base: SceneParameters(
                slopeTier: base.slopeTier, position: base.position, projectedPosition: base.projectedPosition, weather: base.weather,
                body: base.body, spirit: drawn.spirit, posture: base.posture, keyframePhase: base.keyframePhase, sketch: base.sketch,
                figureOpacity: base.figureOpacity, subtitle: base.subtitle, ageLine: base.ageLine, sceneVersion: base.sceneVersion,
                spiritReading: drawn
            ),
            generatedAt: F.now, weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil, eveningSubtitle: nil,
            currentEnergyInputs: inputs
        )
        guard case .reading(let now) = SpiritReadout.make(snapshot: snapshot, at: F.now),
              case .reading(let later) = SpiritReadout.make(snapshot: snapshot, at: Self.at(3)) else {
            Issue.record("expected readings")
            return
        }
        #expect(now.band == .drained && now.source == .reported(value: 1, observedAt: Self.at(-0.5)) && now.until == Self.at(2.5))
        #expect(later.band == .high && later.source == .estimated(lastAnswerAt: Self.at(-0.5)) && later.until == Self.at(4))
    }
}
