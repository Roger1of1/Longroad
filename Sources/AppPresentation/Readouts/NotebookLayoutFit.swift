import Foundation

// How the Notebook's wide pieces fit the width they are given (30 November 2026). Roger, on Beta 2233.2: the "Last 7 days" tab
// and the "You, today" page ran off the right edge of his phone, perhaps at his larger text size. Every phone and every text
// size must fit, down to the narrowest layout an iOS 17 iPhone gives (320 pt, a small iPhone under Display Zoom) at AX5. Each
// rule below picks an arrangement by whether it fits the width it is given, never by a text-size threshold, so what holds at one
// width and size holds at every other. The rules are pure; the views measure what they draw and lay it out
// (`NotebookHubWeekView`, `DayStripLayout`, `BesideOrUnderLayout`). Lengths are points; a length that is not finite or is
// negative reads 0.

/// The Last 7 days ledger's arrangement. A day's column is as wide as its widest drawing (the figure's 30-pt head) and its
/// weekday stamp with a little paper either side (`dayColumn`), whichever is wider.
///
/// Apple's way, as Roger put it on 30 November 2026 ("就根据苹果原生态的逻辑，如果真要换排版没办法才能看得舒服的话那就换"): the
/// design's arrangement holds while it can be made to fit comfortably, and only then does it change. So, in order:
///
/// - **Columns**, the design's ledger: the row names in the design's column, then the seven day columns, when the names hold on
///   one line in that column and the days fit beside it.
/// - **Columns, closer:** the same arrangement with the names' column exactly as wide as the names on one line ("You",
///   "Recovery", "Sleep", "Steps"; "你", "恢复", "睡眠", "步数") and the paper after them, the days sharing the rest: each drawing
///   gives way to its column, down to `comfortableDrawing`, and the weekday stamps go from "Wed" and "周三" to "W" and "三" when
///   the short forms do not fit (what Apple's own apps do in a narrow week). A 320-pt layout (an iPhone under Display Zoom,
///   Roger's) keeps the design's arrangement this way at the standard text sizes. At the largest sizes the names' column is
///   wider than the design's 132 pt, which a name in small capitals outgrows: a name never breaks inside its word.
/// - **Stacked**: each row's name on a line of its own over the seven day columns, which then take the whole width, when the
///   days would be narrower than that beside the names (the larger and accessibility sizes on narrow phones).
/// - **List**: each row a list of its days, a line a day, when not even seven columns fit with the shortest stamps (the largest
///   sizes in Chinese on the narrowest layout).
///
/// Until 30 November 2026 the ledger drew the design's columns at every size below AX1 whatever the width: 286 pt of names and
/// heads at the default size in a 256-pt card on a 320-pt layout, 324 pt at xxxLarge in a 311-pt card on a 375-pt phone. The
/// first fix that morning stacked the names whenever the design's column did not fit, so a 320-pt layout stacked them at every
/// size; Roger asked for Apple's logic instead, and the closer columns came in. Those first kept the names' column within the
/// design's 132 pt, so at AX3 on a 402-pt phone "Recovery" broke inside the word ("RECOVE" over "RY", in the screenshots of the
/// 8b45bab5 Mac round); since that afternoon the column holds the names whole.
public enum NotebookWeekLedgerFit {

    public enum Form: Sendable, Equatable {
        case columns
        case stacked
        case list
    }

    /// The form, the names' column it draws them in (0 when they are not beside the days), and whether the weekday stamps are
    /// the narrow ones.
    public struct Arrangement: Sendable, Equatable {
        public let form: Form
        public let labelColumn: Double
        public let narrowWeekdays: Bool

        public init(form: Form, labelColumn: Double, narrowWeekdays: Bool) {
            self.form = form
            self.labelColumn = labelColumn
            self.narrowWeekdays = narrowWeekdays
        }
    }

    /// The least paper between two neighbouring weekday stamps (half either side of each).
    public static let weekdayGap: Double = 2
    /// The paper after the widest name in the closer columns.
    public static let nameGap: Double = 8
    /// The smallest a day's widest drawing gets before the names leave the row: about three quarters of the 30-pt head.
    public static let comfortableDrawing: Double = 22

    /// The least width of a day's column: its widest drawing, or its weekday stamp and `weekdayGap`, whichever is wider.
    public static func dayColumn(drawing: Double, weekday: Double) -> Double {
        max(length(drawing), length(weekday) + weekdayGap)
    }

    /// The arrangement for a ledger `width` wide inside its card's padding, with `days` columns:
    /// - `designLabel`: the design's names' column (76 pt scaled as a caption, at most 132); `names`: the widest name as drawn, on
    ///   one line (0 until measured: the design's column stands for it);
    /// - `drawing`: the widest drawing a day holds in the rows shown (the 30-pt head, the 28-pt slope, the 14-pt bar);
    /// - `weekday` and `narrowWeekday`: the widest weekday stamp as drawn, abbreviated ("Wed") and narrow ("W").
    /// A width not yet measured (not finite, or 0) gives the design's columns.
    public static func arrangement(
        width: Double, designLabel: Double, names: Double, drawing: Double, weekday: Double, narrowWeekday: Double, days: Int
    ) -> Arrangement {
        let design: Double = length(designLabel)
        guard width.isFinite, width > 0 else { return Arrangement(form: .columns, labelColumn: design, narrowWeekdays: false) }
        let count: Double = Double(max(days, 1))
        // The names on one line and the paper after them.
        let named: Double = length(names) > 0 ? length(names) + nameGap : design
        if named <= design + tolerance, design + count * dayColumn(drawing: drawing, weekday: weekday) <= width + tolerance {
            return Arrangement(form: .columns, labelColumn: design, narrowWeekdays: false)
        }
        // A day's least comfortable column: its drawing given way to `comfortableDrawing` (a smaller drawing keeps its size),
        // and the narrow stamp.
        let least: Double = max(min(length(drawing), comfortableDrawing), length(narrowWeekday) + weekdayGap)
        let beside: Double = (width - named) / count
        if beside + tolerance >= least {
            return Arrangement(form: .columns, labelColumn: named, narrowWeekdays: !fits(weekday, in: beside))
        }
        let across: Double = width / count
        if across + tolerance >= least {
            return Arrangement(form: .stacked, labelColumn: 0, narrowWeekdays: !fits(weekday, in: across))
        }
        return Arrangement(form: .list, labelColumn: 0, narrowWeekdays: false)
    }

    /// A day's column `width` wide in an arrangement: the ledger's width less the names' column, shared by `days`.
    public static func column(width: Double, arrangement: Arrangement, days: Int) -> Double {
        guard width.isFinite, width > 0 else { return .infinity }
        return max(0, (width - arrangement.labelColumn) / Double(max(days, 1)))
    }

    /// A drawing `design` points wide in a day's column `column` wide: its own width, at most the column less 2 pt of paper.
    public static func drawingWidth(design: Double, column: Double) -> Double {
        let room: Double = column.isNaN ? 0 : column - 2
        return max(0, min(length(design), room))
    }

    /// Whether a weekday stamp `weekday` wide fits a column `column` wide with its paper.
    private static func fits(_ weekday: Double, in column: Double) -> Bool {
        length(weekday) + weekdayGap <= column + tolerance
    }
}

/// A strip of days, each a small head over its letter (the "You, today" page's last seven days, the Notebook card's heads), in
/// equal columns. All the days share one row while every column keeps `minimumColumn` (the least head with its ring's room, or
/// the widest letter, whichever is wider); otherwise the days take the fewest rows that fit, shared out evenly (seven days: four
/// over three, never six over one). The head in a column is as large as the text size asks, less the ring's room, never larger
/// than the column (`headSide`).
///
/// Until 30 November 2026 the page's heads were 34 pt at the default size in 46-pt cells: seven of them, 322 pt, in a column of
/// 298 pt on a 402-pt phone and 216 pt on a 320-pt layout. Every phone narrower than 426 pt drew the page wider than the screen
/// at the default size, and every phone at the larger sizes, since the cells grew with the text.
public enum DayStripFit {

    /// Columns per row for `count` days in `width`. A width not yet measured gives one row.
    public static func columns(count: Int, width: Double, minimumColumn: Double) -> Int {
        guard count > 1 else { return 1 }
        let least: Double = length(minimumColumn)
        guard width.isFinite, width > 0, least > 0 else { return count }
        let fitting: Int = min(count, max(1, Int(((width + tolerance) / least).rounded(.down))))
        let rows: Int = (count + fitting - 1) / fitting
        return (count + rows - 1) / rows
    }

    /// Rows for `count` days at `columns` per row.
    public static func rows(count: Int, columns: Int) -> Int {
        guard count > 0 else { return 0 }
        let perRow: Int = max(columns, 1)
        return (count + perRow - 1) / perRow
    }

    /// The side of a day's head in a column `column` wide: `preferred` (the text size's), at most the column less `ringRoom`.
    public static func headSide(preferred: Double, column: Double, ringRoom: Double) -> Double {
        max(0, min(length(preferred), length(column) - length(ringRoom)))
    }
}

/// A piece of its own width beside a text that wraps (the body-age page's veil before its words, a calibration check's count
/// after its words): beside it while the text keeps its whole width on one line, or at least `minimumTextShare` of the line,
/// else the text and the piece one under the other, each offered the whole line. Text squeezed into a sliver beside a wide piece
/// wraps a few letters a line; a piece wider than the line ran past the card (the veil at AX3 and up on a 320-pt layout).
public enum BesideOrUnderFit {

    /// The share of the line the text keeps beside the piece, at least, when it has to wrap there.
    public static let minimumTextShare: Double = 0.5

    /// Whether a piece `piece` wide, `gap` from the text, leaves a text `text` wide (its one-line width) all of it, or at least
    /// `minimumTextShare` of a line `width` wide. An unmeasured width (not finite, or 0) keeps them beside each other.
    public static func fitsBeside(
        width: Double, piece: Double, gap: Double, text: Double, minimumTextShare: Double = minimumTextShare
    ) -> Bool {
        guard width.isFinite, width > 0 else { return true }
        let room: Double = width - length(piece) - length(gap)
        let needed: Double = min(length(text), min(max(minimumTextShare, 0), 1) * width)
        return room + tolerance >= needed
    }
}

/// Measured widths are fractional: a fit within this much counts.
private let tolerance: Double = 0.01

/// A measured length as a length: not finite or negative reads 0.
private func length(_ value: Double) -> Double {
    value.isFinite ? max(0, value) : 0
}
