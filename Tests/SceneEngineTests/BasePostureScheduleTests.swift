import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// SceneEngine 3.9.0: the pose's own changes while the user sits (`BasePostureSchedule`, `SceneSnapshot.basePostureTimeline`),
/// so the widget and the app change the pose on time with no refresh (`docs/research/2026-10-30-update-latency.md`).
@Suite("BasePostureSchedule")
struct BasePostureScheduleTests {

    private static func at(_ hour: Double) -> Date { GoldenDay.at(day: 0, hour: hour) }
    /// `minutes` after 10:00 (exact, unlike a fractional hour).
    private static func ten(_ minutes: Double) -> Date { at(10).addingTimeInterval(minutes * 60) }
    private static let until = GoldenDay.at(day: 1, hour: 4)
    private static let bedtime = GoldenDay.at(day: 0, hour: 23)

    private static func sitting(since hour: Double) -> ActivityRecognizerState {
        sitting(at: at(hour))
    }

    private static func sitting(at since: Date) -> ActivityRecognizerState {
        ActivityRecognizerState(
            current: .sedentary, candidate: nil, candidateBuckets: 0, exitGraceRemaining: 0,
            stateSince: since, lastExerciseEnd: nil, lastHeartRateAt: since
        )
    }

    private static func schedule(
        _ activity: ActivityRecognizerState, tier: StatusTier? = .steady, session: SessionOverride? = nil,
        recovery: (Date) -> Double = { _ in 0 }, from: Double = 10
    ) -> [PostureInterval]? {
        BasePostureSchedule.intervals(
            activity: activity, statusTier: tier, habitualBedtime: bedtime, session: session,
            exerciseRecovery: recovery, from: at(from), until: until
        )
    }

    @Test("Just sat down: reading 10 minutes into sitting, resting from bedtime − 30 minutes, to the end of the window")
    func sittingDownThenBedtime() {
        let intervals = Self.schedule(Self.sitting(at: Self.ten(-2)))
        #expect(intervals == [
            PostureInterval(start: Self.ten(8), end: Self.at(22.5), posture: .reading, positionDelta: 0),
            PostureInterval(start: Self.at(22.5), end: Self.until, posture: .resting, positionDelta: 0),
        ])
    }

    @Test("After a long workout: resting while E(t) > 0.1, reading from the first whole minute it is not, resting before bed")
    func restingUntilRecoveryFalls() {
        let end = Self.ten(-10)
        // E₀ 0.2 decaying with τ 90 min: at or below 0.1 from 90 · ln 2 ≈ 62.4 min after the end, so from 10:53 on the minute grid.
        let recovery: (Date) -> Double = { time in 0.2 * exp(-time.timeIntervalSince(end) / (90 * 60)) }
        let intervals = Self.schedule(Self.sitting(since: 9), recovery: recovery)
        #expect(intervals == [
            PostureInterval(start: Self.ten(53), end: Self.at(22.5), posture: .reading, positionDelta: 0),
            PostureInterval(start: Self.at(22.5), end: Self.until, posture: .resting, positionDelta: 0),
        ])
    }

    @Test("Refreshes seconds or minutes apart find the same E(t) instant (whole minutes of the clock), so the timeline holds")
    func recoveryInstantIsStable() {
        let end = Self.ten(-10)
        let recovery: (Date) -> Double = { time in 0.2 * exp(-time.timeIntervalSince(end) / (90 * 60)) }
        let schedules = [20.0, 340, 1_234].map { seconds in
            BasePostureSchedule.intervals(
                activity: Self.sitting(since: 9), statusTier: .steady, habitualBedtime: Self.bedtime, session: nil,
                exerciseRecovery: recovery, from: Self.at(10).addingTimeInterval(seconds), until: Self.until
            )
        }
        #expect(schedules.allSatisfy { $0?.first?.start == Self.ten(53) })
    }

    @Test("A Recover morning rests from 10 minutes of sitting on; bedtime changes nothing more")
    func recoverRestsThroughout() {
        let intervals = Self.schedule(Self.sitting(at: Self.ten(-2)), tier: .recover)
        #expect(intervals == [PostureInterval(start: Self.ten(8), end: Self.until, posture: .resting, positionDelta: 0)])
    }

    @Test("Nothing to schedule: walking, exercising, unknown, a session, or a sitting pose that holds to the end")
    func holdsWhenNothingChanges() {
        for state in [ActivityState.walking, .exercising, .unknown] {
            var activity = Self.sitting(since: 9)
            activity.current = state
            #expect(Self.schedule(activity) == nil, "\(state)")
        }
        #expect(Self.schedule(Self.sitting(since: 9), session: .reading) == nil)
        // Already resting after bedtime − 30 minutes: it stays so until the window ends.
        #expect(Self.schedule(Self.sitting(since: 21), from: 22.75) == nil)
    }

    // MARK: - Expansion

    private static let base = SceneParameters(
        slopeTier: .steady, position: 0.5, projectedPosition: nil, weather: .clear,
        body: .level, spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .standing,
        keyframePhase: 0, sketch: [], figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
    )

    private static func snapshot(postures: [PostureInterval] = [], base basePostures: [PostureInterval]?) -> SceneSnapshot {
        SceneSnapshot(
            base: base, generatedAt: at(10), weatherTimeline: [], postureTimeline: postures, eveningEntryAt: nil,
            ageLineUntil: nil, eveningSubtitle: nil, basePostureTimeline: basePostures
        )
    }

    @Test("The expansion changes the pose at the schedule's instants; without a schedule it is the 3.8.0 expansion")
    func expansionFollowsTheSchedule() {
        let schedule = Self.schedule(Self.sitting(at: Self.ten(-2)))
        let entries = SceneTimelineBuilder.entries(snapshot: Self.snapshot(base: schedule), from: Self.at(10), until: Self.until)
        #expect(entries.map(\.date) == [Self.at(10), Self.ten(8), Self.at(22.5)])
        #expect(entries.map(\.parameters.posture) == [.standing, .reading, .resting])
        let without = SceneTimelineBuilder.entries(snapshot: Self.snapshot(base: nil), from: Self.at(10), until: Self.until)
        #expect(without.map(\.date) == [Self.at(10)])
        #expect(without.map(\.parameters.posture) == [.standing])
    }

    @Test("A session interval wins over the schedule")
    func sessionWins() {
        let schedule = [PostureInterval(start: Self.at(10.25), end: Self.until, posture: .reading, positionDelta: 0)]
        let session = [PostureInterval(start: Self.at(10.5), end: Self.at(11), posture: .walking, positionDelta: 0)]
        let snapshot = Self.snapshot(postures: session, base: schedule)
        #expect(SceneTimelineBuilder.parameters(at: Self.at(10.75), snapshot: snapshot).posture == .walking)
        #expect(SceneTimelineBuilder.parameters(at: Self.at(10.3), snapshot: snapshot).posture == .reading)
        #expect(SceneTimelineBuilder.parameters(at: Self.at(12), snapshot: snapshot).posture == .standing, "after the session, as before")
    }

    @Test("Codec: the schedule round-trips; a snapshot without one writes no key and older payloads decode to nil")
    func codecRoundTrip() throws {
        let schedule = Self.schedule(Self.sitting(at: Self.ten(-2)))
        let with = Self.snapshot(base: schedule)
        #expect(try SceneSnapshotCodec.decode(SceneSnapshotCodec.encode(with)) == with)
        let without = try SceneSnapshotCodec.encode(Self.snapshot(base: nil))
        #expect(!String(decoding: without, as: UTF8.self).contains("basePostureTimeline"))
        #expect(try SceneSnapshotCodec.decode(without).basePostureTimeline == nil)
        #expect(Self.snapshot(base: schedule).replacing(base: Self.base, ageLineUntil: nil) == with, "copies carry the schedule")
    }
}
