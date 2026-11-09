import FocusSession
import Foundation
import SceneEngine
import Testing
@testable import AppPresentation

/// Home's schedule identity (UI review U3, 8 November 2026): a refresh that only writes a new snapshot keeps the picture, its
/// figure's clock and the idle Notes; a change of the schedule's moments or of the session starts a new schedule.
@Suite("Home's schedule identity SceneScheduleIdentity")
struct SceneScheduleIdentityTests {

    private static let now = ReadoutFixtures.now

    private static func snapshot(
        generatedAt: Date = now, position: Double = 0.4, weather: [WeatherTransition] = [], posture: [PostureInterval] = [],
        base: [PostureInterval]? = nil, sketch: SketchFlags = [], eveningEntryAt: Date? = nil
    ) -> SceneSnapshot {
        let template: SceneParameters = ReadoutFixtures.snapshot().base
        let parameters = SceneParameters(
            slopeTier: template.slopeTier, position: position, projectedPosition: nil, weather: template.weather, body: template.body,
            spirit: template.spirit, posture: template.posture, keyframePhase: 0, sketch: sketch, figureOpacity: 1, subtitle: "",
            ageLine: "", sceneVersion: SceneEngine.version
        )
        return SceneSnapshot(
            base: parameters, generatedAt: generatedAt, weatherTimeline: weather, postureTimeline: posture,
            eveningEntryAt: eveningEntryAt, ageLineUntil: nil, eveningSubtitle: nil, basePostureTimeline: base
        )
    }

    private static func hours(_ value: Double) -> Date {
        now.addingTimeInterval(ReadoutFixtures.hours(value))
    }

    @Test("A refresh that moves only the write time, the figure's position, a walk's step share or a base interval's end keeps the identity")
    func aRefreshKeepsTheIdentity() {
        let sky: [WeatherTransition] = [WeatherTransition(at: Self.hours(4), weather: .cloudy)]
        let walk = PostureInterval(start: Self.hours(1), end: Self.hours(1.1), posture: .walking, positionDelta: 0.02)
        let sit = PostureInterval(start: Self.hours(0.2), end: Self.hours(12), posture: .reading, positionDelta: 0)
        let before = Self.snapshot(weather: sky, posture: [walk], base: [sit], eveningEntryAt: Self.hours(10))
        let after = Self.snapshot(
            generatedAt: Self.hours(5.0 / 60), position: 0.45, weather: sky,
            posture: [PostureInterval(start: walk.start, end: walk.end, posture: .walking, positionDelta: 0.03)],
            base: [PostureInterval(start: sit.start, end: Self.hours(13), posture: .reading, positionDelta: 0)],
            eveningEntryAt: Self.hours(10)
        )
        #expect(SceneScheduleIdentity(drawn: before, session: nil) == SceneScheduleIdentity(drawn: after, session: nil))
    }

    @Test("A new weather transition, a base posture change point, the 20:00 entry or a blank sky changes it")
    func aNewMomentChangesTheIdentity() {
        let plain = SceneScheduleIdentity(drawn: Self.snapshot(), session: nil)
        let sky = [WeatherTransition(at: Self.hours(4), weather: .rain)]
        #expect(SceneScheduleIdentity(drawn: Self.snapshot(weather: sky), session: nil) != plain)
        let rest = [PostureInterval(start: Self.hours(9), end: Self.hours(12), posture: .resting, positionDelta: 0)]
        #expect(SceneScheduleIdentity(drawn: Self.snapshot(base: rest), session: nil) != plain)
        #expect(SceneScheduleIdentity(drawn: Self.snapshot(eveningEntryAt: Self.hours(10)), session: nil) != plain)
        #expect(SceneScheduleIdentity(drawn: Self.snapshot(sketch: [.emptySky]), session: nil) != plain)
        #expect(SceneScheduleIdentity(drawn: nil, session: nil) != plain, "no picture drawn (locked)")
    }

    @Test("A blank sky sets the weather timeline aside: a new forecast under it keeps the identity")
    func aBlankSkyIgnoresTheForecast() {
        let blank = SceneScheduleIdentity(drawn: Self.snapshot(sketch: [.emptySky]), session: nil)
        let forecast = [WeatherTransition(at: Self.hours(4), weather: .cloudy)]
        #expect(SceneScheduleIdentity(drawn: Self.snapshot(weather: forecast, sketch: [.emptySky]), session: nil) == blank)
    }

    @Test("A session's start and end change it")
    func theSessionChangesTheIdentity() {
        let drawn = Self.snapshot()
        let idle = SceneScheduleIdentity(drawn: drawn, session: nil)
        let started = FocusSessionState(
            id: UUID(), kind: .reading, start: Self.now, rhythm: FocusConstants.Rhythms.steady, statusTier: .steady, plannedSegments: []
        )
        var ended = started
        ended.end = Self.hours(1)
        let running = SceneScheduleIdentity(drawn: drawn, session: started)
        #expect(running != idle)
        #expect(SceneScheduleIdentity(drawn: drawn, session: ended) != running)
    }
}
