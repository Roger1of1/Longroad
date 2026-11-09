import AppPresentation
import Foundation
import SceneEngine
import SceneRendering
import SwiftUI

/// The schedule Home's text is read on (8 November 2026, UI review U5): the verdict's card with the session entry, the Notes
/// entries, the locked Home's session card and the footer. It is the picture's schedule (`SceneSchedule`: the drawn snapshot's
/// transitions and every minute) with, during a focus session, the session's own boundaries (`FocusPanelState.boundaries(of:)`:
/// each stretch's start and end, the timeout), merged by `MergedMoments`, so that the entry changes its stretch and the footer
/// its button on the second the session does, even with no drawn snapshot (locked) or one written before the session. The timer
/// shape and the progress word tick every second inside the session entry (`SessionEntry`). Before, the whole card, the open
/// Notes entries and the footer were rebuilt every second of a session, each time resolving the chrome and building the full
/// scene parameters.
struct HomeTextSchedule: TimelineSchedule, Sendable {
    let snapshot: SceneSnapshot?
    let boundaries: [Date]

    func entries(from startDate: Date, mode: TimelineScheduleMode) -> MergedMoments<SceneSchedule.Entries> {
        MergedMoments(SceneSchedule(snapshot: snapshot).entries(from: startDate, mode: mode), merging: boundaries, after: startDate)
    }
}

/// Home's text on its schedule (`HomeTextSchedule`), started afresh when the schedule's moments or the session change
/// (`SceneScheduleIdentity`, which the picture shares) and kept across the refreshes that only write a new snapshot.
struct HomeTextTimeline<Content: View>: View {
    let model: SceneScreenModel
    /// Started afresh when the schedule's moments change (true). False for the footer, whose "Start focus" turns into "End focus"
    /// in place, the same view (A1), so that VoiceOver's focus stays on it as the session starts; it reads the new schedule as
    /// SwiftUI hands it over, and the model's changes at once.
    var restarts: Bool = true
    @ViewBuilder let content: (Date) -> Content

    var body: some View {
        let drawn: SceneSnapshot? = model.drawnSnapshot
        let schedule = HomeTextSchedule(snapshot: drawn, boundaries: model.sessionBoundaries)
        let identity: AnyHashable = restarts ? AnyHashable(model.sceneScheduleIdentity(drawn: drawn)) : AnyHashable(0)
        TimelineView(schedule) { context in
            content(AppClock.shown(context.date))
        }
        .id(identity)
    }
}
