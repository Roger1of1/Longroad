import Foundation

/// How a cell of the scene Home's key row shares its width between the piece of the picture and the words (D-UI-25, 25 December
/// 2026). Points. Pure, so that the words' fit is tested against the app's own faces on every phone (`SceneKeyCellTests`).
///
/// Three equal cells share the foot card. The words keep one line each and shrink a little where they must, never under
/// `smallestScale`; where even that is too wide (larger text on a narrow phone) the cell gives its picture up and keeps the words.
/// A label with a shorter form is drawn a little smaller before it gives way to it: "7-night recovery" is what stops the question why
/// one bad night makes no hill, and the commonest phones miss it by a point or two.
/// The picture's piece keeps its size: larger text is for reading, and needs the room.
public enum SceneKeyRowFit {
    /// The piece of the picture, a square.
    public static let markSide: Double = 28
    /// From the cell's edge to its first thing, between the piece and the words, and after the words.
    public static let leading: Double = 2
    public static let markGap: Double = 4
    public static let trailing: Double = 1
    /// Between two cells.
    public static let cellGap: Double = 4
    /// The least a word is shrunk to.
    public static let smallestScale: Double = 0.7
    /// The step between a label's full form and its shorter one: the full form at this share of its size, a size of its own
    /// (`NotebookFont.captionTight`), because `ViewThatFits` goes by the width a text asks for, not by what it could shrink to.
    public static let tightLabelScale: Double = 0.9
    /// The value's type size at the default text size (`NotebookFont.emphasis`).
    public static let valueSize: Double = 15
    /// The widest value, in its own type sizes (ems): "和平常一样"; the widest English one is "Moved more", 4.9.
    static let widestValue: Double = 5

    /// One of `cells` equal cells in a row `row` wide.
    public static func cellWidth(row: Double, cells: Int) -> Double {
        (row - cellGap * Double(cells - 1)) / Double(cells)
    }

    /// The narrowest cell that holds the piece of the picture beside any of the words, at `valueSize` points of the value's text.
    public static func narrowestWithMark(valueSize: Double) -> Double {
        leading + markSide + markGap + smallestScale * widestValue * valueSize + trailing
    }

    /// The width the words have in a cell.
    public static func textRoom(cell: Double, valueSize: Double) -> Double {
        let showsMark: Bool = cell >= narrowestWithMark(valueSize: valueSize)
        return cell - leading - trailing - (showsMark ? markSide + markGap : 0)
    }
}
