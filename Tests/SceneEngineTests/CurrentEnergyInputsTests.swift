import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// The current-energy inputs a snapshot carries (31 October 2026, LP4 Step C evidence): the composer's reading and the snapshot's
/// agree, nothing drawn changes, older snapshots decode, and a reading taken at a check-in's opening reads only what the drawn
/// snapshot knew. Fixtures: `GoldenDay` / `EnergyFixtures` (+8 h, habitual wake 07:00).
@Suite("LP4: the current-energy inputs in the snapshot")
struct CurrentEnergyInputsTests {

    private typealias F = EnergyFixtures

    /// The predicted timeline of a typical 8 h night (07:00 high, 12:55 steady, 17:55 high, 18:20 steady, 20:00 low, 21:15 drained).
    private static let predicted = CurrentEnergyPolicy.predictedTimeline(
        from: F.at(7), until: F.at(24), inputs: GoldenDay.inputs(), parameters: .initial
    )

    /// Composer inputs at `now` as `SceneService` builds them (horizon of `now`).
    private static func inputs(
        reports: [CurrentEnergyReport] = [], sleeps: [Date] = [], now: Date, hasSleepRecord: Bool = true
    ) -> SceneInputs {
        SceneFixtures.inputs(
            facts: SceneFixtures.facts(hasSleepRecord: hasSleepRecord), now: now, currentEnergy: reports, knownSleepStarts: sleeps,
            spiritHorizon: F.horizon(after: now), predictedSpirit: predicted
        )
    }

    /// The snapshot `SceneService` writes for `inputs` (weather timeline of the same day), with or without the energy inputs.
    private static func snapshot(_ inputs: SceneInputs, carrying: Bool = true) -> SceneSnapshot {
        SceneSnapshot(
            base: SceneComposer.compose(inputs), generatedAt: inputs.now, weatherTimeline: GoldenDay.timeline(GoldenDay.inputs()),
            postureTimeline: [], eveningEntryAt: F.at(20), ageLineUntil: nil, eveningSubtitle: nil,
            currentEnergyInputs: carrying ? CurrentEnergyInputs(inputs) : nil
        )
    }

    @Test("The rules the shadow reading is recorded under: version 2 is these values (bump it when one changes)")
    func rulesVersionPinsTheRules() {
        typealias Rules = SceneConstants.Scene.CurrentEnergy
        #expect(Rules.rulesVersion == 2, "2: the second version of the energy question, 25 December 2026")
        #expect(Rules.validity == 3 * 3_600 && Rules.correctionWindow == 5 * 60 && Rules.drainedThetaOffset == 0.08)
        #expect(Rules.questionVersions == 1...2 && CurrentEnergyPolicy.fallback == .predicted && SceneConstants.Scene.horizonHour == 4)
        #expect((0...6).map { SpiritBand(energy: $0) } == [nil, .drained, .low, .steady, .high, .high, nil])
    }

    @Test("The snapshot's reading at its own time is the composer's, with the prediction gated by the sky; and `predictedBand` alone")
    func readingMatchesTheComposer() {
        let cases: [SceneInputs] = [
            Self.inputs(reports: [F.report(2, at: 9)], now: F.at(10)),                              // reported
            Self.inputs(reports: [F.report(2, at: 6.5)], now: F.at(10)),                            // expired → predicted
            Self.inputs(now: F.at(14, 30)),                                                         // predicted, the dip
            Self.inputs(reports: [F.report(4, at: 9)], now: F.at(10), hasSleepRecord: false),       // reported, blank sky
            Self.inputs(now: F.at(10), hasSleepRecord: false),                                      // unknown: no sky, no prediction
            Self.inputs(reports: [F.report(5, at: 9)], sleeps: [F.at(9.5)], now: F.at(10)),         // cut by a recorded nap
        ]
        for inputs in cases {
            let snapshot = Self.snapshot(inputs)
            #expect(snapshot.spiritReading(at: inputs.now) == SceneComposer.spiritReading(inputs))
            #expect(CurrentEnergyInputs(inputs).reading(at: inputs.now) == SceneComposer.spiritReading(inputs))
        }
        #expect(CurrentEnergyInputs(Self.inputs(now: F.at(10), hasSleepRecord: false)).predicted.isEmpty, "gated like the sky")
        #expect(Self.snapshot(cases[4]).spiritReading(at: F.at(10)) == SpiritReading(source: .unknown, noReport: .notReported))

        // The body's prediction whatever the answers: high at 10:00 even while an answer of 2 is valid; nil before the wake time.
        let answered = CurrentEnergyInputs(cases[0])
        #expect(answered.reading(at: F.at(10)).band == .low && answered.predictedBand(at: F.at(10)) == .high)
        #expect(answered.predictedBand(at: F.at(14, 30)) == .steady && answered.predictedBand(at: F.at(6)) == nil)
        #expect(CurrentEnergyInputs(cases[4]).predictedBand(at: F.at(10)) == nil)
        #expect(answered.reading(at: F.at(10), fallback: .unknown).source == .reported)
        #expect(CurrentEnergyInputs(cases[2]).reading(at: F.at(14, 30), fallback: .unknown).source == .unknown)
    }

    @Test("Nothing drawn changes: the expansion is identical with and without the inputs; copies carry them")
    func notDrawn() {
        let inputs = Self.inputs(reports: [F.report(1, at: 9.5)], now: F.at(10))
        let carrying = Self.snapshot(inputs)
        let bare = Self.snapshot(inputs, carrying: false)
        #expect(carrying.base == bare.base)
        #expect(
            SceneTimelineBuilder.entries(snapshot: carrying, from: F.at(10), until: F.at(28))
                == SceneTimelineBuilder.entries(snapshot: bare, from: F.at(10), until: F.at(28))
        )
        #expect(carrying.base.spirit == SpiritMapper.spirit(for: .steady), "under .morningTier spirit is still the tier's")
        let copy = carrying.replacing(base: carrying.base, ageLineUntil: F.at(10.1))
        #expect(copy.currentEnergyInputs == carrying.currentEnergyInputs && copy.ageLineUntil == F.at(10.1))
    }

    @Test("Coding: round trip; a snapshot without inputs writes no key; one stored before decodes as not recorded")
    func coding() throws {
        let inputs = Self.inputs(reports: [F.report(3, at: 9), F.report(5, at: 9.5)], sleeps: [F.at(8.5)], now: F.at(10))
        let carrying = Self.snapshot(inputs)
        let data = try SceneSnapshotCodec.encode(carrying)
        #expect(try SceneSnapshotCodec.decode(data) == carrying)
        #expect(String(decoding: data, as: UTF8.self).contains(#""currentEnergyInputs":{"#))
        let bare = Self.snapshot(inputs, carrying: false)
        let bareData = try SceneSnapshotCodec.encode(bare)
        #expect(!String(decoding: bareData, as: UTF8.self).contains("currentEnergyInputs"), "nil adds no key: older bytes unchanged")
        let decoded = try SceneSnapshotCodec.decode(bareData)
        #expect(decoded.currentEnergyInputs == nil && decoded.spiritReading(at: F.at(10)) == nil)
        #expect(decoded == bare)
    }

    @Test("At a check-in's opening: the drawn snapshot's reading excludes the answer being given and anything recorded later")
    func openingReadsOnlyTheDrawnSnapshot() {
        // Drawn: composed at 10:00 with an answer of 5 at 09:00. The check-in opens at 10:20 and is answered with 1 at 10:21.
        let drawn = Self.snapshot(Self.inputs(reports: [F.report(5, at: 9)], now: F.at(10)))
        let opening = F.at(10, 20)
        let shown = drawn.spiritReading(at: opening)
        #expect(shown == SpiritReading(source: .reported, band: .high, value: 5, observedAt: F.at(9), expiresAt: F.at(12)))

        // After the answer the app refreshes; a nap 09:30–09:50 also reached the store by 10:30. Those later inputs, read at the
        // opening instant, would still leave out the 10:21 answer (not yet observed) but would cut the 09:00 answer at 09:30:
        // look-ahead the drawn snapshot cannot have.
        let answer = F.report(1, at: F.at(10, 21))
        let later = Self.inputs(reports: [F.report(5, at: 9), answer], sleeps: [F.at(9.5)], now: F.at(10.5))
        let recomputed = CurrentEnergyInputs(later).reading(at: opening)
        #expect(recomputed.source == .predicted && recomputed.noReport == .expired, "the later nap reaches back")
        #expect(recomputed.value != 1 && shown?.value != 1, "the answer being given is in neither")
        // Once answered, the next opening reads it.
        #expect(Self.snapshot(later).spiritReading(at: F.at(10, 40))?.value == 1)
        // A report not yet available at the opening is never read, even if it was observed earlier (a delayed surface).
        let delayed = F.report(2, at: F.at(10, 10), available: F.at(10, 30))
        let withDelayed = Self.snapshot(Self.inputs(reports: [F.report(5, at: 9), delayed], now: F.at(10, 30)))
        #expect(withDelayed.spiritReading(at: opening)?.value == 5)
    }

    @Test("Determinism: the same inputs give the same reading and bytes, whatever the order of the answers and sleeps")
    func determinism() throws {
        let reports = [F.report(3, at: 9), F.report(2, at: 11), F.report(4, at: 11.05)]
        let forward = Self.snapshot(Self.inputs(reports: reports, sleeps: [F.at(12), F.at(13)], now: F.at(12.5)))
        let backward = Self.snapshot(Self.inputs(reports: reports.reversed(), sleeps: [F.at(13), F.at(12)], now: F.at(12.5)))
        for hour in stride(from: 9.0, through: 23.5, by: 0.25) {
            #expect(forward.spiritReading(at: F.at(hour)) == backward.spiritReading(at: F.at(hour)))
        }
        #expect(try SceneSnapshotCodec.encode(forward) == SceneSnapshotCodec.encode(Self.snapshot(Self.inputs(
            reports: reports, sleeps: [F.at(12), F.at(13)], now: F.at(12.5)
        ))))
    }
}
