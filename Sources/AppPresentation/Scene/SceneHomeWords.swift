import Foundation
import Insights
import SceneEngine

/// What the scene Home still says in words (D-UI-30, 26 December 2026; `docs/plans/2026-12-26-picture-alone-and-living-widget.md`, 2.2):
/// only what asks the person for something, or answers what they have just done. Nil on every other day: the picture stands alone, and
/// what only tells of the day is what Details says first (`DayLine`).
///
/// The first of these that holds:
///
/// | Says | When |
/// |---|---|
/// | `notice` | something they asked for did not start or was not kept (three seconds), while a session runs too |
/// | `session` | a focus session runs: until when, and what comes next (`SceneSessionWords`) |
/// | `setup` | only they can do it, in Health or in Settings |
/// | `trialEnding` | the trial's last day: one small line with its link |
///
/// A notification's landing card stands beside all of them (`SceneScreenModel.landing`). The sample day and the first screen have words of
/// their own (`SampleHomePlan`). Pure; tested on Linux too.
public enum SceneHomeWords: Sendable, Equatable {
    case notice(SceneNotice)
    case session
    case setup(SetupPrompt)
    case trialEnding

    /// `isInSession`: Home shows a running session (never while the entitlement is pending, `SceneScreenModel.panel(at:under:)`).
    public static func resolve(chrome: SceneChromeState, isInSession: Bool) -> SceneHomeWords? {
        if case .notice(let notice) = chrome { return .notice(notice) }
        if isInSession { return .session }
        return switch chrome {
        case .setup(let prompt): .setup(prompt)
        case .trialEndingSoon: .trialEnding
        // What only tells of the day; and where nothing is decided yet, or the locked page stands.
        case .subtitle, .firstRun, .empty, .notice, .pendingEntitlement, .locked: nil
        }
    }
}

/// The day in one sentence: the title of Details, and what a sample day says over its picture (D-UI-30, 26 December 2026; until then the
/// scene Home's own headline).
///
/// It is the day's whatever Home says at the moment: while Home asks for a birthday or tells of a focus session, Details still begins with
/// the day.
public enum DayLine: Sendable, Equatable {
    /// The day's own, in the app's language already: its advice, or what the system waits for ("Waiting on sleep data").
    case sentence(String)
    /// A day without one is told by a part of the picture (`SceneAnswer.speaker`).
    case part(ScenePart)

    /// `sentence`: the drawn picture's (`SceneScreenModel.daySentence(at:under:)`). `parts`: the parts that have something to say, none until
    /// Home's readings are read. Nil: nothing is known yet.
    public static func make(
        sentence: String?, parts: [ScenePart], person: FigureAgeReadout.State, sky: WeatherReadout.State
    ) -> DayLine? {
        if let sentence, !sentence.isEmpty { return .sentence(sentence) }
        return SceneAnswer.speaker(among: parts, person: person, sky: sky).map(DayLine.part)
    }
}
