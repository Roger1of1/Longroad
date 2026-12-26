#if LONGROAD_FREE
import AppIntents
import SceneEngine
import SceneRendering
import SwiftUI
import VitalsCore
import WidgetCore
import WidgetKit

/// The words over the Home Screen widget's picture, and the finger's places over them and over him (25 December 2026, D-UI-25,
/// `docs/plans/2026-12-24-clear-first-minute.md`, sections 3.8.1 and 3.13). What they say is the entry's (`WidgetLine`), where they stand
/// SceneRendering's (`SceneLineBand`, `SceneLinePlaces`); this draws them and decides nothing.
///
/// - **Laid over the picture, never round it.** The picture's clip is up to a hundred timer texts, and whatever held them (a mask, an
///   opacity, a group) made them flicker or drew a black box on a phone (docs/handoffs/widget-animation.md). So this is a view of its own
///   beside the picture in one stack, a few plain texts and two controls, and no control's label holds anything but words
///   (`WidgetWordsGuardTests`).
/// - **Always whole.** Each of the words is on one line, as large as the person's text size asks and its room is high, set smaller where a
///   long one needs it and never cut, so none meets the sun, the road or his head at any text size.
/// - **A touch on him names the whole picture at once.** The control over him is a toggle that is always off: WidgetKit draws both of
///   its states ahead, so the answer comes under the finger and not a second later with the new timeline. Off, it draws the line at
///   rest and the small hint; on, the answer: the line's number, the word by the sky's piece and the word in the hill.
/// - **So does a touch on the line**, because people touch the words that say "tap": the toggle's touches reach the strip they stand
///   in (`DrawnFigureTouchShape`), and under it lies a button of the strip's own size with the same intent, for a phone that keeps a
///   control's touches to its frame. That one answers with the new timeline.
/// - Everywhere else a touch opens the app; while the answer stands there is no control (`WidgetLine.answer`), and it does so everywhere.
/// - **VoiceOver** hears one button, "What the picture says", before the picture. Its value is the line and the whole answer
///   (`WidgetLine.spoken`), so nothing depends on the ten seconds; while the answer stands, its words are one text.
/// - Nothing is drawn where the system hides private content (a locked phone in StandBy): the words name the day's state.
struct DrawnFigureWords: View {
    let line: WidgetLine
    /// The entry's picture: where he stands, and what is in the sky.
    let parameters: SceneParameters
    /// The entry's date: the time of day the picture is lit at, and so the ink.
    let date: Date
    /// The picture has the coast behind him (`DrawnFigureCoast`), whose grass is dark by day too.
    let isOnCoast: Bool
    /// The painted scene stands in for his clip, with the sky's piece in its own place.
    let isPainted: Bool

    /// Which control answers a touch on him: the widget's (`chosen`), but on the Internal build's words test, whose medium size has the
    /// other one, so that one build tries both.
    var control: Control = Self.chosen

    /// **One constant**, so that the other control can take its place if a phone shows that this one does not hold
    /// (`docs/reviews/2026-12-25-clear-widget.md`, "For the Mac round and the phone").
    static let chosen: Control = .toggle

    enum Control {
        /// A toggle that is always off. Its two states are drawn ahead, so the answer shows with the touch.
        case toggle
        /// A button of his column's size beside plain words: the answer shows when the timeline after the touch is there, a moment later.
        case button
    }

    @Environment(\.widgetFamily) private var family
    @Environment(\.redactionReasons) private var redactionReasons

    var body: some View {
        if !redactionReasons.contains(.privacy) {
            let canvas: SceneCanvas = family == .systemMedium ? .systemMedium : .systemSmall
            GeometryReader { proxy in
                if let band = SceneLineBand(canvas: canvas, size: proxy.size),
                   let places = SceneLinePlaces(parameters: parameters, canvas: canvas, size: proxy.size, isPainted: isPainted) {
                    ZStack(alignment: .topLeading) {
                        if let answer = line.answer {
                            atRest(answer: answer, band: band, places: places)
                        } else {
                            standing(band: band, places: places)
                        }
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                }
            }
            .privacySensitive()
            .accessibilitySortPriority(1)
        }
    }

    /// The words that stand and no control: the answer, or a line there is nothing to say about.
    private func standing(band: SceneLineBand, places: SceneLinePlaces) -> some View {
        face(line.words, hint: nil, band: band, places: places)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: line.spoken(WidgetLanguage.current)))
            .transition(.identity)
    }

    /// The line at rest and the two controls that turn it into `answer`.
    @ViewBuilder
    private func atRest(answer: WidgetFacts.Words, band: SceneLineBand, places: SceneLinePlaces) -> some View {
        let intent = PictureWordsIntent(size: DrawnFigureWarmUp.size(family))
        let hint: SceneLinePlaces.Hint? = line.showsHint ? places.hint : nil
        let strip: CGRect = places.strip(showsHint: hint != nil)
        DrawnFigureTouchButton(intent: intent)
            .frame(width: strip.width, height: strip.height)
            .offset(x: strip.minX, y: strip.minY)
            .accessibilityHidden(true)
        switch control {
        case .toggle:
            overHim(toggle(answer: answer, intent: intent, hint: hint, strip: strip, band: band, places: places), places: places)
        case .button:
            face(line.words, hint: hint, band: band, places: places)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            overHim(DrawnFigureTouchButton(intent: intent), places: places)
        }
    }

    /// The control that draws the words itself: off, the line at rest; on, from the touch until the next timeline, the answer. Its frame
    /// is his column, and the words reach out of it.
    private func toggle(
        answer: WidgetFacts.Words, intent: PictureWordsIntent, hint: SceneLinePlaces.Hint?, strip: CGRect, band: SceneLineBand,
        places: SceneLinePlaces
    ) -> some View {
        let column: CGRect = places.figure
        let touched: CGRect = strip.offsetBy(dx: -column.minX, dy: -column.minY)
        return Toggle(isOn: false, intent: intent) {
            EmptyView()
        }
        .toggleStyle(DrawnFigureTouchStyle { answered in
            Color.clear
                .overlay(alignment: .topLeading) {
                    face(answered ? answer : line.words, hint: answered ? nil : hint, band: band, places: places)
                        .offset(x: -column.minX, y: -column.minY)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                .contentShape(DrawnFigureTouchShape(strip: touched))
        })
    }

    /// `control` in his column, one button for VoiceOver with the line that stands and its answer as its value.
    private func overHim(_ control: some View, places: SceneLinePlaces) -> some View {
        let column: CGRect = places.figure
        return control
            .accessibilityLabel(Text(verbatim: WidgetFacts.control.text(WidgetLanguage.current)))
            .accessibilityValue(Text(verbatim: line.spoken(WidgetLanguage.current)))
            .accessibilityRemoveTraits(.isToggle)
            .accessibilityAddTraits(.isButton)
            .frame(width: column.width, height: column.height)
            .offset(x: column.minX, y: column.minY)
            .transition(.identity)
    }

    private func face(
        _ words: WidgetFacts.Words, hint: SceneLinePlaces.Hint?, band: SceneLineBand, places: SceneLinePlaces
    ) -> DrawnFigureWordsFace {
        DrawnFigureWordsFace(
            words: words, hint: hint, band: band, places: places, parameters: parameters, date: date, isOnCoast: isOnCoast
        )
    }
}

/// Words as they are set, each in its place on the picture, from the picture's top left corner.
private struct DrawnFigureWordsFace: View {
    let words: WidgetFacts.Words
    let hint: SceneLinePlaces.Hint?
    let band: SceneLineBand
    let places: SceneLinePlaces
    let parameters: SceneParameters
    let date: Date
    let isOnCoast: Bool

    /// The person's text size, 1 at the default one.
    @ScaledMetric(relativeTo: .footnote) private var textScale: CGFloat = 1
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        ZStack(alignment: .topLeading) {
            line
            if let energy = words.energy, let place = places.energy {
                word(energy, in: place, isInTheHill: false)
            }
            if let recovery = words.recovery {
                word(recovery, in: places.recovery, isInTheHill: true)
                    .foregroundStyle(ink(inTheGround: true))
            }
        }
        .foregroundStyle(ink(inTheGround: false))
        .contentTransition(.identity)
    }

    /// The line along the top, with the small second line where one belongs. The answer's is shorter where a word stands at its end.
    private var line: some View {
        let room: CGRect = words.energy == nil ? places.words : places.answer
        return Group {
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
                        .frame(height: band.hintHeight)
                }
            case nil:
                sentence
                    .frame(height: band.height)
            }
        }
        .frame(width: room.width, alignment: .leading)
        .offset(x: room.minX, y: room.minY)
    }

    /// Its own height whatever the band's: the band's is the words' ink, and a line of type is a little higher than that, which must
    /// not make it smaller.
    private var sentence: some View {
        Text(verbatim: words.line)
            .notebookLine(NotebookFont.widgetLine(size: band.textSize), scaledSize: band.wordsSize(scale: textScale))
            .lineLimit(1)
            .minimumScaleFactor(SceneLineBand.smallestScale)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var small: some View {
        Text(verbatim: WidgetFacts.tapHint.text(WidgetLanguage.current))
            .notebookLine(NotebookFont.widgetHint(size: SceneLineBand.hintSize), scaledSize: band.hintSize(scale: textScale))
            .lineLimit(1)
            .fixedSize()
    }

    /// One of the two words in its room: in the middle of the room's height by the sky's piece, along its bottom in the hill.
    private func word(_ text: String, in place: SceneLinePlaces.Word, isInTheHill: Bool) -> some View {
        let room: CGRect = place.room
        let vertical: VerticalAlignment = isInTheHill ? .bottom : .center
        let horizontal: HorizontalAlignment = switch place.edge {
        case .left: .leading
        case .middle: .center
        case .right: .trailing
        }
        return Text(verbatim: text)
            .notebookLine(
                NotebookFont.widgetLine(size: band.wordSize), scaledSize: band.wordSize(scale: textScale, roomHeight: room.height)
            )
            .lineLimit(1)
            .minimumScaleFactor(SceneLineBand.smallestScale)
            .fixedSize(horizontal: false, vertical: true)
            .frame(width: room.width, height: room.height, alignment: Alignment(horizontal: horizontal, vertical: vertical))
            .offset(x: room.minX, y: room.minY)
    }

    /// The scene Home's ink for its words in the sky, turning with this picture's light, or the one for the word in the ground; the
    /// plain full-strength colour of text on a tinted or a clear Home Screen, whose inks are the system's.
    private func ink(inTheGround: Bool) -> Color {
        guard renderingMode == .fullColor else { return .primary }
        let daylight = SceneDaylight(at: date, calendar: .autoupdatingCurrent)
        let ink = SceneLineInk(
            parameters: parameters, daylight: daylight, darkAppearance: colorScheme == .dark, onCoast: isOnCoast, inTheGround: inTheGround
        )
        return SceneColor(hex: ink.hex(increasedContrast: contrast == .increased)).color
    }
}

/// Where a touch is the toggle's: its frame, and the strip the line stands in, which lies outside it.
private struct DrawnFigureTouchShape: Shape {
    /// In the control's coordinates.
    let strip: CGRect

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        path.addRect(strip)
        return path
    }
}

/// The toggle drawn as its words alone.
private struct DrawnFigureTouchStyle<Face: View>: ToggleStyle {
    /// What it draws: `false` before the touch, `true` from the touch until the next timeline.
    @ViewBuilder let face: (Bool) -> Face

    func makeBody(configuration: Configuration) -> some View {
        face(configuration.isOn)
    }
}

/// A clear button as large as its frame.
private struct DrawnFigureTouchButton: View {
    let intent: PictureWordsIntent

    var body: some View {
        Button(intent: intent) {
            Color.clear.contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
#endif
