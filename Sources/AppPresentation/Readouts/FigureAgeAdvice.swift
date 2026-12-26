import Insights
import VitalsCore

/// What to do with how the person looks today: the blue box of the page You today (D-UI-25, 25 December 2026; the words of
/// `docs/plans/2026-12-25-coast-and-pages.md`, 4.2). Every look has one. Pure.
///
/// Each morning is judged afresh, so a day that looks old after a short night, a late one or a day with few steps is over by the next
/// morning. A hard night is not: a confirmed one keeps every morning old for a week (`FigureAgeAdviceTests` holds the sentence to the
/// rule), so that day never promises tomorrow. A mark the person set themselves lasts until they take it off.
public enum FigureAgeAdvice {

    /// `call`: what Home asks of the day. A good night is for the harder things, unless the day is to be an easy one for another reason.
    public static func make(_ today: FigureAgeReadout, call: DayCall = .open) -> CatalogLine {
        switch (today.level, today.shownReason) {
        case (.child, _): call == .open ? CatalogLine("detail.figureAge.action.child") : child(call)
        case (.middle, .travel): CatalogLine("detail.advice.settle")
        case (.middle, _): CatalogLine("detail.figureAge.action.middle")
        case (.old, .movement): CatalogLine("detail.figureAge.action.walk")
        case (.old, .strain): CatalogLine("detail.figureAge.action.strain")
        case (.old, .unwell): CatalogLine("detail.figureAge.action.unwell")
        case (.old, _): CatalogLine("detail.figureAge.action.old")
        }
    }

    /// Under "You slept longer. You may feel like a kid today" a bare "Take it easy today" would read as a mistake, and "Last night was a hard
    /// one" as the opposite: the box says that it knows.
    private static func child(_ call: DayCall) -> CatalogLine {
        switch call {
        case .easy(.lowRecovery): CatalogLine("detail.figureAge.action.child.lowWeek")
        case .easy(.hardNight): CatalogLine("detail.figureAge.action.child.easy")
        default: call.sentence ?? CatalogLine("detail.figureAge.action.child")
        }
    }
}
