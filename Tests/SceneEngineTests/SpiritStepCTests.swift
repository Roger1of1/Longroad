import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// LP4 Step C (SceneEngine 3.11.0, 10 November 2026; design `docs/plans/2026-10-22-lp4-scene-axes-design.md` §5, §8 and the
/// 30 October addendum; plan `docs/plans/2026-11-10-picture-combinations-plan.md` §3 and row R3): the figure's spirit follows current
/// energy. The composition under `.currentEnergy` (reported, predicted, expired, unknown, the strain-day ceiling), the expansion's
/// spirit changes and the snapshot encoding.
@Suite("LP4 Step C: spirit follows current energy")
struct SpiritStepCTests {

    private typealias F = EnergyFixtures

    /// Day 0 10:00 (`SceneFixtures.now`), the scene day ending at 04:00 on day 1.
    static let now = SceneFixtures.now
    static let horizon = F.horizon(after: now)

    /// The body's prediction of the fixtures: high from 07:00, steady from 13:00, low from 20:00.
    static let predicted: [SpiritTransition] = [
        SpiritTransition(at: F.at(7), band: .high),
        SpiritTransition(at: F.at(13), band: .steady),
        SpiritTransition(at: F.at(20), band: .low),
    ]

    static func inputs(
        tier: StatusTier? = .steady, reports: [CurrentEnergyReport] = [], sleeps: [Date] = [], predicted: [SpiritTransition] = predicted,
        hasSleepRecord: Bool = true, isAcuteStrain: Bool = false, policy: SpiritPolicy = .currentEnergy, now: Date = now
    ) -> SceneInputs {
        SceneFixtures.inputs(
            facts: SceneFixtures.facts(statusTier: tier, hasSleepRecord: hasSleepRecord, isAcuteStrain: isAcuteStrain),
            now: now, spiritPolicy: policy, currentEnergy: reports, knownSleepStarts: sleeps,
            spiritHorizon: F.horizon(after: now), predictedSpirit: predicted
        )
    }

    static func vector(_ band: SpiritBand) -> Spirit { band.spirit }

    // MARK: - Composition

    @Test("Reported: a valid answer draws its band, whatever the slope; the reading says reported with its times")
    func reported() {
        for tier: StatusTier? in [.go, .steady, .care, .recover, nil] {
            let composed = SceneComposer.compose(Self.inputs(tier: tier, reports: [F.report(5, at: 9.5)]))
            #expect(composed.spirit == Self.vector(.high), "\(String(describing: tier))")
            #expect(composed.slopeTier == SlopeTier(tier: tier))
            #expect(composed.spiritReading == SpiritReading(
                source: .reported, band: .high, value: 5, observedAt: F.at(9.5), expiresAt: F.at(12.5)
            ))
        }
        let drained = SceneComposer.compose(Self.inputs(tier: .go, reports: [F.report(1, at: 9.5)]))
        #expect(drained.spirit == Self.vector(.drained) && drained.slopeTier == .go)
    }

    @Test("Predicted: without a valid answer the body's prediction draws, marked predicted (\"estimated\" in text)")
    func predicted() {
        let composed = SceneComposer.compose(Self.inputs(tier: .recover))
        #expect(composed.spirit == Self.vector(.high))
        #expect(composed.slopeTier == .recover)
        #expect(composed.spiritReading == SpiritReading(
            source: .predicted, band: .high, observedAt: F.at(7), expiresAt: F.at(13), noReport: .notReported
        ))
    }

    @Test("Expired: an answer past its 3 hours gives way to the prediction, which keeps the answer's time")
    func expired() {
        let composed = SceneComposer.compose(Self.inputs(reports: [F.report(1, at: 6.5)]))
        #expect(composed.spirit == Self.vector(.high))
        #expect(composed.spiritReading?.source == .predicted)
        #expect(composed.spiritReading?.noReport == .expired && composed.spiritReading?.lastReportAt == F.at(6.5))
        // A recorded nap after the answer cuts it too.
        let napped = SceneComposer.compose(Self.inputs(reports: [F.report(1, at: 9)], sleeps: [F.at(9.5)]))
        #expect(napped.spiritReading?.source == .predicted && napped.spiritReading?.noReport == .expired)
    }

    @Test("Unknown: no answer and no prediction (no sleep record: the sky is blank too) draws the Steady vector, never a blank figure")
    func unknown() {
        let composed = SceneComposer.compose(Self.inputs(tier: .go, hasSleepRecord: false))
        #expect(composed.spirit == SceneConstants.Scene.SpiritByTier.steady)
        #expect(composed.spiritReading == SpiritReading(source: .unknown, noReport: .notReported))
        #expect(composed.sketch.contains(.emptySky))
        let noForecast = SceneComposer.compose(Self.inputs(tier: .care, predicted: []))
        #expect(noForecast.spiritReading?.source == .unknown && noForecast.spirit == SceneConstants.Scene.SpiritByTier.steady)
        let expiredUnknown = SceneComposer.compose(Self.inputs(reports: [F.report(4, at: 6)], predicted: []))
        #expect(expiredUnknown.spiritReading == SpiritReading(source: .unknown, noReport: .expired, lastReportAt: F.at(6)))
    }

    @Test("Independence: the slope comes from the tier only and the spirit from the reading only")
    func independence() {
        let readings: [[CurrentEnergyReport]] = [[], [F.report(1, at: 9)], [F.report(2, at: 9)], [F.report(3, at: 9)], [F.report(5, at: 9)]]
        let tiers: [StatusTier?] = [.go, .steady, .care, .recover, nil]
        for reports in readings {
            let spirits = Set(tiers.map { SceneComposer.compose(Self.inputs(tier: $0, reports: reports)).spirit })
            #expect(spirits.count == 1)
        }
        for tier in tiers {
            let slopes = Set(readings.map { SceneComposer.compose(Self.inputs(tier: tier, reports: $0)).slopeTier })
            #expect(slopes == [SlopeTier(tier: tier)])
        }
    }

    @Test("The legacy .morningTier policy draws the tier and carries no reading, with every LP4 input populated")
    func legacyPolicy() {
        let composed = SceneComposer.compose(Self.inputs(tier: .care, reports: [F.report(5, at: 9.5)], isAcuteStrain: true, policy: .morningTier))
        #expect(composed.spirit == SceneConstants.Scene.SpiritByTier.care)
        #expect(composed.spiritReading == nil)
    }

    // MARK: - Strain days (plan row R3)

    @Test("The strain-day ceiling is one named constant: the middle band, steady")
    func strainCeilingConstant() {
        #expect(SceneConstants.Scene.CurrentEnergy.strainCeiling == .steady)
    }

    @Test("Strain day: spirit follows current energy but never above steady; the slope stays steep")
    func strainCap() {
        // A high answer is drawn steady and keeps its own band in the reading.
        let high = SceneComposer.compose(Self.inputs(tier: .recover, reports: [F.report(5, at: 9.5)], isAcuteStrain: true))
        #expect(high.slopeTier == .recover)
        #expect(high.spirit == Self.vector(.steady))
        #expect(high.spiritReading == SpiritReading(
            source: .reported, band: .steady, value: 5, observedAt: F.at(9.5), expiresAt: F.at(12.5), uncappedBand: .high
        ))
        // A predicted high is drawn steady too.
        let predicted = SceneComposer.compose(Self.inputs(tier: .recover, isAcuteStrain: true))
        #expect(predicted.spirit == Self.vector(.steady) && predicted.spiritReading?.source == .predicted)
        #expect(predicted.spiritReading?.uncappedBand == .high)
        // Bands at or below the ceiling are untouched.
        for (value, band) in [(3, SpiritBand.steady), (2, .low), (1, .drained)] {
            let composed = SceneComposer.compose(Self.inputs(tier: .recover, reports: [F.report(value, at: 9.5)], isAcuteStrain: true))
            #expect(composed.spirit == Self.vector(band))
            #expect(composed.spiritReading?.band == band && composed.spiritReading?.uncappedBand == nil)
        }
        // Unknown stays unknown (the Steady vector).
        let unknown = SceneComposer.compose(Self.inputs(tier: .recover, predicted: [], isAcuteStrain: true))
        #expect(unknown.spiritReading == SpiritReading(source: .unknown, noReport: .notReported))
    }

    @Test("The ceiling is a display rule: the policy's reading (the shadow the check-ins record) is not capped")
    func shadowIsUncapped() {
        let inputs = Self.inputs(tier: .recover, reports: [F.report(5, at: 9.5)], isAcuteStrain: true)
        #expect(SceneComposer.spiritReading(inputs).band == .high)
        #expect(SceneComposer.drawnSpiritReading(inputs).band == .steady)
        #expect(CurrentEnergyInputs(inputs).ceiling == .steady)
        #expect(CurrentEnergyInputs(Self.inputs()).ceiling == nil)
    }

    @Test("SpiritReading.capped(at:): only bands with more energy than the ceiling move; nil ceiling and unknown are unchanged")
    func cappedRule() {
        for band in SpiritBand.allCases {
            let reading = SpiritReading(source: .predicted, band: band, observedAt: F.at(7))
            let capped = reading.capped(at: .steady)
            #expect(capped.band == (band == .high ? .steady : band))
            #expect(capped.uncappedBand == (band == .high ? .high : nil))
            #expect(reading.capped(at: nil) == reading)
            #expect(reading.capped(at: .high) == reading)
        }
        let unknown = SpiritReading(source: .unknown, noReport: .notReported)
        #expect(unknown.capped(at: .drained) == unknown)
    }

    // MARK: - The expansion (deviation 4)

    static func snapshot(_ inputs: SceneInputs) -> SceneSnapshot {
        SceneSnapshot(
            base: SceneComposer.compose(inputs), generatedAt: inputs.now, weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil,
            ageLineUntil: nil, eveningSubtitle: nil, currentEnergyInputs: CurrentEnergyInputs(inputs)
        )
    }

    @Test("Timeline: the answer's end and each predicted change are entries, with the spirit and reading of that instant")
    func timelineTransitions() {
        let snapshot = Self.snapshot(Self.inputs(reports: [F.report(1, at: 9.5)]))
        let entries = SceneTimelineBuilder.entries(snapshot: snapshot, from: Self.now, until: F.at(23))
        #expect(entries.map(\.date) == [Self.now, F.at(12.5), F.at(13), F.at(20)])
        #expect(entries.map(\.parameters.spirit) == [.drained, .high, .steady, .low].map(Self.vector))
        #expect(entries[0].parameters.spiritReading?.source == .reported)
        #expect(entries[1].parameters.spiritReading == SpiritReading(
            source: .predicted, band: .high, observedAt: F.at(7), expiresAt: F.at(13), noReport: .expired, lastReportAt: F.at(9.5)
        ))
        // Between two entries the reading holds (the instants are all the changes).
        for minute in stride(from: 600.0, through: 23 * 60, by: 5) {
            let time = GoldenDay.day0.addingTimeInterval(minute * 60)
            let drawn = SceneTimelineBuilder.parameters(at: time, snapshot: snapshot)
            let entry = entries.last { $0.date <= time }
            #expect(drawn.spiritReading == entry?.parameters.spiritReading, "\(minute)")
        }
    }

    @Test("Timeline: the scene day's end is an entry; after it the prediction is cut, the band held to the horizon")
    func timelineHorizon() {
        let snapshot = Self.snapshot(Self.inputs())
        let entries = SceneTimelineBuilder.entries(snapshot: snapshot, from: Self.now, until: Self.horizon)
        #expect(entries.map(\.date) == [Self.now, F.at(13), F.at(20)])
        #expect(entries.last?.parameters.spiritReading?.expiresAt == Self.horizon)
    }

    @Test("Timeline on a strain day: every entry stays at or below steady")
    func timelineStrain() {
        let snapshot = Self.snapshot(Self.inputs(tier: .recover, reports: [F.report(5, at: 9.5)], isAcuteStrain: true))
        let entries = SceneTimelineBuilder.entries(snapshot: snapshot, from: Self.now, until: F.at(23))
        #expect(entries.allSatisfy { ($0.parameters.spiritReading?.band?.depth ?? 1) >= SpiritBand.steady.depth })
        #expect(entries.last?.parameters.spirit == Self.vector(.low))
        #expect(entries.allSatisfy { $0.parameters.slopeTier == .recover })
    }

    @Test("Timeline under .morningTier: no spirit entries, the base's spirit holds (bitwise as 3.10.0)")
    func timelineLegacy() {
        let inputs = Self.inputs(tier: .care, reports: [F.report(1, at: 9.5)], policy: .morningTier)
        let snapshot = Self.snapshot(inputs)
        let entries = SceneTimelineBuilder.entries(snapshot: snapshot, from: Self.now, until: F.at(23))
        #expect(entries.count == 1)
        #expect(entries[0].parameters == snapshot.base)
        let withoutInputs = SceneSnapshot(
            base: snapshot.base, generatedAt: Self.now, weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil,
            ageLineUntil: nil, eveningSubtitle: nil
        )
        #expect(SceneTimelineBuilder.entries(snapshot: withoutInputs, from: Self.now, until: F.at(23)) == entries)
    }

    @Test("A snapshot whose base carries a reading but no inputs (a fixture) keeps the base's spirit")
    func readingWithoutInputs() {
        let base = SceneComposer.compose(Self.inputs(reports: [F.report(1, at: 9.5)]))
        let snapshot = SceneSnapshot(
            base: base, generatedAt: Self.now, weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil,
            eveningSubtitle: nil
        )
        #expect(SceneTimelineBuilder.parameters(at: F.at(15), snapshot: snapshot) == base)
    }

    @Test("Change times: answers' ends and availability, predicted changes and the horizon, inside the window, ascending")
    func changeTimes() {
        let inputs = CurrentEnergyInputs(
            reports: [F.report(3, at: F.at(9), available: F.at(9.75))], knownSleepStarts: [F.at(11)], horizon: Self.horizon,
            predicted: Self.predicted
        )
        #expect(inputs.changeTimes(from: Self.now, until: Self.horizon) == [F.at(11), F.at(13), F.at(20), Self.horizon])
        #expect(inputs.changeTimes(from: F.at(9.5), until: F.at(12)) == [F.at(9.75), F.at(11)])
        #expect(inputs.changeTimes(from: Self.now, until: F.at(9)).isEmpty)
    }

    // MARK: - Encoding (additive)

    @Test("Codec: a Step C snapshot round-trips with its reading and ceiling; a legacy one has neither key")
    func codec() throws {
        let strain = Self.snapshot(Self.inputs(tier: .recover, reports: [F.report(5, at: 9.5)], isAcuteStrain: true))
        let bytes = try SceneSnapshotCodec.encode(strain)
        let text = String(decoding: bytes, as: UTF8.self)
        #expect(text.contains("\"spiritReading\"") && text.contains("\"uncappedBand\"") && text.contains("\"ceiling\""))
        #expect(try SceneSnapshotCodec.decode(bytes) == strain)
        let legacy = Self.snapshot(Self.inputs(policy: .morningTier))
        let legacyText = String(decoding: try SceneSnapshotCodec.encode(legacy), as: UTF8.self)
        #expect(!legacyText.contains("\"spiritReading\"") && !legacyText.contains("\"ceiling\"") && !legacyText.contains("\"uncappedBand\""))
    }

    @Test("Codec: a payload without the new keys (3.10.0) decodes with no reading and no ceiling, and expands with its own spirit")
    func oldPayloadDecodes() throws {
        let current = Self.snapshot(Self.inputs(tier: .care, reports: [F.report(5, at: 9.5)], isAcuteStrain: true))
        var object = try #require(try JSONSerialization.jsonObject(with: SceneSnapshotCodec.encode(current)) as? [String: Any])
        var base = try #require(object["base"] as? [String: Any])
        base.removeValue(forKey: "spiritReading")
        base["sceneVersion"] = "3.10.0"
        object["base"] = base
        var energy = try #require(object["currentEnergyInputs"] as? [String: Any])
        energy.removeValue(forKey: "ceiling")
        object["currentEnergyInputs"] = energy
        let old = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
        let decoded = try SceneSnapshotCodec.decode(old)
        #expect(decoded.base.spiritReading == nil)
        #expect(decoded.currentEnergyInputs?.ceiling == nil)
        let entries = SceneTimelineBuilder.entries(snapshot: decoded, from: Self.now, until: F.at(23))
        #expect(entries.allSatisfy { $0.parameters.spirit == decoded.base.spirit })
    }

    @Test("SettlementFacts: isAcuteStrain false is not encoded (older encodings decode false); true round-trips")
    func factsCodec() throws {
        let plain = SceneFixtures.facts()
        let text = String(decoding: try CanonicalJSON.encode(plain), as: UTF8.self)
        #expect(!text.contains("isAcuteStrain"))
        #expect(try CanonicalJSON.decode(SettlementFacts.self, from: CanonicalJSON.encode(plain)) == plain)
        let strain = SceneFixtures.facts(statusTier: .recover, isAcuteStrain: true)
        #expect(try CanonicalJSON.decode(SettlementFacts.self, from: CanonicalJSON.encode(strain)) == strain)
    }
}
