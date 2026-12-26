import AppPresentation
import SwiftUI

/// What the scene Home wears when it draws a sample day instead of the person's own (D-UI-25, 24 December 2026; since D-UI-29, a day later,
/// one day without choices on the first screen and on Home: `docs/plans/2026-12-25-coast-and-pages.md`, 8.2): a stamp where the date
/// stands, the words under the header, and the card at the foot. `HomeScenePage` draws the rest (the picture over the whole screen, its
/// light, the figure, the words' ink and where they scroll, the marks on the ground and the line that says what can be tapped) exactly as
/// on a real day.
///
/// **How to build a sample day on it.** Keep the models over the sample as `ExampleHomeScreen` does, load them before the page is
/// shown (until then the page has no picture to draw), and hand the page the sample's moment and this value:
///
///     HomeScenePage(
///         model: shown.scene, homeFrame: { date in frame(at: date, of: shown) }, mentionsWhoop: false, noted: nil, actions: actions,
///         fixedTime: shown.home.now, sample: SceneSampleChrome(day: shown.home.day.rawValue, stamp: …, foot: …)
///     )
///     .modifier(HomePictureCover(hidesPicture: detail != nil))
///
/// The plan's modes are four fillings of it:
///
/// | Mode | `headline` | `line` | `choices` | `foot` | `showsDetails` |
/// |---|---|---|---|---|---|
/// | first screen | what the app is | its quieter sentence | nil | two buttons | no |
/// | looking | nil: the sample's own sentence | nil | nil | one | yes |
/// | waiting, once Health was asked | the status sentence, with `progress` or `link` as it needs | nil | nil | nil: Home's own marks | yes |
/// | from Settings | what the app is, then what the taken day means | its quieter sentence | the three days, with a prompt | "Close" | no |
///
/// - **`fixedTime`** is the page's one clock: the picture and its daylight, the words' ink, the geometry and the dates handed to
///   `homeFrame` are all that moment. Only the figure moves.
/// - **`day`** names the sample drawn. Give the same page another model and another `day` and the picture dissolves to it in place
///   (0.35 s; a plain 0.2 s fade with Reduce Motion). Never swap the page itself: its view identity is what makes the dissolve.
/// - **The words.** The headline is a plain `String` in the app's language (`String(localized: "…")`), because the page breaks it
///   at its clause where one line cannot hold it. Words change with a quick fade the moment the values change.
/// - **The picture's parts** open their pages at a touch, as on Home (`actions.openDetail`); the caller puts up the sample's own
///   (`SampleSheets`). While the days to try stand in the card nothing opens: a tap on the person draws the next day.
/// - **The days to try** are outlined 44-pt cells, side by side in equal columns, one under the other at the accessibility text sizes. The
///   chosen one is blue and, for VoiceOver, selected. The page plays the selection tick itself.
/// - **The buttons.** Two stand at the card's two ends; one alone takes the card's whole width. Without a card (nil) Home's own marks stand
///   on the ground, as on the person's own day: the grabber, and the quick note's (`actions.checkIn`), which is really theirs.
/// - **The header's mark** calls `actions.openNotebook`; it is off until asked for. Without Details there is no grabber either and a drag up
///   does nothing. The rest of `actions` is never called by a sample page.
/// - **The opening** never plays: a sample is simply there. To fade from it to the real page without the real page's cold-launch
///   opening on top, give that page `playsOpening: false`.
/// - **VoiceOver** reads the headline, the line, the link, the picture's description (with an action for each page), the header, the
///   prompt and the days to try, and the buttons, in that order.
/// - **Every text but the headline** is a catalogue key; its ink, face and Dynamic Type are the page's. Write a key as a literal
///   inside `LocalizedStringKey("…")`, or as a `case …: "…"` arm: those are what `tools/strings.py check` looks up in the catalogue.
struct SceneSampleChrome {
    /// The sample drawn, by name.
    let day: String
    /// Where the date stands on the person's own day; outlined, so that it reads as a stamp and not as a date.
    let stamp: LocalizedStringKey
    /// The largest words; nil for the sample day's own sentence.
    var headline: Headline? = nil
    /// The quieter words under the headline; nil for none.
    var line: LocalizedStringKey? = nil
    /// The thin rule under the words, filled to this share (0 to 1); nil for none. VoiceOver hears it in words, as on Home.
    var progress: Double? = nil
    /// A pen link under the words; nil for none.
    var link: Link? = nil
    /// The days to try, in a row over the card's button; nil for none.
    var choices: Choices? = nil
    /// The card at the foot; nil: none, and Home's own marks stand there.
    let foot: Foot?
    /// The header's Details button, with the grabber and the pull.
    var showsDetails: Bool = false

    /// The largest words over the picture.
    struct Headline {
        /// In the app's language.
        let text: String
        /// What the UI tests find these words by (a status sentence: `AccessibilityID.Sample.status`); nil: nothing of their own.
        var identifier: String? = nil
        /// What a tap on the words does, where they ask for something Settings holds ("Add your birthday"); nil: plain words.
        var open: (() -> Void)? = nil
    }

    /// A pen link with its chevron.
    struct Link {
        let title: LocalizedStringKey
        let identifier: String
        let open: () -> Void
    }

    /// The days to try.
    struct Choices {
        let days: [Choice]
        /// The id of the day that is chosen; nil: none.
        let chosen: String?
        /// The line over the cells ("Tap one …"); the card is 18 pt taller with it.
        var prompt: LocalizedStringKey? = nil
        /// Hears every tap, also one on the chosen day.
        let choose: (String) -> Void

        /// The day after the chosen one, round and round; the first when none is chosen.
        var next: String? {
            guard let index = days.firstIndex(where: { $0.id == chosen }) else { return days.first?.id }
            return days[(index + 1) % days.count].id
        }
    }

    struct Choice: Identifiable {
        let id: String
        let title: LocalizedStringKey
        let identifier: String
    }

    /// The card's buttons: the pen-outlined one at the left and the quiet one at the right. Without the quiet one the first takes the
    /// card's whole width.
    struct Foot {
        let primary: FootButton
        var secondary: FootButton? = nil
    }

    struct FootButton {
        let title: LocalizedStringKey
        let identifier: String
        let action: () -> Void
    }
}

/// The sample's card at the foot: its buttons, under the days to try where they are offered, on the strip the classic Home's actions
/// stand on.
struct SceneSampleFoot: View {
    let foot: SceneSampleChrome.Foot
    let choices: SceneSampleChrome.Choices?

    var body: some View {
        HomeActionStrip(identifier: AccessibilityID.Scene.bottomLinks) {
            row
        } buttons: {
            Button(action: foot.primary.action) {
                // Alone on the strip it is offered the whole line (`RowOrColumnLayout.Distribution.spread`), and takes it.
                Text(foot.primary.title)
                    .frame(maxWidth: foot.secondary == nil ? .infinity : nil)
            }
            .buttonStyle(.notebookPrimary)
            .accessibilityIdentifier(foot.primary.identifier)
            if let secondary = foot.secondary {
                Button(action: secondary.action) { Text(secondary.title) }
                    .buttonStyle(.notebookSecondary)
                    .accessibilityIdentifier(secondary.identifier)
            }
        }
    }

    @ViewBuilder
    private var row: some View {
        if let choices {
            SceneFootRow(prompt: choices.prompt) {
                SceneSampleChoices(choices: choices)
            }
        }
    }
}

/// The days to try: equal columns on one line, one under the other at the accessibility text sizes (one set of cells either way,
/// `AnyLayout`: the audit steps the text size while it looks for clipped text, `RowOrColumnLayout`). Each is outlined, so that it
/// reads as a button. Words that do not fit their column go on under each other, and the row grows with them. A light selection
/// tick with every new choice.
private struct SceneSampleChoices: View {
    let choices: SceneSampleChrome.Choices

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let stacks: Bool = dynamicTypeSize.isAccessibilitySize
        let layout: AnyLayout = stacks
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: SceneFootRowMetrics.gap))
            : AnyLayout(HStackLayout(spacing: SceneFootRowMetrics.gap))
        layout {
            ForEach(choices.days) { choice in
                cell(choice, stacks: stacks)
            }
        }
        // Whoever chose: a cell, or a tap on the person in the picture (`SceneHomeOverlay`).
        .choiceFeedback(choices.chosen)
    }

    private func cell(_ choice: SceneSampleChrome.Choice, stacks: Bool) -> some View {
        let isChosen: Bool = choice.id == choices.chosen
        return Button {
            choices.choose(choice.id)
        } label: {
            Text(choice.title)
                .notebookFont(NotebookFont.emphasis)
                .foregroundStyle(NotebookColor.pen.color)
                .multilineTextAlignment(stacks ? .leading : .center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, stacks ? 8 : 4)
                .padding(.vertical, stacks ? 6 : 0)
                .frame(maxWidth: .infinity, alignment: stacks ? .leading : .center)
        }
        .buttonStyle(SceneFootCellButtonStyle(isChosen: isChosen))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier(choice.identifier)
    }
}
