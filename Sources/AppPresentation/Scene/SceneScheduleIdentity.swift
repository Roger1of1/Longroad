import FocusSession
import Foundation
import SceneEngine

/// The identity of Home's scene schedule (`SceneSchedule` in SceneRendering: the snapshot's transitions and every minute). Home's
/// picture and its idle Notes section take it as their `.id`, so that their `TimelineView` starts a new schedule from the moment
/// the schedule's moments change.
///
/// It holds what decides those moments (`SceneTimelineBuilder.entries`): the weather transitions, the session's posture intervals
/// (start, end, posture), the base posture's change points (start, posture), the 20:00 entry, the age line's end and whether the
/// sky is blank (a blank sky sets the weather timeline aside), with the session's start and end.
///
/// It leaves out the snapshot's write time (`generatedAt`), which every scene refresh moves: the live refresh about every five
/// minutes in front, each health delivery in the foreground. Keyed on it, each refresh tore down and rebuilt the picture, its
/// figure's clock (the held pose, the posture blend's `resumesHold`) and the idle Notes section with VoiceOver's focus in it (UI
/// review U3, 8 November 2026). It leaves out what a refresh moves without moving a moment, too: the figure's position, a walk's
/// share of it (`positionDelta`, from the steps at the refresh) and a base interval's end (the widget's horizon). A new snapshot
/// with the same identity is still drawn at once (the picture reads the model); only its schedule is kept.
public struct SceneScheduleIdentity: Hashable, Sendable {

    /// One interval's moments: when it starts, when it ends (nil where the schedule reads no end) and its posture.
    struct Change: Hashable, Sendable {
        let start: Date
        let end: Date?
        let posture: Posture
    }

    /// One weather transition.
    struct Sky: Hashable, Sendable {
        let at: Date
        let weather: Weather
    }

    /// Whether a picture is drawn at all: no snapshot (locked, before the first run) is not the same schedule as a snapshot
    /// without moments.
    let drawn: Bool
    let weather: [Sky]
    let session: [Change]
    let base: [Change]?
    let eveningEntryAt: Date?
    let ageLineUntil: Date?
    let blankSky: Bool
    let sessionStart: Date?
    let sessionEnd: Date?

    /// `drawn`: the snapshot Home draws (`SceneScreenModel.drawnSnapshot`), nil when it draws none; `session`: the model's.
    public init(drawn: SceneSnapshot?, session: FocusSessionState?) {
        let blank: Bool = drawn?.base.sketch.contains(.emptySky) ?? false
        self.drawn = drawn != nil
        weather = blank ? [] : drawn?.weatherTimeline.map { Sky(at: $0.at, weather: $0.weather) } ?? []
        self.session = drawn?.postureTimeline.map { Change(start: $0.start, end: $0.end, posture: $0.posture) } ?? []
        base = drawn?.basePostureTimeline.map { intervals in
            intervals.map { Change(start: $0.start, end: nil, posture: $0.posture) }
        }
        eveningEntryAt = drawn?.eveningEntryAt
        ageLineUntil = drawn?.ageLineUntil
        blankSky = blank
        sessionStart = session?.start
        sessionEnd = session?.end
    }
}

extension SceneScreenModel {
    /// The identity of the schedule Home draws `drawn` on (`SceneScheduleIdentity`): the picture and the idle Notes share it.
    public func sceneScheduleIdentity(drawn: SceneSnapshot?) -> SceneScheduleIdentity {
        SceneScheduleIdentity(drawn: drawn, session: session)
    }
}
