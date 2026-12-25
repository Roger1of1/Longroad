import Foundation
import SceneEngine
import VitalsCore

/// The words in the sky of one entry of the Home Screen widget's timeline, and what a touch on him does there (25 December 2026,
/// D-UI-25): `WidgetFacts` says the words, `WidgetTap` which answer comes. The view draws it and decides nothing.
public struct WidgetLine: Sendable, Equatable {
    /// The line that stands: the one at rest, or the answer to the last touch.
    public let text: String
    /// What a touch on him does; nil: there is no control over him, and a touch there opens the app as it does anywhere else. That
    /// is so while an answer stands (the first touch answers, the second opens the app), and where there is nothing to answer.
    public let touch: Touch?
    /// The small line "Tap for why" (`WidgetFacts.tapHint`) belongs under it: under the day's line, never under his reason or an
    /// answer, and only until it has been learned (`WidgetTap.lessons`).
    public let showsHint: Bool
    /// The part of the picture the answer that stands speaks for: the app opens on it (`WidgetCoreConstants.sceneURL(answering:)`).
    public let answering: WidgetFacts.Part?

    public struct Touch: Sendable, Equatable {
        /// The line the touch turns the words into, drawn with the touch itself and not after a reload.
        public let answer: String
        /// The number of that answer in the round, which the intent stores (`WidgetTap.touched`).
        public let turn: Int

        public init(answer: String, turn: Int) {
            self.answer = answer
            self.turn = turn
        }
    }

    public init(text: String, touch: Touch? = nil, showsHint: Bool = false, answering: WidgetFacts.Part? = nil) {
        self.text = text
        self.touch = touch
        self.showsHint = showsHint
        self.answering = answering
    }

    /// The line of the words `words` at `date` on the widget of `size`, after the touches `tap` remembers.
    init(words: WidgetFacts.Words, tap: WidgetTap?, at date: Date, size: String, calendar: Calendar) {
        func answer(_ number: Int) -> WidgetFacts.Line? {
            words.answers.isEmpty ? nil : words.answers[(max(number, 1) - 1) % words.answers.count]
        }
        if let number = tap?.standing(at: date, size: size, calendar: calendar), let answer = answer(number) {
            self.init(text: answer.text, answering: answer.part)
            return
        }
        let turn: Int = WidgetTap.next(after: tap, at: date, size: size, calendar: calendar)
        let touch: Touch? = answer(turn).map { Touch(answer: $0.text, turn: turn) }
        self.init(
            text: words.resting.text, touch: touch,
            showsHint: touch != nil && words.resting.part == nil && WidgetTap.teaches(tap)
        )
    }
}
