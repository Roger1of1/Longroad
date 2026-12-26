import AppPresentation
import SwiftUI

/// What stands at the top of the scene Home's picture when something is asked of the person, and what a touch on it does (D-UI-25; D-UI-30
/// since 26 December 2026: an ordinary day has no words there): a focus session's words, a setup sentence or a notice, or a sample day's own.
/// One value, decided in one place (`SceneHomeOverlay.speech`, by `SceneHomeWords`) and drawn by one view (`SceneSpeechView`), so that whoever
/// speaks stands in the same place and the same type. Nothing explains the headline under it (D-UI-29).
struct SceneSpeech {

    /// Who speaks.
    enum Voice: Hashable {
        /// Home, by itself: its words change as paper does (`changesAsPaper`). `place`: the spot in the notebook these words are
        /// known by, so that words a page shows again are simply there.
        case day(place: String)
        /// A sample day's own headline, which changes under a finger in "How it works": the next takes its place at once, in a short fade.
        case sample(String)
    }

    let voice: Voice
    /// The largest words, in the app's language.
    let headline: String
    /// Quieter words under the headline: what a focus session does next.
    var quieter: String? = nil
    /// What a touch on the words does, where they ask for something ("Add your birthday"); nil: they are only words.
    var touch: (() -> Void)? = nil
    /// What the UI tests find the words by; empty: nothing of their own.
    var identifier: String = ""
    /// What VoiceOver says after the headline: what a session does next, or how far a backfill is.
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
    /// The ink of the words over this picture.
    let ink: SceneInk.Words

    @Environment(\.notebookMotion) private var motion

    /// Between the headline and the quieter words under it.
    private static let lineSpacing: CGFloat = 4
    /// How far beyond the words a touch still counts: a headline alone is 36 pt high.
    private static let reach: CGFloat = 4

    /// What fades: the speaker and the quieter words. The day's own sentence changes as paper.
    private struct Change: Hashable {
        let voice: SceneSpeech.Voice
        let quieter: String?
    }

    var body: some View {
        // Another speaker is another view, so the two cross over in place.
        ZStack(alignment: .topLeading) {
            element
                .id(speech.voice)
                .transition(.opacity)
        }
        .animation(
            motion == .still ? nil : NotebookMotion.Answer.words.animation, value: Change(voice: speech.voice, quieter: speech.quieter)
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
            .accessibilityAction(.default, touch)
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
                Text(verbatim: quieter)
                    .notebookText(.secondary, ink: ink.secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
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
        case .sample:
            SceneHeadline(sentence: speech.headline, ink: ink.primary)
        }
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
