import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// SceneEngine 3.13.0: whether the body is still recovering from a workout (`SceneParameters.recovering`; the action pruning,
/// `docs/research/2026-11-14-action-pruning.md` section 10): true while E(t) of the last workout is above the threshold a seated
/// figure rests by, false with no workout, carried through the snapshot's expansion until `recoveringUntil`, and written only
/// when true, so every other composition encodes as before.
@Suite("Recovering after a workout (3.13.0)")
struct RecoveringSceneTests {

    /// `inputs` with E(t) set to `e` and nothing else changed.
    static func with(_ inputs: SceneInputs, exerciseRecovery e: Double) -> SceneInputs {
        SceneInputs(
            facts: inputs.facts, ladder: inputs.ladder, stepsNow: inputs.stepsNow, stepRatePerMinute120: inputs.stepRatePerMinute120,
            activity: inputs.activity, exerciseRecovery: e, weather: inputs.weather, body: inputs.body,
            session: inputs.session, subtitle: inputs.subtitle, now: inputs.now, habitualBedtime: inputs.habitualBedtime,
            spiritPolicy: inputs.spiritPolicy, currentEnergy: inputs.currentEnergy, knownSleepStarts: inputs.knownSleepStarts,
            spiritHorizon: inputs.spiritHorizon, predictedSpirit: inputs.predictedSpirit
        )
    }

    @Test("It follows E(t): above the resting threshold it is recovering, at or below it (and with no workout, E = 0) it is not")
    func followsRecovery() {
        let threshold = SceneConstants.Activity.PostureRule.restingRecoveryThreshold
        #expect(threshold == 0.1)
        let cases: [(e: Double, recovering: Bool)] = [
            (0, false), (0.0625, false), (threshold, false), (0.1000001, true), (0.15, true), (0.2, true), (.nan, false), (.infinity, false),
        ]
        for (e, want) in cases {
            #expect(SceneComposer.recovering(exerciseRecovery: e) == want, "E = \(e)")
            #expect(SceneComposer.compose(SceneFixtures.inputs(exerciseRecovery: e)).recovering == want, "E = \(e)")
        }
        // Whatever the posture: standing (unknown activity), sitting (resting while E > 0.1), walking, a session.
        let postures: [(ActivityRecognizerState, SessionOverride?)] = [
            (ActivityRecognizerState.initial, nil), (SceneFixtures.sedentaryActivity(sinceMinutesAgo: 30), nil),
            (SceneFixtures.sedentaryActivity(sinceMinutesAgo: 5), nil), (SceneFixtures.sedentaryActivity(), .walking),
        ]
        for (activity, session) in postures {
            let recovering = SceneComposer.compose(SceneFixtures.inputs(activity: activity, exerciseRecovery: 0.18, session: session))
            #expect(recovering.recovering, "\(recovering.posture)")
            let rested = SceneComposer.compose(SceneFixtures.inputs(activity: activity, exerciseRecovery: 0.05, session: session))
            #expect(!rested.recovering, "\(rested.posture)")
        }
    }

    @Test("No workout: never recovering, and the composition encodes without the key (as 3.12.0 encoded it)")
    func falseWithoutWorkout() throws {
        let plain = SceneComposer.compose(SceneFixtures.inputs())
        #expect(!plain.recovering)
        let text = String(decoding: try CanonicalJSON.encode(plain), as: UTF8.self)
        #expect(!text.contains("\"recovering\""), "\(text)")
        // A payload without the key (every one written before 3.13.0) decodes as not recovering.
        let decoded = try CanonicalJSON.decode(SceneParameters.self, from: CanonicalJSON.encode(plain))
        #expect(decoded == plain && !decoded.recovering)
        // A recovering one round-trips with its key.
        let recovering = SceneComposer.compose(SceneFixtures.inputs(exerciseRecovery: 0.15))
        let bytes = try CanonicalJSON.encode(recovering)
        #expect(String(decoding: bytes, as: UTF8.self).contains("\"recovering\":true"))
        #expect(try CanonicalJSON.decode(SceneParameters.self, from: bytes) == recovering)
    }

    @Test("Stable across replays: the same inputs compose to the same bytes, and the snapshot round-trips its end")
    func stableAcrossReplays() throws {
        let inputs = SceneFixtures.inputs(exerciseRecovery: 0.15)
        let first = try CanonicalJSON.encode(SceneComposer.compose(inputs))
        for _ in 0..<5 { #expect(try CanonicalJSON.encode(SceneComposer.compose(inputs)) == first) }
        let snapshot = SceneSnapshot(
            base: SceneComposer.compose(inputs), generatedAt: inputs.now, weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil,
            ageLineUntil: nil, eveningSubtitle: nil, recoveringUntil: inputs.now.addingTimeInterval(25 * 60)
        )
        let encoded = try SceneSnapshotCodec.encode(snapshot)
        #expect(try SceneSnapshotCodec.decode(encoded) == snapshot)
        #expect(try SceneSnapshotCodec.encode(SceneSnapshotCodec.decode(encoded)) == encoded)
        // Copies carry it.
        #expect(snapshot.replacing(base: snapshot.base, ageLineUntil: nil).recoveringUntil == snapshot.recoveringUntil)
        // A snapshot without it encodes without the key.
        let plain = SceneSnapshot(
            base: SceneComposer.compose(SceneFixtures.inputs()), generatedAt: inputs.now, weatherTimeline: [], postureTimeline: [],
            eveningEntryAt: nil, ageLineUntil: nil, eveningSubtitle: nil
        )
        #expect(!String(decoding: try SceneSnapshotCodec.encode(plain), as: UTF8.self).contains("recoveringUntil"))
    }

    @Test("The expansion keeps it until recoveringUntil, an entry time, and draws it false from then; a base at rest stays at rest")
    func expansionTurnsItOff() {
        let inputs = SceneFixtures.inputs(activity: ActivityRecognizerState.initial, exerciseRecovery: 0.15)
        let now = inputs.now
        let end = now.addingTimeInterval(23 * 60)
        let snapshot = SceneSnapshot(
            base: SceneComposer.compose(inputs), generatedAt: now, weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil,
            ageLineUntil: nil, eveningSubtitle: nil, recoveringUntil: end
        )
        #expect(SceneTimelineBuilder.parameters(at: now, snapshot: snapshot).recovering)
        #expect(SceneTimelineBuilder.parameters(at: end.addingTimeInterval(-1), snapshot: snapshot).recovering)
        #expect(!SceneTimelineBuilder.parameters(at: end, snapshot: snapshot).recovering)
        let entries = SceneTimelineBuilder.entries(snapshot: snapshot, from: now, until: now.addingTimeInterval(3_600))
        #expect(entries.map(\.date) == [now, end], "\(entries.map(\.date))")
        #expect(entries.map(\.parameters.recovering) == [true, false])
        // Without the instant the base's state holds over the whole expansion.
        let open = snapshot.replacing(base: snapshot.base, ageLineUntil: nil)
        let held = SceneSnapshot(
            base: open.base, generatedAt: now, weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil,
            eveningSubtitle: nil
        )
        #expect(SceneTimelineBuilder.parameters(at: now.addingTimeInterval(7_200), snapshot: held).recovering)
        // A base at rest is never made recovering by a stray instant.
        let rested = SceneSnapshot(
            base: SceneComposer.compose(SceneFixtures.inputs()), generatedAt: now, weatherTimeline: [], postureTimeline: [],
            eveningEntryAt: nil, ageLineUntil: nil, eveningSubtitle: nil, recoveringUntil: end
        )
        #expect(!SceneTimelineBuilder.parameters(at: now, snapshot: rested).recovering)
        #expect(SceneTimelineBuilder.entries(snapshot: rested, from: now, until: now.addingTimeInterval(3_600)).count == 1)
    }

    @Test("recoveryEnd: the first whole minute E(t) is at or below the threshold, as the base posture's reading-again instant")
    func recoveryEnd() {
        let from = SceneFixtures.now
        let workoutEnd = from.addingTimeInterval(-600)
        // E₀ 0.2, linear to 0 over 100 minutes (off libm): 0.1 at 50 minutes after the end, 40 minutes after `from`.
        let linear: (Date) -> Double = { time in max(0, 0.2 * (1 - time.timeIntervalSince(workoutEnd) / 6_000)) }
        let end = BasePostureSchedule.recoveryEnd(exerciseRecovery: linear, from: from, until: from.addingTimeInterval(86_400))
        #expect(end == from.addingTimeInterval(40 * 60))
        // Seconds apart, the same instant (whole minutes of the reference clock).
        #expect(BasePostureSchedule.recoveryEnd(exerciseRecovery: linear, from: from.addingTimeInterval(17), until: from.addingTimeInterval(86_400)) == end)
        // Not recovering at `from`, or recovering past `until`: none.
        #expect(BasePostureSchedule.recoveryEnd(exerciseRecovery: { _ in 0 }, from: from, until: from.addingTimeInterval(86_400)) == nil)
        #expect(BasePostureSchedule.recoveryEnd(exerciseRecovery: linear, from: from, until: from.addingTimeInterval(30 * 60)) == nil)
        // The two-process model's own E(t): the composer and the end agree at every minute.
        let parameters = ForecastParameters.initial
        let model: (Date) -> Double = { time in
            TwoProcessModel.exerciseRecovery(at: time, lastWorkoutEnd: workoutEnd, intensity: .longOrHard, parameters: parameters)
        }
        if let crossing = BasePostureSchedule.recoveryEnd(exerciseRecovery: model, from: from, until: from.addingTimeInterval(86_400)) {
            #expect(!SceneComposer.recovering(exerciseRecovery: model(crossing)))
            #expect(SceneComposer.recovering(exerciseRecovery: model(crossing.addingTimeInterval(-60))))
        } else {
            #expect(!SceneComposer.recovering(exerciseRecovery: model(from)), "no end: not recovering at the start")
        }
    }

    // MARK: - The pinned grid

    /// `MorningTierGoldenTests`'s grid with E(t) 0.25 (every case recovering; seated 20 minutes rests instead of reading), FNV-1a 64
    /// of the same snapshot bytes with the version pinned. Computed on Linux on 25 December 2026 from this source (SceneEngine
    /// 3.15.0); the grid stays off libm (`MorningTierGoldenTests`), so the bytes are the same on macOS; the Mac round confirms it.
    /// `recoveringHashWithFade`: the same under 3.13.0 and 3.14.0, reproduced with the figure's fade put back.
    static let recoveringHash: UInt64 = 0xa2a7_8bfd_4227_c0e3
    static let recoveringHashWithFade: UInt64 = 0x916b_fa86_bf85_87f1

    @Test("The morning-tier grid recovering: every case carries the flag, and the grid composes to its recorded bytes; at rest, the old ones")
    func recoveringGolden() throws {
        let grid = MorningTierGoldenTests.grid()
        #expect(grid.allSatisfy { !SceneComposer.compose($0.inputs).recovering }, "the pinned grid's E(t) 0.0625 is at rest")
        let recovering = grid.map { ($0.name, Self.with($0.inputs, exerciseRecovery: 0.25)) }
        for (name, inputs) in recovering { #expect(SceneComposer.compose(inputs).recovering, "\(name)") }
        let hash = try MorningTierGoldenTests.hash(recovering)
        #expect(hash == Self.recoveringHash, "0x\(String(hash, radix: 16))")
        #expect(try MorningTierGoldenTests.hash(recovering, legacyFade: true) == Self.recoveringHashWithFade)
        #expect(hash != MorningTierGoldenTests.goldenHash)
        #expect(try MorningTierGoldenTests.hash(grid) == MorningTierGoldenTests.goldenHash)
    }
}
