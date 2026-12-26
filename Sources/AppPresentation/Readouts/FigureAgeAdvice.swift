import Insights
import VitalsCore

/// What to do with how the person looks today: the blue box of the page You today (D-UI-25, 25 December 2026; the words of
/// `docs/plans/2026-12-25-coast-and-pages.md`, 4.2). Every look has one. Pure.
///
/// An old day asks for the one thing that mends it and promises nothing: a confirmed hard night keeps every morning old for a week
/// (`FigureAgeAdviceTests` holds that to the rule), and a mark the person set themselves lasts until they take it off.
public enum FigureAgeAdvice {

    /// `call`: what the day asks for. A good night is for the harder things, unless the day is to be an easy one for another reason, or over.
    public static func make(_ today: FigureAgeReadout, call: DayCall = .open) -> CatalogLine {
        switch (today.level, today.shownReason) {
        case (.child, _): call == .open ? CatalogLine("detail.advice.goodDay") : child(call)
        case (.middle, .travel): CatalogLine("detail.advice.settle")
        case (.middle, _): CatalogLine("detail.figureAge.action.middle")
        case (.old, .nightHeart): CatalogLine("detail.figureAge.action.heart")
        case (.old, .movement): CatalogLine("detail.figureAge.action.walk")
        case (.old, .strain): CatalogLine("detail.figureAge.action.strain")
        case (.old, .unwell): CatalogLine("detail.figureAge.action.unwell")
        case (.old, _): CatalogLine("detail.figureAge.action.old")
        }
    }

    /// Under "You slept longer. You may feel like a kid today" a bare "Take it easy today" would read as a mistake, and "you rested poorly last
    /// night" as the opposite: the box says that it knows.
    private static func child(_ call: DayCall) -> CatalogLine {
        switch call {
        case .easy(.lowRecovery): CatalogLine("detail.figureAge.action.child.lowWeek")
        case .easy(.hardNight): CatalogLine("detail.figureAge.action.child.easy")
        default: call.sentence ?? CatalogLine("detail.advice.goodDay")
        }
    }
}
