import AppPresentation
import SwiftUI

/// What the scene Home wears when it draws a sample day instead of the person's own (D-UI-25, 24 December 2026; the plan's 3.1, 3.2
/// and 3.10 f): a stamp where the date stands, the words under the header, and the foot card's two rows. `HomeScenePage` draws the
/// rest (the picture over the whole screen, its light, the figure, the words' ink and where they scroll) exactly as on a real day.
///
/// **How to build a sample day on it.** Keep the models over the sample as `ExampleHomeScreen` does, load them before the page is
/// shown (until then the page has no picture to draw), and hand the page the sample's moment and this value:
///
///     HomeScenePage(
///         model: shown.scene, homeFrame: { date in frame(at: date, of: shown) }, homeLayout: { _ in layout(of: shown) },
///         mentionsWhoop: false, noted: nil, actions: actions, fixedTime: shown.home.now,
///         sample: SceneSampleChrome(day: shown.home.day.rawValue, stamp: …, row: …, buttons: …)
///     )
///     .modifier(HomePictureCover(hidesPicture: detail != nil))
///
/// The plan's modes are four fillings of it:
///
/// | Mode | `headline` | `line` | `row` | `buttons` | `showsDetails`, `showsSettings` |
/// |---|---|---|---|---|---|
/// | first screen | the opening sentence, then the choice's | its quieter sentence | `.choices` with a prompt | `.own`, two | no, only after onboarding |
/// | looking | nil: the sample's own sentence | nil | `.readings` | `.own`, two | yes, yes |
/// | waiting, once Health was asked | the status sentence, with `progress` or `link` as it needs | nil | `.choices` with a prompt | `.home` | no, yes |
/// | from Settings | as on the first screen | as there | `.choices` with a prompt | `.own`, "Close" alone | no, no |
///
/// - **`fixedTime`** is the page's one clock: the picture and its daylight, the words' ink, the geometry and the dates handed to
///   `homeFrame` and `homeLayout` are all that moment. Only the figure moves.
/// - **`day`** names the sample drawn. Give the same page another model and another `day` and the picture dissolves to it in place
///   (0.35 s; a plain 0.2 s fade with Reduce Motion). Never swap the page itself: its view identity is what makes the dissolve.
///   Anything the person had chosen in the picture is put away.
/// - **The words.** The headline is a plain `String` in the app's language (`String(localized: "…")`), because the page breaks it
///   at its clause where one line cannot hold it. Words change with a quick fade the moment the values change. In the mode looking
///   the page adds its own line under the sentence until the picture has been touched once.
/// - **The choices** are outlined 44-pt cells, side by side in equal columns, one under the other at the accessibility text sizes. The
///   chosen one is blue and, for VoiceOver, selected. The page plays the selection tick itself. A tap on the person in the picture
///   chooses the next day; the picture's other parts do not answer.
/// - **The readings** are the day's three, as on Home, read from `homeFrame`. They and the picture's parts answer a touch as on Home;
///   a second touch, or the link under the answer, calls `actions.openDetail` with the reading's page.
/// - **`.home` buttons** are Home's own two, by `homeLayout` and `actions` (`startFocus`, `endFocus`, `checkIn`).
/// - **The header's buttons** call `actions.openNotebook` and `actions.openSettings`; both are off until asked for. Without Details
///   there is no grabber either and a drag up does nothing. The rest of `actions` is never called by a sample page.
/// - **The opening** never plays: a sample is simply there. To fade from it to the real page without the real page's cold-launch
///   opening on top, give that page `playsOpening: false`.
/// - **VoiceOver** reads the headline, the line, the link, the picture's description, the header, the prompt, the row's cells and
///   the two buttons, in that order.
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
    /// The foot card's first row, and the two buttons under it.
    let row: Row
    let buttons: Buttons
    /// The header's Details button (with the grabber and the pull) and its Settings button.
    var showsDetails: Bool = false
    var showsSettings: Bool = false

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

    enum Row {
        case choices(Choices)
        /// The day's readings, answering as on Home.
        case readings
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

    enum Buttons {
        /// Home's own: "Start focus" and "How do you feel?".
        case home
        /// The sample's: the pen-outlined one at the left, the quiet one at the right (nil for none).
        case own(FootButton, FootButton?)
    }

    struct FootButton {
        let title: LocalizedStringKey
        let identifier: String
        /// The mark before the words; nil for none.
        var mark: NotebookMark? = nil
        let action: () -> Void
    }

    /// The days to try, while they stand in the foot card.
    var choices: Choices? {
        if case .choices(let choices) = row { return choices }
        return nil
    }
}

/// The sample's foot card: the choices or the readings over the two buttons, on the strip the real Home's actions stand on.
struct SceneSampleFoot: View {
    let sample: SceneSampleChrome
    /// Home's own buttons, where the sample asks for them (`SceneSampleChrome.Buttons.home`).
    let layout: HomeLayout.Layout
    let actions: HomeActions
    /// The sample day's readings (`SceneSampleChrome.Row.readings`), wired by the page as on Home.
    let keyRow: () -> SceneKeyRow

    var body: some View {
        switch sample.buttons {
        case .home:
            HomeFooter(layout: layout, actions: actions) { row }
        case .own(let primary, let secondary):
            HomeActionStrip(identifier: AccessibilityID.Scene.bottomLinks) {
                row
            } buttons: {
                Button(action: primary.action) { label(of: primary) }
                    .buttonStyle(.notebookPrimary)
                    .accessibilityIdentifier(primary.identifier)
                if let secondary {
                    Button(action: secondary.action) { label(of: secondary) }
                        .buttonStyle(.notebookSecondary)
                        .accessibilityIdentifier(secondary.identifier)
                }
            }
        }
    }

    @ViewBuilder
    private var row: some View {
        switch sample.row {
        case .choices(let choices):
            SceneFootRow(prompt: choices.prompt) {
                SceneSampleChoices(choices: choices)
            }
        case .readings:
            SceneFootRow { keyRow() }
        }
    }

    @ViewBuilder
    private func label(of button: SceneSampleChrome.FootButton) -> some View {
        if let mark = button.mark {
            Label {
                Text(button.title)
            } icon: {
                MarkImage(mark)
            }
        } else {
            Text(button.title)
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
        .buttonStyle(SceneFootCellButtonStyle(isChosen: isChosen, isOutlined: true))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier(choice.identifier)
    }
}
