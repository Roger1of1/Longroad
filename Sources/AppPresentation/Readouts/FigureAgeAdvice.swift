import Insights
import VitalsCore

/// What to do with how the person looks today, on the page You today (D-UI-25, 25 December 2026): first what could change it, then, in
/// a quieter line, how long it lasts. Pure.
///
/// Each morning is judged afresh, so a day that looks old after a short night, a late one or a day with few steps is over by the next
/// morning. A hard night is not: a confirmed one keeps every morning old for a week (`FigureAgeAdviceTests` holds the sentence to the
/// rule), so that day says a week and never promises tomorrow. A mark the person set themselves lasts until they take it off.
public struct FigureAgeAdvice: Sendable, Equatable {
    public let sentence: CatalogLine
    public let note: CatalogLine?

    init(_ key: String, note: String? = nil) {
        sentence = CatalogLine(key)
        self.note = note.map { CatalogLine($0) }
    }

    /// Nil where there is nothing to do: an ordinary day, and a travel day, which is not compared.
    public static func make(_ today: FigureAgeReadout) -> FigureAgeAdvice? {
        let freshStart = "detail.figureAge.action.freshStart"
        return switch (today.level, today.shownReason) {
        case (.child, _): FigureAgeAdvice("detail.figureAge.action.child")
        case (.middle, _): nil
        case (.old, .movement): FigureAgeAdvice("detail.figureAge.action.walk", note: freshStart)
        case (.old, .strain): FigureAgeAdvice("detail.figureAge.action.strain")
        case (.old, .unwell): FigureAgeAdvice("detail.figureAge.action.unwell")
        case (.old, _): FigureAgeAdvice("detail.figureAge.action.old", note: freshStart)
        }
    }
}
