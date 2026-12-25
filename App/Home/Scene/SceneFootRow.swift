import SwiftUI

/// The row over the two buttons in the scene Home's foot card (`HomeActionStrip`'s `top` slot; D-UI-25, 24 December 2026): one
/// line of 44-pt cells and a printed rule that parts it from the buttons. The sample day's three choices stand in it
/// (`SceneSampleChoices`), and the three readings of a day.
///
/// The row adds 52 pt to the card. The card keeps 8 pt over its content already (`NotebookMetrics.actionStripPadding`), and the
/// cells take 4 of them: they start 4 pt under the card's edge, the rule lies 4 pt under them, and the buttons keep their 8 pt
/// under the rule. So nothing of the buttons moves, and nothing of the picture (`SceneLayoutMetrics.FullScreen.footReach`).
struct SceneFootRow<Cells: View>: View {
    let cells: Cells

    init(@ViewBuilder cells: () -> Cells) {
        self.cells = cells()
    }

    var body: some View {
        cells
            .frame(maxWidth: .infinity, minHeight: SceneFootRowMetrics.cellHeight)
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
    /// The air over the cells and under them.
    static let air: CGFloat = 4
    /// Between two cells, side by side or one under the other.
    static let gap: CGFloat = 4
}

/// A cell of the row: its label, on the pale wash while it is chosen or under a finger. No scale and no slide: the words that
/// answer it change elsewhere, and must not wait for it.
struct SceneFootCellButtonStyle: ButtonStyle {
    let isChosen: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(minHeight: SceneFootRowMetrics.cellHeight)
            .background {
                RoundedRectangle(cornerRadius: NotebookMetrics.actionStripButtonCornerRadius)
                    .fill(isChosen || configuration.isPressed ? NotebookColor.penWash.color : Color.clear)
            }
            .contentShape(.rect)
    }
}
