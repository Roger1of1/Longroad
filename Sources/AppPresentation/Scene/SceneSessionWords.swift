import Foundation
import VitalsCore

/// What the scene Home says while a focus session runs (D-UI-25, 25 December 2026; the plan's 3.10 j and 3.12 g): the session
/// itself, in the headline's place, until about when; and quietly under it what comes next. A part that is touched still answers,
/// and these words come back after it, as the day's sentence does on any other day.
///
/// Pure: from the session's stretch as Home's session entry has it (`FocusPanelState`).
public struct SceneSessionWords: Sendable, Equatable {
    /// "Focus until about 10:20 AM". A workout has no end of its own, so there it is what ends it.
    public let headline: CatalogLine
    /// "Then walk 10 min", "Then back to it"; in a workout, where to start one. Nil where nothing follows the stretch.
    public let next: CatalogLine?

    /// `end`: when the stretch is over (said to five minutes, `ApproximateClock.fiveMinutes`). `nextWalkMinutes`: the walk after a
    /// focused stretch, where there is one. `returnsToFocus`: a focused stretch follows the walk; after the last one before the limit the
    /// session is over. `mentionsWhoop`: the nights come from WHOOP, which can start a workout too. Nil where no session runs.
    public static func make(
        stage: HomeLayout.SessionStage, end: Date, nextWalkMinutes: Int?, returnsToFocus: Bool, mentionsWhoop: Bool, at now: Date,
        calendar: Calendar
    ) -> SceneSessionWords? {
        let shownEnd: Date = ApproximateClock.fiveMinutes(end, after: now, calendar: calendar)
        switch stage {
        case .idle:
            return nil
        case .reading:
            return SceneSessionWords(
                headline: CatalogLine("focus.until \(CatalogLine.text)", .time(shownEnd)),
                next: nextWalkMinutes.map { CatalogLine("focus.reading.next \(CatalogLine.number)", .count($0)) }
            )
        case .walking:
            return SceneSessionWords(
                headline: CatalogLine("focus.walk.until \(CatalogLine.text)", .time(shownEnd)),
                next: returnsToFocus ? CatalogLine("focus.walk.next") : nil
            )
        case .exercising:
            return SceneSessionWords(
                headline: CatalogLine("focus.exercise.title"),
                next: CatalogLine(mentionsWhoop ? "focus.exercise.hint.whoop" : "focus.exercise.hint")
            )
        }
    }
}
