import AppPresentation
import SwiftUI

/// The row over the two buttons in the scene Home's foot card (`HomeActionStrip`'s `top` slot; D-UI-25, 24 December 2026): one
/// line of 44-pt cells and a printed rule that parts it from the buttons. A day's readings stand in it (`SceneKeyRow`), a running
/// focus session (`SceneSessionRow`), and the sample day's three choices (`SceneSampleChoices`), those with one quiet line over them
/// that says what they are for.
///
/// The row adds 52 pt to the card, 70 with the line. The card keeps 8 pt over its content already
/// (`NotebookMetrics.actionStripPadding`), and the cells take 4 of them: they start 4 pt under the card's edge, the rule lies 4 pt
/// under them, and the buttons keep their 8 pt under the rule. So nothing of the buttons moves, and nothing of the picture
/// (`SceneLayoutMetrics.FullScreen.footReach`).
struct SceneFootRow<Cells: View>: View {
    var prompt: LocalizedStringKey?
    let cells: Cells

    init(prompt: LocalizedStringKey? = nil, @ViewBuilder cells: () -> Cells) {
        self.prompt = prompt
        self.cells = cells()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let prompt {
                Text(prompt)
                    .notebookText(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, SceneFootRowMetrics.air)
                    .frame(minHeight: SceneFootRowMetrics.promptHeight)
            }
            cells
                .frame(maxWidth: .infinity, minHeight: SceneFootRowMetrics.cellHeight)
        }
        .padding(.top, SceneFootRowMetrics.air - NotebookMetrics.actionStripPadding)
        .padding(.bottom, SceneFootRowMetrics.air)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(NotebookColor.rule.color)
                .frame(height: NotebookMetrics.hairline)
                .accessibilityHidden(true)
        }
        .padding(.bottom, NotebookMetrics.actionStripPadding)
    }
}

/// The row's measures.
enum SceneFootRowMetrics {
    /// A cell's height: the whole of it takes the tap.
    static let cellHeight: CGFloat = NotebookMetrics.minimumHitTarget
    /// The line over the cells, at the default text size.
    static let promptHeight: CGFloat = 18
    /// The air over the cells and under them.
    static let air: CGFloat = 4
    /// Between two cells, side by side or one under the other: the key row's.
    static let gap: CGFloat = SceneKeyRowFit.cellGap
}

/// A cell of the row: its label on a clearly blue ground (`NotebookColor.penChosen`) while it is chosen or under a finger, at once.
/// No scale and no slide: the words that answer it change elsewhere, and must not wait for it. `isOutlined`: a printed outline, for
/// a cell that is a button to try and not a reading.
struct SceneFootCellButtonStyle: ButtonStyle {
    let isChosen: Bool
    var isOutlined: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: NotebookMetrics.actionStripButtonCornerRadius)
        return configuration.label
            .frame(minHeight: SceneFootRowMetrics.cellHeight)
            .background {
                shape.fill(isChosen || configuration.isPressed ? NotebookColor.penChosen.color : Color.clear)
            }
            .overlay {
                if isOutlined {
                    shape.strokeBorder(isChosen ? NotebookColor.pen.color : NotebookColor.edge.color, lineWidth: NotebookMetrics.hairline)
                }
            }
            .contentShape(.rect)
    }
}
