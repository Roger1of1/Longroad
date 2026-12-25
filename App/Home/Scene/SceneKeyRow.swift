import AppPresentation
import SceneEngine
import SceneRendering
import SwiftUI

/// The key to the picture, in the scene Home's foot card (D-UI-25, 25 December 2026; the plan's 3.3 and 3.10 a): the day's three
/// readings, Energy, Recovery and You today, each a piece of the picture, a small label that says when, and a word. A touch gives
/// the part's answer at the top of the picture, as a touch on the part itself does; a second one opens its page (`SceneTouch`).
///
/// - **The pieces are the picture's own**: the sky's sun or cloud, the road with the hill under it, the day's head. They keep 28 pt
///   at every text size; where the words need the room (larger text on a narrow phone) a cell keeps its words and gives its piece up.
/// - **The words** keep one line each. A label too long for its cell is drawn at `SceneKeyRowFit.tightLabelScale` before it gives
///   way to its shorter form, and what is still too wide is drawn a little smaller, never under `SceneKeyRowFit.smallestScale`.
///   That it all fits, on every phone, is `SceneKeyCellTests`'.
/// - **At the accessibility text sizes** the three pieces stand alone on one line, and the answer at the top has the words.
/// - **The cell that answers** lies on the notebook's clear blue with its word in pen.
/// - **VoiceOver** meets three buttons, Energy, Recovery and You today (`SceneKeyCell.spokenName`), that each say their whole answer; a
///   double tap opens the page. Voice Control knows them by these names and by the words that are seen on them.
/// - **Before Home's readings are read** there are no cells and the row keeps its place, so that nothing moves when they come.
struct SceneKeyRow: View {
    let cells: [SceneKeyCell]
    /// The hour's light, for the sky's piece: the sun by day, the moon at night.
    let daylight: SceneDaylight
    /// The person's figure family (`SceneScreenModel.figureFamily`), for the head.
    let family: String
    /// The part that answers at the top; nil: none.
    let answering: ScenePart?
    let touched: (ScenePart) -> Void
    /// Opens the part's page at once.
    let open: (ScenePart) -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: SceneKeyRowFit.cellGap) {
            ForEach(cells) { cell in
                button(cell)
            }
        }
        .frame(maxWidth: .infinity, minHeight: SceneFootRowMetrics.cellHeight)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Scene.keyRow)
    }

    private func button(_ cell: SceneKeyCell) -> some View {
        let isChosen: Bool = cell.id == answering
        return Button {
            touched(cell.id)
        } label: {
            SceneKeyCellFace(cell: cell, daylight: daylight, family: family, isChosen: isChosen)
        }
        .buttonStyle(SceneFootCellButtonStyle(isChosen: isChosen))
        .privacySensitive()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: cell.spokenName.words(locale)))
        .accessibilityInputLabels(inputLabels(cell))
        .accessibilityValue(Text(verbatim: spoken(cell.answer)))
        .accessibilityAddTraits(isChosen ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { open(cell.id) }
        .accessibilityIdentifier(AccessibilityID.Scene.keyCell(cell.id.rawValue))
    }

    /// What Voice Control hears the cell by: its name, or the words that are seen on it ("Tap Yesterday").
    private func inputLabels(_ cell: SceneKeyCell) -> [Text] {
        [cell.spokenName, cell.label, cell.value].map { Text(verbatim: $0.words(locale)) }
    }

    /// The answer as the headline would say it, with what the person said about themselves where that is another word.
    private func spoken(_ answer: SceneAnswer) -> String {
        [answer.sentence, answer.said].compactMap { $0?.words(locale) }.joined(separator: ". ")
    }
}

/// One cell's face: the piece of the picture and the two words beside it.
private struct SceneKeyCellFace: View {
    let cell: SceneKeyCell
    let daylight: SceneDaylight
    let family: String
    let isChosen: Bool

    /// The value's type size here (`NotebookFont.emphasis`), which decides whether the piece keeps its place beside the words.
    @ScaledMetric(relativeTo: .subheadline) private var valueSize: CGFloat = SceneKeyRowFit.valueSize
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.locale) private var locale

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            piece
                .frame(maxWidth: .infinity)
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: SceneKeyRowFit.markGap) {
                    piece
                    words
                }
                .modifier(CellFrame(least: SceneKeyRowFit.narrowestWithMark(valueSize: valueSize)))
                words
                    .modifier(CellFrame(least: 0))
            }
        }
    }

    @ViewBuilder
    private var mark: some View {
        switch cell.mark {
        case .sky(let weather):
            SceneSkyMark(weather: weather, daylight: daylight)
        case .road(let tier):
            SceneRoadMark(tier: tier)
        case .head(let level):
            // Without a reading he is drawn as the grown-up, as in the picture.
            SceneFigureHead(figureBody: DrawnFigure.headBody(level: level ?? .middle, family: family))
        }
    }

    private var piece: some View {
        mark
            .frame(width: SceneKeyRowFit.markSide, height: SceneKeyRowFit.markSide)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            ViewThatFits(in: .horizontal) {
                if cell.shortLabel != nil {
                    label(cell.label, NotebookFont.caption)
                    label(cell.label, NotebookFont.captionTight)
                }
                label(cell.shortLabel ?? cell.label, NotebookFont.caption)
                    .minimumScaleFactor(SceneKeyRowFit.smallestScale)
            }
            Text(verbatim: cell.value.words(locale))
                .notebookFont(NotebookFont.emphasis)
                .foregroundStyle(isChosen ? NotebookColor.pen.color : NotebookColor.ink.color)
                .lineLimit(1)
                .minimumScaleFactor(SceneKeyRowFit.smallestScale)
        }
    }

    private func label(_ line: CatalogLine, _ font: @autoclosure @escaping () -> Font) -> some View {
        Text(verbatim: line.words(locale))
            .notebookFont(font())
            .foregroundStyle(NotebookColor.ink2.color)
            .lineLimit(1)
    }

    /// A cell's content over its whole column, and the least width it asks for: `ViewThatFits` compares that with the column.
    private struct CellFrame: ViewModifier {
        let least: Double

        func body(content: Content) -> some View {
            content
                .padding(.leading, SceneKeyRowFit.leading)
                .padding(.trailing, SceneKeyRowFit.trailing)
                .frame(minWidth: 0, idealWidth: least, maxWidth: .infinity, alignment: .leading)
        }
    }
}
