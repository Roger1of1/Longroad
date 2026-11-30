import Foundation

// How the Notebook's wide pieces fit the width they are given (30 November 2026). Roger, on Beta 2233.2: the "Last 7 days" tab
// and the "You, today" page ran off the right edge of his phone, perhaps at his larger text size. Every phone and every text
// size must fit, down to the narrowest layout an iOS 17 iPhone gives (320 pt, a small iPhone under Display Zoom) at AX5. Each
// rule below picks an arrangement by whether it fits the width it is given, never by a text-size threshold, so what holds at one
// width and size holds at every other. The rules are pure; the views measure what they draw and lay it out
// (`NotebookHubWeekView`, `DayStripLayout`, `BesideOrUnderLayout`). Lengths are points; a length that is not finite or is
// negative reads 0.

/// The Last 7 days ledger's form. A day's column is as wide as its widest drawing (the figure's 30-pt head) and its weekday
/// stamp with a little paper either side (`dayColumn`), whichever is wider.
///
/// - **Columns**, the design's ledger: the row names in a column of their own, then the seven day columns, when both fit.
/// - **Stacked**: each row's name on a line of its own over the seven day columns, which then take the whole width, when the
///   seven columns fit but not beside the names (a 320-pt layout from the default size; the zoomed phone Roger used on
///   9 November 2026 needs this one).
/// - **List**: each row a list of its days, a line a day, when not even the seven columns fit (the large accessibility sizes,
///   where the weekday stamps alone outgrow their columns).
///
/// Until 30 November 2026 the ledger drew the columns at every size below AX1 whatever the width: 286 pt of names and heads at
/// the default size in a 256-pt card on a 320-pt layout, 324 pt at xxxLarge in a 311-pt card on a 375-pt phone.
public enum NotebookWeekLedgerFit {

    public enum Form: Sendable, Equatable {
        case columns
        case stacked
        case list
    }

    /// The least paper between two neighbouring weekday stamps (half either side of each).
    public static let weekdayGap: Double = 2

    /// The least width of a day's column: its widest drawing, or its weekday stamp and `weekdayGap`, whichever is wider.
    public static func dayColumn(drawing: Double, weekday: Double) -> Double {
        max(length(drawing), length(weekday) + weekdayGap)
    }

    /// The form for a ledger `width` wide inside its card's padding: `days` columns of at least `dayColumn`, and in the columns
    /// form the names' `labelColumn` before them. A width not yet measured (not finite, or 0) gives the design's columns.
    public static func form(width: Double, labelColumn: Double, dayColumn: Double, days: Int) -> Form {
        guard width.isFinite, width > 0 else { return .columns }
        let columns: Double = Double(max(days, 1)) * length(dayColumn)
        if columns + length(labelColumn) <= width + tolerance { return .columns }
        if columns <= width + tolerance { return .stacked }
        return .list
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
