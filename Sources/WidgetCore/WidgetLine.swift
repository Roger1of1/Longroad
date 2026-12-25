import Foundation
import VitalsCore

/// The words over the picture of one entry of the Home Screen widget's timeline, and what a touch does there (25 December 2026,
/// D-UI-25): `WidgetFacts` says the words, `WidgetTap` whether the answer stands. The view draws it and decides nothing.
public struct WidgetLine: Sendable, Equatable {
    /// The words that stand: the line at rest alone, or all three of the answer.
    public let words: WidgetFacts.Words
    /// What a touch on him or on the line turns them into, drawn with the touch itself and not after a reload. nil: there is no control,
    /// and a touch there opens the app as it does anywhere else. That is so while the answer stands (the first touch answers, the
    /// second opens the app), and where there is nothing to answer.
    public let answer: WidgetFacts.Words?
    /// The small line "Tap for more" (`WidgetFacts.tapHint`) belongs under it: under every line at rest, never under an answer, and only
    /// until it has been learned (`WidgetTap.lessons`).
    public let showsHint: Bool
    /// While the answer stands, what the line it answered was about: the app opens on it (`WidgetCoreConstants.sceneURL(answering:)`).
    public let about: WidgetFacts.Part?

    public init(
        words: WidgetFacts.Words, answer: WidgetFacts.Words? = nil, showsHint: Bool = false, about: WidgetFacts.Part? = nil
    ) {
        self.words = words
        self.answer = answer
        self.showsHint = showsHint
        self.about = about
    }

    /// The words of `saying` at `date` on the widget of `size`, after the touch `tap` remembers.
    init(saying: WidgetFacts.Saying, tap: WidgetTap?, at date: Date, size: String) {
        if let answer = saying.answer, tap?.stands(at: date, size: size) == true {
            self.init(words: answer, about: saying.about)
        } else {
            self.init(words: saying.rest, answer: saying.answer, showsHint: saying.answer != nil && WidgetTap.teaches(tap))
        }
    }

    /// The line for VoiceOver, with everything a touch would turn it into right after it. The answer itself is another element, and gone
    /// after ten seconds: nobody who listens has to find it in time.
    public func spoken(_ language: CopyLanguage) -> String {
        let now: String = words.spoken(language)
        guard let answer else { return now }
        let whole: String = answer.spoken(language)
        return answer.line == words.line ? whole : now + WidgetFacts.stop.text(language) + whole
    }
}
