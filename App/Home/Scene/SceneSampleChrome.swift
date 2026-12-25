import SwiftUI

/// What the scene Home wears when it draws a sample day instead of the person's own (D-UI-25, 24 December 2026; the plan's 3.1 and
/// 3.2): a stamp where the date stands, the words under the header, and the foot card's two rows. `HomeScenePage` draws the rest
/// (the picture over the whole screen, its light, the figure, the words' ink and where they scroll) exactly as on a real day.
///
/// **How to build a sample day on it.** Keep the models over the sample as `ExampleHomeScreen` does, load them before the page is
/// shown (until then the page has no picture to draw), and hand the page the sample's moment and this value:
///
///     HomeScenePage(
///         model: shown.scene, homeFrame: { date in frame(at: date, of: shown) }, homeLayout: { _ in layout(of: shown) },
///         mentionsWhoop: false, noted: nil, actions: actions, fixedTime: shown.home.now,
///         sample: SceneSampleChrome(day: shown.home.day.rawValue, stamp: …, row: …, primary: …)
///     )
///     .modifier(HomePictureCover(hidesPicture: detail != nil))
///
/// - **`fixedTime`** is the page's one clock: the picture and its daylight, the words' ink, the geometry and the dates handed to
///   `homeFrame` and `homeLayout` are all that moment. Only the figure moves.
/// - **`day`** names the sample drawn. Give the same page another model and another `day` and the picture dissolves to it in place
///   (0.35 s; a plain 0.2 s fade with Reduce Motion). Never swap the page itself: its view identity is what makes the dissolve.
///   Anything the person had chosen in the picture is put away.
/// - **The words.** `headline` nil draws the sample day's own sentence, as on a real day. Given, it stands in its place. `line` is
///   the quieter text under it. Both change with a quick fade the moment the values change. The headline is a plain `String` in the
///   app's language (`String(localized: "…")`), because the page breaks it at its clause where one line cannot hold it.
/// - **The foot card** has the real Home's shape and height: `row` over `primary` (the pen-outlined button, at the left) and
///   `secondary` (the quiet one, at the right; nil for none).
///   - `.choices`: the days to try, one 44-pt cell each, side by side in equal columns, one under the other at the accessibility
///     text sizes. The chosen one carries the pale wash and, for VoiceOver, the selected trait. The page plays the selection tick
///     itself. The picture's parts do not answer a touch.
///   - `.readings`: the day's three readings as on Home, read from `homeFrame`. They and the picture's parts answer a touch as on
///     Home; a second touch, or the link under the answer, calls `actions.openDetail` with the reading's page.
/// - **The header's buttons** call `actions.openNotebook` and `actions.openSettings`; both are off until asked for
///   (`showsDetails`, `showsSettings`). Without Details there is no grabber either and a drag up does nothing.
/// - **Everything else in `actions`** is never called by a sample page.
/// - **The opening** never plays: a sample is simply there. To fade from it to the real page without the real page's cold-launch
///   opening on top, give that page `playsOpening: false`.
/// - **VoiceOver** reads the headline, the line (then its link), the picture's description, the header, the row's cells and the two
///   buttons, in that order.
/// - **Every other text** is a catalogue key; its ink, face and Dynamic Type are the page's. Write a key as a literal inside
///   `LocalizedStringKey("…")`, or as a `case …: "…"` arm: those are what `tools/strings.py check` looks up in the catalogue.
struct SceneSampleChrome {
    /// The sample drawn, by name.
    let day: String
    /// Where the date stands on the person's own day.
    let stamp: LocalizedStringKey
    /// The largest words, in the app's language; nil for the sample day's own sentence.
    var headline: String? = nil
    /// The quieter words under it; nil for none.
    var line: Line? = nil
    /// The foot card's first row.
    let row: Row
    /// The foot card's second row: the pen-outlined button at the left, and the quiet one at the right.
    let primary: FootButton
    var secondary: FootButton? = nil
    /// The header's Details button (with the grabber and the pull) and its Settings button.
    var showsDetails: Bool = false
    var showsSettings: Bool = false

    /// The line under the headline: a choice's second sentence, or how far the person's own first picture is.
    struct Line {
        let text: LocalizedStringKey
        var identifier: String = AccessibilityID.Sample.status
        /// The thin rule under the line, filled to this share (0 to 1); nil for no rule. VoiceOver hears it in words, as on Home.
        var progress: Double? = nil
        /// What a tap on the line itself does, for a line that asks for something; nil: plain words.
        var open: (() -> Void)? = nil
        /// A pen link after the line; nil for none.
        var link: Link? = nil
    }

    /// A pen link with its chevron.
    struct Link {
        let title: LocalizedStringKey
        let identifier: String
        let open: () -> Void
    }

    enum Row {
        /// The days to try. `chosen` is the id on the wash (nil: none); `choose` hears every tap, also one on the chosen day.
        case choices([Choice], chosen: String?, choose: (String) -> Void)
        /// The day's readings, answering as on Home.
        case readings
    }

    struct Choice: Identifiable {
        let id: String
        let title: LocalizedStringKey
        let identifier: String
    }

    struct FootButton {
        let title: LocalizedStringKey
        let identifier: String
        /// The mark before the words; nil for none.
        var mark: NotebookMark? = nil
        let action: () -> Void
    }

    /// The days to try stand in the foot card, so the picture does not answer a touch.
    var isChoosing: Bool {
        if case .choices = row { return true }
        return false
    }
}

/// The sample's foot card: the choices or the readings over the two buttons, on the strip the real Home's actions stand on.
struct SceneSampleFoot: View {
    let sample: SceneSampleChrome

    var body: some View {
        HomeActionStrip(identifier: AccessibilityID.Scene.bottomLinks) {
            SceneFootRow {
                switch sample.row {
                case .choices(let choices, let chosen, let choose):
                    SceneSampleChoices(choices: choices, chosen: chosen, choose: choose)
                case .readings:
                    Color.clear
                }
            }
        } buttons: {
            Button(action: sample.primary.action) { label(of: sample.primary) }
                .buttonStyle(.notebookPrimary)
                .accessibilityIdentifier(sample.primary.identifier)
            if let secondary = sample.secondary {
                Button(action: secondary.action) { label(of: secondary) }
                    .buttonStyle(.notebookSecondary)
                    .accessibilityIdentifier(secondary.identifier)
            }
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
/// `AnyLayout`: the audit steps the text size while it looks for clipped text, `RowOrColumnLayout`). On one line a long word
/// shrinks a little before it would be cut. A light selection tick on every tap.
private struct SceneSampleChoices: View {
    let choices: [SceneSampleChrome.Choice]
    let chosen: String?
    let choose: (String) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var taps = 0

    var body: some View {
        let stacks: Bool = dynamicTypeSize.isAccessibilitySize
        let layout: AnyLayout = stacks
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: SceneFootRowMetrics.gap))
            : AnyLayout(HStackLayout(spacing: SceneFootRowMetrics.gap))
        layout {
            ForEach(choices) { choice in
                cell(choice, stacks: stacks)
            }
        }
        .sensoryFeedback(.selection, trigger: taps)
    }

    private func cell(_ choice: SceneSampleChrome.Choice, stacks: Bool) -> some View {
        let isChosen: Bool = choice.id == chosen
        return Button {
            taps += 1
            choose(choice.id)
        } label: {
            Text(choice.title)
                .notebookFont(NotebookFont.emphasis)
                .foregroundStyle(NotebookColor.pen.color)
                .lineLimit(stacks ? nil : 1)
                .minimumScaleFactor(stacks ? 1 : 0.8)
                .fixedSize(horizontal: false, vertical: stacks)
                .padding(.horizontal, stacks ? 8 : 4)
                .padding(.vertical, stacks ? 6 : 0)
                .frame(maxWidth: .infinity, alignment: stacks ? .leading : .center)
        }
        .buttonStyle(SceneFootCellButtonStyle(isChosen: isChosen))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier(choice.identifier)
    }
}
