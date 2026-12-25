import Foundation
import SceneEngine

/// What a touch on the scene Home does (D-UI-25, 25 December 2026; the plan's 3.4 and 3.10 b): the first touch on a part of the
/// picture, on its cell or on the day's sentence answers at the top; the second on the same one opens its page. Another part answers
/// in its turn, and the picture's empty places put the answer away.
///
/// A value the page keeps. The page plays the tick when `asked` changes to something, opens what `touch(_:day:)` returns, and puts
/// the answer away when its time is up (`hold`).
public struct SceneTouch: Sendable, Equatable {

    /// What speaks at the top because it was touched.
    public enum Asked: Sendable, Hashable {
        /// A part: its answer stands in the headline's place (`SceneAnswer`).
        case part(ScenePart)
        /// The day's own sentence: the fact behind it stands under it (`SceneDayAdvice`).
        case day
    }

    /// What was touched.
    public enum Target: Sendable, Hashable {
        /// A part in the picture, its cell in the key row, or a link from outside the app that names it.
        case part(ScenePart)
        /// The words at the top, with the pen line under them.
        case words
        /// The picture where no part is.
        case nothing
    }

    /// What a touch opens.
    public enum Opening: Sendable, Equatable {
        case page(HomeLayout.Entry)
        /// Every reading at once, for a sentence with no page of its own behind it.
        case details
    }

    public private(set) var asked: Asked?

    public init(asked: Asked? = nil) {
        self.asked = asked
    }

    /// The part that answers; nil while the day's sentence stands.
    public var part: ScenePart? {
        guard case .part(let part) = asked else { return nil }
        return part
    }

    /// Takes a touch and says what it opens; nil: nothing. The answer stays while its page is open, so that closing the page
    /// comes back to it. `day`: what stands behind the day's sentence; nil where the words are no advice (a state of the system).
    public mutating func touch(_ target: Target, day: SceneDayAdvice?) -> Opening? {
        switch (target, asked) {
        case (.nothing, _):
            asked = nil
            return nil
        case (.part(let touched), let standing):
            if standing == .part(touched) { return .page(touched.page) }
            asked = .part(touched)
            return nil
        case (.words, .part(let answering)):
            return .page(answering.page)
        case (.words, .day):
            return day?.opening
        case (.words, nil):
            guard let day else { return nil }
            guard day.fact != nil else { return day.opening }
            asked = .day
            return nil
        }
    }

    public mutating func putAway() {
        asked = nil
    }

    /// Whether a finger that went `farthest` points from where it came down still touched what it came down on: up to the distance
    /// from which the Notebook's pull has it (`NotebookMotion.Pull.startDistance`).
    public static func stayed(farthest: Double) -> Bool {
        farthest < NotebookMotion.Pull.startDistance
    }

    /// How long an answer stands before the day's sentence comes back, in seconds; nil: until it is put away. Whoever listens to
    /// the page, steps through it with a switch or reads it very large needs a time of their own.
    public static func hold(voiceOver: Bool, switchControl: Bool, accessibilitySize: Bool) -> TimeInterval? {
        voiceOver || switchControl || accessibilitySize ? nil : NotebookMotion.Answer.hold
    }
}

extension ScenePart {
    /// The part's page: Energy, Recovery, You today.
    public var page: HomeLayout.Entry {
        switch self {
        case .sky: .weather
        case .hill: .slope
        case .you: .figureAge
        }
    }
}
