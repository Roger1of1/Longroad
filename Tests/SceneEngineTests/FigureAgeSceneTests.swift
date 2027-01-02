import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// The figure's daily age in the picture (SceneEngine 3.12.0, phase 2; design note `docs/plans/2026-11-10-figure-daily-age-design.md`
/// §10): `SettlementFacts.figureAge` → `SceneParameters.figureAge` → the stored snapshot, unchanged through the day's expansion; and
/// since 3.15.0 its cause beside it (`figureAgeCause`, D-UI-25), the same way.
@Suite("The figure's daily age in the scene (3.12.0)")
struct FigureAgeSceneTests {

    static func withLevel(
        _ inputs: SceneInputs, _ level: FigureAgeLevel?, cause: FigureAgeCause? = nil, optOut: Bool? = nil
    ) -> SceneInputs {
        let f = inputs.facts
        let facts = SettlementFacts(
            statusTier: f.statusTier, isProvisional: f.isProvisional, isScored: f.isScored, hasSleepRecord: f.hasSleepRecord,
            watchWornYesterday: f.watchWornYesterday, isAgeCalibrating: f.isAgeCalibrating, ageDisplayDelta: f.ageDisplayDelta,
            ageHalfWidth: f.ageHalfWidth, ageLine: f.ageLine, isTravel: f.isTravel, bodyAgeOptOut: optOut ?? f.bodyAgeOptOut,
            isAcuteStrain: f.isAcuteStrain, figureAge: level, figureAgeCause: cause
        )
        return SceneInputs(
            facts: facts, ladder: inputs.ladder, stepsNow: inputs.stepsNow, stepRatePerMinute120: inputs.stepRatePerMinute120,
            activity: inputs.activity, exerciseRecovery: inputs.exerciseRecovery, weather: inputs.weather, body: inputs.body,
            session: inputs.session, subtitle: inputs.subtitle, now: inputs.now, habitualBedtime: inputs.habitualBedtime,
            spiritPolicy: inputs.spiritPolicy, currentEnergy: inputs.currentEnergy, knownSleepStarts: inputs.knownSleepStarts,
            spiritHorizon: inputs.spiritHorizon, predictedSpirit: inputs.predictedSpirit
        )
    }

    /// Every field but the age and its cause.
    static func withoutAge(_ p: SceneParameters) -> SceneParameters {
        SceneParameters(
            slopeTier: p.slopeTier, position: p.position, projectedPosition: p.projectedPosition, weather: p.weather, body: p.body,
            spirit: p.spirit, posture: p.posture, keyframePhase: p.keyframePhase, sketch: p.sketch, figureOpacity: p.figureOpacity,
            subtitle: p.subtitle, ageLine: p.ageLine, sceneVersion: p.sceneVersion, spiritReading: p.spiritReading
        )
    }

    @Test("No level: the grid's bytes are 3.11.0's (the golden hash), and nothing composes a level")
    func nilIsBitIdentical() throws {
        let cases = MorningTierGoldenTests.grid().map { (name: $0.name, inputs: Self.withLevel($0.inputs, nil)) }
        #expect(try MorningTierGoldenTests.hash(cases) == MorningTierGoldenTests.goldenHash)
        #expect(cases.allSatisfy { SceneComposer.compose($0.inputs).figureAge == nil })
        #expect(cases.allSatisfy { SceneComposer.compose($0.inputs).figureAgeCause == nil })
    }

    @Test("A level changes the age alone: every other field as without it, the spirit included, under both policies")
    func levelChangesOnlyTheAge() {
        for policy in [SpiritPolicy.morningTier, .currentEnergy] {
            for (name, plain) in MorningTierGoldenTests.grid() {
                let inputs = MorningTierGoldenTests.withCurrentEnergy(plain, policy: policy)
                let none = SceneComposer.compose(inputs)
                for level in FigureAgeLevel.allCases {
                    let composed = SceneComposer.compose(Self.withLevel(inputs, level))
                    #expect(composed.figureAge == level, "\(name) \(level)")
                    #expect(Self.withoutAge(composed) == none, "\(name) \(level)")
                    #expect(composed.spirit == none.spirit && composed.spiritReading == none.spiritReading, "\(name) \(level)")
                }
            }
        }
    }

    @Test("Body age off: a grown-up's day whatever the record says; no record stays none")
    func bodyAgeOffIsGrownUp() {
        let inputs = SceneFixtures.inputs()
        for level in FigureAgeLevel.allCases {
            #expect(SceneComposer.compose(Self.withLevel(inputs, level, optOut: true)).figureAge == .middle)
        }
        #expect(SceneComposer.compose(Self.withLevel(inputs, nil, optOut: true)).figureAge == nil)
    }

    // MARK: - Who he was last (3.16.0)

    @Test("An age that is not known changes nobody: he is drawn as he was last, sketched or not, and nothing is said of his age")
    func unknownAgeChangesNobody() {
        for last in FigureAgeLevel.allCases {
            let unknown = SceneComposer.compose(SceneFixtures.inputs(facts: SceneFixtures.facts(lastFigureAge: last)))
            #expect(unknown.figureAge == nil && unknown.figureAgeCause == nil, "nothing to say of today")
            #expect(unknown.lastFigureAge == last && unknown.drawnFigureAge == last)
            let missing = SceneFixtures.facts(
                statusTier: nil, isProvisional: true, isScored: false, hasSleepRecord: false, lastFigureAge: last
            )
            let sketched = SceneComposer.compose(SceneFixtures.inputs(facts: missing, stepsNow: nil))
            #expect(sketched.sketch.contains(.figureSketch) && sketched.figureAge == nil && sketched.drawnFigureAge == last)
            let off = SceneFixtures.facts(bodyAgeOptOut: true, lastFigureAge: last)
            #expect(SceneComposer.compose(SceneFixtures.inputs(facts: off)).drawnFigureAge == .middle, "body age off: the grown-up, as on any day")
        }
    }

    @Test("Today's age comes before the last one; where nobody was ever known there is none, and the reference is drawn")
    func todayComesFirst() {
        let both = SceneFixtures.facts(figureAge: .old, lastFigureAge: .child)
        #expect(both.lastFigureAge == nil)
        let composed = SceneComposer.compose(SceneFixtures.inputs(facts: both))
        #expect(composed.figureAge == .old && composed.lastFigureAge == nil && composed.drawnFigureAge == .old)
        #expect(SceneComposer.compose(SceneFixtures.inputs()).drawnFigureAge == nil)
    }

    @Test("Who he was last goes with the picture through the day and the store, and adds no key where today's age is known")
    func lastAgeTravels() throws {
        let inputs = MorningTierGoldenTests.withCurrentEnergy(
            SceneFixtures.inputs(facts: SceneFixtures.facts(lastFigureAge: .old)), policy: .currentEnergy
        )
        let snapshot = SceneSnapshot(
            base: SceneComposer.compose(inputs), generatedAt: inputs.now, weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil,
            ageLineUntil: nil, eveningSubtitle: nil, currentEnergyInputs: CurrentEnergyInputs(inputs)
        )
        for hours in [0.0, 1, 6, 12] {
            let later = SceneTimelineBuilder.parameters(at: inputs.now.addingTimeInterval(hours * 3_600), snapshot: snapshot)
            #expect(later.drawnFigureAge == .old && later.figureAge == nil, "\(hours) h")
        }
        #expect(try SceneSnapshotCodec.decode(SceneSnapshotCodec.encode(snapshot)) == snapshot)
        let encoder = JSONEncoder()
        let known = SceneFixtures.facts(figureAge: .old, lastFigureAge: .child)
        #expect(!String(decoding: try encoder.encode(known), as: UTF8.self).contains("lastFigureAge"))
        #expect(!String(decoding: try encoder.encode(SceneComposer.compose(SceneFixtures.inputs(facts: known))), as: UTF8.self).contains("lastFigureAge"))
        let unknown = SceneFixtures.facts(lastFigureAge: .child)
        #expect(try JSONDecoder().decode(SettlementFacts.self, from: encoder.encode(unknown)) == unknown)
    }

    @Test("The no-data sketch has no age of today: no level while the figure is sketched")
    func sketchHasNoLevel() {
        let facts = SceneFixtures.facts(statusTier: nil, isProvisional: true, isScored: false, hasSleepRecord: false, figureAge: .old)
        let inputs = SceneFixtures.inputs(facts: facts, stepsNow: nil)
        let composed = SceneComposer.compose(inputs)
        #expect(composed.sketch.contains(.figureSketch))
        #expect(composed.figureAge == nil)
        #expect(SceneComposer.figureAge(facts: facts, sketch: []) == .old)
    }

    // MARK: - The cause (3.15.0)

    @Test("The cause goes with its level and changes nothing else, under both policies")
    func causeChangesOnlyItself() {
        for policy in [SpiritPolicy.morningTier, .currentEnergy] {
            for (name, plain) in MorningTierGoldenTests.grid() {
                let inputs = MorningTierGoldenTests.withCurrentEnergy(plain, policy: policy)
                let without = SceneComposer.compose(Self.withLevel(inputs, .old))
                #expect(without.figureAgeCause == nil, "\(name)")
                for cause in FigureAgeCause.allCases {
                    let composed = SceneComposer.compose(Self.withLevel(inputs, .old, cause: cause))
                    #expect(composed.figureAge == .old && composed.figureAgeCause == cause, "\(name) \(cause)")
                    #expect(Self.withoutAge(composed) == Self.withoutAge(without), "\(name) \(cause)")
                }
            }
        }
    }

    @Test("No cause without its level: not without a record, not with body age off, not while the figure is the no-data sketch")
    func noCauseWithoutItsLevel() {
        let inputs = SceneFixtures.inputs()
        #expect(SceneFixtures.facts(figureAgeCause: .strain).figureAgeCause == nil, "a cause without a level is no cause")
        #expect(SceneComposer.compose(Self.withLevel(inputs, nil, cause: .strain)).figureAgeCause == nil)
        let optedOut = SceneComposer.compose(Self.withLevel(inputs, .old, cause: .strain, optOut: true))
        #expect(optedOut.figureAge == .middle && optedOut.figureAgeCause == nil, "a grown-up's day by a setting has no cause")
        let facts = SceneFixtures.facts(
            statusTier: nil, isProvisional: true, isScored: false, hasSleepRecord: false, figureAge: .old, figureAgeCause: .strain
        )
        let sketched = SceneComposer.compose(SceneFixtures.inputs(facts: facts, stepsNow: nil))
        #expect(sketched.sketch.contains(.figureSketch) && sketched.figureAgeCause == nil)
    }

    @Test("Set once each morning: the expansion keeps the base's level at every later moment")
    func expansionKeepsTheLevel() {
        let aged = Self.withLevel(SceneFixtures.inputs(), .child, cause: .movement)
        let inputs = MorningTierGoldenTests.withCurrentEnergy(aged, policy: .currentEnergy)
        let base = SceneComposer.compose(inputs)
        let snapshot = SceneSnapshot(
            base: base, generatedAt: inputs.now, weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil,
            eveningSubtitle: nil, currentEnergyInputs: CurrentEnergyInputs(inputs)
        )
        for hours in [0.0, 1, 3, 6, 12] {
            let later = inputs.now.addingTimeInterval(hours * 3_600)
            let parameters = SceneTimelineBuilder.parameters(at: later, snapshot: snapshot)
            #expect(parameters.figureAge == .child && parameters.figureAgeCause == .movement)
        }
    }

    @Test("When the age was set travels with its level: through the copies and the store, not without a level, and no key without it")
    func theTimeItWasSet() throws {
        let set = SceneFixtures.now.addingTimeInterval(-3_600)
        func snapshot(_ level: FigureAgeLevel?, setAt: Date?) -> SceneSnapshot {
            SceneSnapshot(
                base: SceneComposer.compose(Self.withLevel(SceneFixtures.inputs(), level, cause: .strain)), generatedAt: SceneFixtures.now,
                weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil, eveningSubtitle: nil, figureAgeSetAt: setAt
            )
        }
        let aged = snapshot(.old, setAt: set)
        #expect(aged.figureAgeSetAt == set)
        #expect(aged.replacing(base: aged.base, ageLineUntil: SceneFixtures.now).figureAgeSetAt == set)
        #expect(try SceneSnapshotCodec.decode(SceneSnapshotCodec.encode(aged)) == aged)
        #expect(snapshot(nil, setAt: set).figureAgeSetAt == nil, "no age, no morning of it")
        let older = String(decoding: try SceneSnapshotCodec.encode(snapshot(.old, setAt: nil)), as: UTF8.self)
        #expect(!older.contains("figureAgeSetAt"), "\(older)")
    }

    @Test("Until when last night is last night travels with the picture: through the copies and the store, with or without an age, and no key where it is not known")
    func theEndOfLastNight() throws {
        let end = SceneFixtures.now.addingTimeInterval(13 * 3_600)
        func snapshot(until: Date?) -> SceneSnapshot {
            SceneSnapshot(
                base: SceneComposer.compose(SceneFixtures.inputs()), generatedAt: SceneFixtures.now, weatherTimeline: [],
                postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil, eveningSubtitle: nil, lastNightUntil: until
            )
        }
        let told = snapshot(until: end)
        #expect(told.lastNightUntil == end && told.base.figureAge == nil)
        #expect(told.replacing(base: told.base, ageLineUntil: SceneFixtures.now).lastNightUntil == end)
        #expect(try SceneSnapshotCodec.decode(SceneSnapshotCodec.encode(told)) == told)
        let older = try SceneSnapshotCodec.encode(snapshot(until: nil))
        #expect(!String(decoding: older, as: UTF8.self).contains("lastNightUntil"))
        #expect(try SceneSnapshotCodec.decode(older).lastNightUntil == nil)
    }

    @Test("Encoding is additive: nil adds no key, a level is its name, older payloads decode nil")
    func encodingIsAdditive() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let plain = SceneFixtures.facts()
        let plainJSON = try #require(String(data: try encoder.encode(plain), encoding: .utf8))
        #expect(!plainJSON.contains("figureAge"))
        let aged = SceneFixtures.facts(figureAge: .old)
        let agedJSON = try #require(String(data: try encoder.encode(aged), encoding: .utf8))
        #expect(agedJSON.contains("\"figureAge\":\"old\""))
        #expect(try JSONDecoder().decode(SettlementFacts.self, from: Data(agedJSON.utf8)) == aged)
        #expect(try JSONDecoder().decode(SettlementFacts.self, from: Data(plainJSON.utf8)).figureAge == nil)

        let composed = SceneComposer.compose(Self.withLevel(SceneFixtures.inputs(), .old))
        let none = SceneComposer.compose(SceneFixtures.inputs())
        func snapshot(_ base: SceneParameters) -> SceneSnapshot {
            SceneSnapshot(
                base: base, generatedAt: SceneFixtures.now, weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil,
                ageLineUntil: nil, eveningSubtitle: nil
            )
        }
        let noneBytes = try SceneSnapshotCodec.encode(snapshot(none))
        #expect(!(String(data: noneBytes, encoding: .utf8) ?? "").contains("figureAge"))
        let agedBytes = try SceneSnapshotCodec.encode(snapshot(composed))
        #expect(try SceneSnapshotCodec.decode(agedBytes).base.figureAge == .old)
        #expect(try SceneSnapshotCodec.decode(noneBytes).base == none)

        // The cause (3.15.0): a level without one encodes as before; with one, its name; both round-trip.
        #expect(!agedJSON.contains("figureAgeCause"))
        #expect(!(String(data: agedBytes, encoding: .utf8) ?? "").contains("figureAgeCause"))
        let caused = SceneFixtures.facts(figureAge: .old, figureAgeCause: .lateBedtime)
        let causedJSON = try #require(String(data: try encoder.encode(caused), encoding: .utf8))
        #expect(causedJSON.contains("\"figureAgeCause\":\"lateBedtime\""))
        #expect(try JSONDecoder().decode(SettlementFacts.self, from: Data(causedJSON.utf8)) == caused)
        let causedBase = SceneComposer.compose(Self.withLevel(SceneFixtures.inputs(), .old, cause: .lateBedtime))
        #expect(try SceneSnapshotCodec.decode(try SceneSnapshotCodec.encode(snapshot(causedBase))).base == causedBase)
        #expect(causedBase.figureAgeCause == .lateBedtime)
    }
}
