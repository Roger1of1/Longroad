#if LONGROAD_FREE
import AppIntents
import SceneEngine
import SceneRendering
import SwiftUI
import VitalsCore
import WidgetCore
import WidgetKit

/// The words in the Home Screen widget's sky, and the finger's place over him (25 December 2026, D-UI-25,
/// `docs/plans/2026-12-24-clear-first-minute.md`, sections 3.8.1, 3.8.2 and 3.12 (a)). What they say is the entry's (`WidgetLine`), where
/// they stand SceneRendering's (`SceneLineBand`, `SceneLinePlaces`); this draws them and decides nothing.
///
/// - **Laid over the picture, never round it.** The picture's clip is up to a hundred timer texts, and whatever held them (a mask, an
///   opacity, a group) made them flicker or drew a black box on a phone (docs/handoffs/widget-animation.md). So this is a view of its own
///   beside the picture in one stack, a few plain texts and one control, and the control's label holds nothing but words
///   (`WidgetWordsGuardTests`).
/// - **One line, always whole.** As large as the person's text size asks and the band is high, set smaller where a long sentence needs
///   it, never cut and never on two lines, so it meets neither the sun nor his head at any text size.
/// - **A touch on him answers at once.** The control is a toggle that is always off: WidgetKit draws both of its states ahead, so the
///   words change under the finger and not a second later with the new timeline. While an answer stands there is no control
///   (`WidgetLine.touch`), and a touch anywhere opens the app.
/// - **VoiceOver** hears a button, "Why", with the line as its value, before the picture.
/// - Nothing is drawn where the system hides private content (a locked phone in StandBy): the line names the day's state.
struct DrawnFigureWords: View {
    let line: WidgetLine
    /// The entry's picture: where he stands, and what is in the sky.
    let parameters: SceneParameters
    /// The entry's date: the time of day the picture is lit at, and so the ink.
    let date: Date

    @Environment(\.widgetFamily) private var family
    @Environment(\.redactionReasons) private var redactionReasons

    var body: some View {
        if !redactionReasons.contains(.privacy) {
            let canvas: SceneCanvas = family == .systemMedium ? .systemMedium : .systemSmall
            GeometryReader { proxy in
                if let band = SceneLineBand(canvas: canvas, size: proxy.size),
                   let places = SceneLinePlaces(parameters: parameters, canvas: canvas, size: proxy.size) {
                    words(band: band, places: places)
                }
            }
            .privacySensitive()
            .accessibilitySortPriority(1)
        }
    }

    @ViewBuilder
    private func words(band: SceneLineBand, places: SceneLinePlaces) -> some View {
        let room: CGRect = places.words
        if let touch = line.touch {
            let column: CGRect = places.figure
            let language: CopyLanguage = WidgetLanguage.current
            DrawnFigureTouch(intent: NextFactIntent(size: DrawnFigureWarmUp.size(family), turn: touch.turn)) { answered in
                // His column, clear, and the words reaching out of it: the control's frame is the column alone, so a touch beside him
                // still opens the app.
                Color.clear
                    .overlay(alignment: .topLeading) {
                        text(answered ? touch.answer : line.text, hint: answered ? nil : hint(places), band: band)
                            .frame(width: room.width, alignment: .leading)
                            .offset(x: room.minX - column.minX, y: room.minY - column.minY)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                    .contentShape(DrawnFigureTouchShape(strip: strip(places)))
            }
            .accessibilityLabel(Text(verbatim: WidgetFacts.why.text(language)))
            .accessibilityValue(Text(verbatim: line.text))
            .accessibilityRemoveTraits(.isToggle)
            .accessibilityAddTraits(.isButton)
            .frame(width: column.width, height: column.height)
            .position(x: column.midX, y: column.midY)
            .transition(.identity)
        } else {
            text(line.text, hint: hint(places), band: band)
                .frame(width: room.width, alignment: .leading)
                .offset(x: room.minX, y: room.minY)
                .transition(.identity)
        }
    }

    /// Where the small second line stands, where it stands at all.
    private func hint(_ places: SceneLinePlaces) -> SceneLinePlaces.Hint? {
        line.showsHint ? places.hint : nil
    }

    /// The words' own strip in the column's coordinates: "Tap for why" stands there, so a finger that goes there is answered too.
    private func strip(_ places: SceneLinePlaces) -> CGRect {
        places.strip(showsHint: hint(places) != nil).offsetBy(dx: -places.figure.minX, dy: -places.figure.minY)
    }

    private func text(_ text: String, hint: SceneLinePlaces.Hint?, band: SceneLineBand) -> DrawnFigureLineText {
        DrawnFigureLineText(text: text, hint: hint, band: band, parameters: parameters, date: date)
    }
}

/// The line as it is set, with the small second line where one belongs.
private struct DrawnFigureLineText: View {
    let text: String
    let hint: SceneLinePlaces.Hint?
    let band: SceneLineBand
    let parameters: SceneParameters
    let date: Date

    /// The person's text size, 1 at the default one.
    @ScaledMetric(relativeTo: .footnote) private var textScale: CGFloat = 1
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Group {
            switch hint {
            case .beside:
                HStack(alignment: .firstTextBaseline, spacing: SceneLinePlaces.hintGap) {
                    sentence
                    small
                }
                .frame(height: band.height)
            case .under:
                VStack(alignment: .leading, spacing: 0) {
                    sentence
                        .frame(height: band.height)
                    small
                        .frame(height: SceneLineBand.hintHeight)
                }
            case nil:
                sentence
                    .frame(height: band.height)
            }
        }
        .foregroundStyle(ink)
        .contentTransition(.identity)
    }

    /// Its own height whatever the band's: the band's is the words' ink, and a line of type is a little higher than that, which must
    /// not make it smaller.
    private var sentence: some View {
        Text(verbatim: text)
            .notebookLine(NotebookFont.widgetLine(size: band.textSize), scaledSize: band.wordsSize(scale: textScale))
            .lineLimit(1)
            .minimumScaleFactor(SceneLineBand.smallestScale)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var small: some View {
        Text(verbatim: WidgetFacts.tapHint.text(WidgetLanguage.current))
            .notebookLine(NotebookFont.widgetHint(size: SceneLineBand.hintSize), scaledSize: SceneLineBand.hintSize(scale: textScale))
            .lineLimit(1)
            .fixedSize()
    }

    /// The scene Home's ink for its words in the sky, turning with this picture's light; the plain full-strength colour of text on a
    /// tinted or a clear Home Screen, whose inks are the system's.
    private var ink: Color {
        guard renderingMode == .fullColor else { return .primary }
        let daylight = SceneDaylight(at: date, calendar: .autoupdatingCurrent)
        let ink = SceneLineInk(parameters: parameters, daylight: daylight, darkAppearance: colorScheme == .dark)
        return SceneColor(hex: ink.hex(increasedContrast: contrast == .increased)).color
    }
}

/// Where a touch is his: the control's frame, and the strip the words stand in, which lies outside it. Where WidgetKit keeps a control's
/// touches to its frame, his column is left, and nothing else changes.
private struct DrawnFigureTouchShape: Shape {
    /// In the control's coordinates.
    let strip: CGRect

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        path.addRect(strip)
        return path
    }
}

/// The control over him, behind one small type: **one constant says which it is** (`control`), so that the other can take its place if a
/// phone shows one of them does not hold (`docs/reviews/2026-12-25-clear-widget.md`, "For the Mac round and the phone").
private struct DrawnFigureTouch<Face: View>: View {
    enum Control {
        /// A toggle that is always off. Its two states are drawn ahead, so the answer shows with the touch.
        case toggle
        /// A button: the answer shows when the timeline after the touch is there, a moment later.
        case button
    }

    static var control: Control { .toggle }

    let intent: NextFactIntent
    /// What it draws: `false` before the touch; `true` from the touch until the next timeline (a toggle's only).
    @ViewBuilder let face: (Bool) -> Face

    var body: some View {
        switch Self.control {
        case .toggle:
            Toggle(isOn: false, intent: intent) {
                EmptyView()
            }
            .toggleStyle(DrawnFigureTouchStyle(face: face))
        case .button:
            Button(intent: intent) {
                face(false)
            }
            .buttonStyle(.plain)
        }
    }
}

/// The toggle drawn as its words alone: off, the line that stands; on, the answer.
private struct DrawnFigureTouchStyle<Face: View>: ToggleStyle {
    let face: (Bool) -> Face

    func makeBody(configuration: Configuration) -> some View {
        face(configuration.isOn)
    }
}
#endif
