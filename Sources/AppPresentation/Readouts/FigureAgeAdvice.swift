import Insights
import VitalsCore

/// What to do with how the person looks today: the blue box of the page You today (D-UI-25, 25 December 2026; the words of
/// `docs/plans/2026-12-25-coast-and-pages.md`, 4.2). Every look has one. Pure.
///
/// An old day asks for the one thing that mends it and promises nothing: a confirmed hard night keeps every morning old for a week
/// (`FigureAgeAdviceTests` holds that to the rule), and a mark the person set themselves lasts until they take it off.
public enum FigureAgeAdvice {

    /// `call`: what the day asks for. A good night is for the harder things, unless the day is to be an easy one for another reason, or over.
    /// Where Home says when to be in bed, that is what helps every look. `isEvening` (`DayCall.isEvening`): what an old look would do with the
    /// day has to wait, and going to bed earlier is what is left; a mark that is on is taken back at any hour.
    public static func make(_ today: FigureAgeReadout, call: DayCall, isEvening: Bool) -> CatalogLine {
        if let bedtime = call.bedSentence { return bedtime }
        switch (today.level, today.shownReason) {
        case (.child, _): return call == .open ? CatalogLine("detail.advice.goodDay") : child(call)
        case (.middle, .travel): return CatalogLine("detail.advice.settle")
        case (.middle, _): return CatalogLine("detail.figureAge.action.middle")
        case (.old, .unwell): return CatalogLine("detail.figureAge.action.unwell")
        case (.old, .movement): return CatalogLine(isEvening ? "detail.figureAge.action.walk.tomorrow" : "detail.figureAge.action.walk")
        case (.old, .nightHeart) where !isEvening: return CatalogLine("detail.figureAge.action.heart")
        case (.old, .strain) where !isEvening: return CatalogLine("detail.figureAge.action.strain")
        case (.old, _): return CatalogLine("detail.figureAge.action.old")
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
