import Foundation

/// What a page behind a tap on Home says before anything else (`docs/plans/2026-12-25-coast-and-pages.md`, section 4.1): how am I, compared
/// with what, and what do I do today. The answer as a sentence, the number beside the usual in one line, and what to do with it, the
/// blue box. Everything else on a page explains it, and how it is calculated stays folded.
///
/// Pure: every state of every page is decided in this folder (`RecoveryPage`, `EnergyPage`, `YouPage`, `StepsPage`) and tested against the
/// catalogue in both languages; the app draws it (`PageHead`).
public struct PageAnswer: Sendable, Equatable {
    public let headline: CatalogLine
    /// Nil where there is nothing to set the answer beside.
    public let line: CatalogLine?
    /// Never nil where there is a reading.
    public let advice: CatalogLine?

    public init(headline: CatalogLine, line: CatalogLine? = nil, advice: CatalogLine? = nil) {
        self.headline = headline
        self.line = line
        self.advice = advice
    }

    /// Under the person's own mark that they are unwell every page says the same, also the one whose box would tell how to fill in what is
    /// missing. (You today says something else: how to take the mark back.)
    func yielding(to call: DayCall) -> PageAnswer {
        call == .easy(.unwell) ? PageAnswer(headline: headline, line: line, advice: call.sentence) : self
    }
}
