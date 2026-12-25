import AppPresentation
import SwiftUI

/// What stands at the top of the scene Home's picture at one moment, and what a touch on it does (D-UI-25, 25 December 2026): the
/// day's sentence, the answer of the part that was touched, or a sample day's own words. One value, decided in one place
/// (`SceneHomeOverlay.speech`) and drawn by one view (`SceneSpeechView`), so that whoever speaks stands in the same place and the
/// same type, and gives way to the next in the same way.
struct SceneSpeech {

    /// Who speaks.
    enum Voice: Hashable {
        /// Home, by itself: its words change as paper does (`changesAsPaper`). `place`: the spot in the notebook these words are
        /// known by, so that words a page shows again are simply there.
        case day(place: String)
        /// Words that answer a finger, or that it asked for: others take their place at once, in a short fade.
        case answer(String)
    }

    /// The one line under the words.
    enum Below: Hashable {
        /// The fact behind the words, in pen with a chevron: a touch opens its page.
        case fact(String)
        /// What can be touched, said quietly until something has been (`SceneTouchHint`).
        case hint(String)
    }

    let voice: Voice
    /// The largest words, in the app's language.
    let headline: String
    /// Quieter words between the headline and the line below it.
    var quieter: String? = nil
    var below: Below? = nil
    /// What a touch on the words does; nil: they are only words.
    var touch: (() -> Void)? = nil
    /// What VoiceOver's double tap does, where it goes further than the first touch; nil: the same.
    var open: (() -> Void)? = nil
    /// What the UI tests find the words by; empty: nothing of their own.
    var identifier: String = ""
    /// What VoiceOver says after the headline: the facts, or how far a backfill is.
    var spokenValue: Text? = nil
    /// What VoiceOver says a double tap does, where the words do not.
    var spokenHint: Text? = nil
    /// The words say how the person is.
    var isPrivate: Bool = false
}

/// The words of a `SceneSpeech` over the picture. The headline stands on one line where it fits, else broken after its first clause
/// (`HeadlineBreak`), else wrapped; it is never cut off. Words that can be touched are one button, as large as they are and at least
/// 44 pt high. For VoiceOver they are one element that says the whole sentence.
struct SceneSpeechView: View {
    let speech: SceneSpeech
    /// The ink of the words over this picture, and the pen's (nil: the pen's own colour, on paper).
    let ink: SceneInk.Words
    let penInk: Color?

    @Environment(\.notebookMotion) private var motion

    /// Between the headline and the lines under it.
    private static let lineSpacing: CGFloat = 4
    /// How far beyond the words a touch still counts: a headline alone is 36 pt high.
    private static let reach: CGFloat = 4

    /// What fades: the speaker, the quieter words and the line below. The day's own sentence changes as paper.
    private struct Change: Hashable {
        let voice: SceneSpeech.Voice
        let quieter: String?
        let below: SceneSpeech.Below?
    }

    var body: some View {
        // Another speaker is another view, so the two cross over in place.
        ZStack(alignment: .topLeading) {
            element
                .id(speech.voice)
                .transition(.opacity)
        }
        .animation(
            motion == .still ? nil : NotebookMotion.Answer.words.animation,
            value: Change(voice: speech.voice, quieter: speech.quieter, below: speech.below)
        )
    }

    @ViewBuilder
    private var element: some View {
        if let touch = speech.touch {
            Button(action: touch) {
                words
                    .padding(.vertical, Self.reach)
                    .contentShape(.rect)
                    .padding(.vertical, -Self.reach)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: speech.headline))
            .accessibilityValue(speech.spokenValue ?? Text(verbatim: ""))
            .accessibilityHint(speech.spokenHint ?? Text(verbatim: ""))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { (speech.open ?? touch)() }
            .accessibilityIdentifier(speech.identifier)
        } else {
            words
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: speech.headline))
                .accessibilityValue(speech.spokenValue ?? Text(verbatim: ""))
                .accessibilityAddTraits(.isStaticText)
                .accessibilityIdentifier(speech.identifier)
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: Self.lineSpacing) {
            headline
            if let quieter = speech.quieter {
                line(quieter, .secondary, ink.secondary)
                    .transition(.opacity)
            }
            if let below = speech.below {
                belowLine(below)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .privacySensitive(speech.isPrivate)
    }

    @ViewBuilder
    private var headline: some View {
        switch speech.voice {
        case .day(let place):
            SceneHeadline(sentence: speech.headline, ink: ink.primary)
                .changesAsPaper(at: place, content: MotionFingerprint.of(speech.headline))
        case .answer:
            SceneHeadline(sentence: speech.headline, ink: ink.primary)
        }
    }

    @ViewBuilder
    private func belowLine(_ below: SceneSpeech.Below) -> some View {
        switch below {
        case .fact(let fact):
            let pen: Color = penInk ?? NotebookColor.pen.color
            LabelStampLayout(alignment: .center, gap: 2) {
                line(fact, .link, pen)
                LinkChevron()
                    .foregroundStyle(pen)
            }
        case .hint(let hint):
            line(hint, .secondary, ink.secondary)
        }
    }

    private func line(_ text: String, _ style: NotebookTextStyle, _ ink: Color) -> some View {
        Text(verbatim: text)
            .notebookText(style, ink: ink)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The largest words over the picture, whoever says them: on one line, else on two with the break after the first clause, else
/// wrapped as they come (D-UI-25, the plan's 3.10 b).
private struct SceneHeadline: View {
    let sentence: String
    let ink: Color

    var body: some View {
        ViewThatFits(in: .horizontal) {
            words(sentence)
            if let broken = HeadlineBreak.broken(sentence) {
                words(broken)
            }
            words(sentence)
        }
    }

    private func words(_ text: String) -> some View {
        Text(verbatim: text)
            .notebookText(.homeVerdict, ink: ink)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}
