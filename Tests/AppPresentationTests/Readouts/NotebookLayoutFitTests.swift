import Foundation
import Testing
@testable import AppPresentation

/// The Notebook's fit rules (30 November 2026, Roger on Beta 2233.2: the "Last 7 days" tab and the "You, today" page ran off the
/// right edge). The widths are the views' at the sizes named, worked out from the fonts' advance widths and the text styles'
/// Dynamic Type steps (Reddit Mono 0.5625 em a digit or letter; a CJK glyph 1 em), rounded:
///
/// - The ledger's inner width is the screen less 64 pt (the hub's 16-pt sheet inset and the card's 16-pt padding, both sides):
///   256 on a 320-pt layout, 311 on a 375-pt phone, 338 on a 402-pt one. Its names' column is 76 pt scaled as a caption
///   (88.7 at xLarge, 114 at xxxLarge, 132 from AX1). A weekday stamp ("Wed", "周三") is 18.6 / 22 pt at the default size, 28.7 /
///   34 at xxxLarge, 33.8 / 40 at AX1, 48.9 / 58 at AX3.
/// - The "You, today" page's strip is the sheet's text column less the card's padding: the screen less 104 pt (216 on a 320-pt
///   layout, 298 on a 402-pt phone).
/// Pure types only: also built and run on Linux.
@Suite("NotebookWeekLedgerFit: the ledger's columns, stacked or listed by the width it has")
struct NotebookWeekLedgerFitTests {

    private static func form(_ width: Double, label: Double, weekday: Double) -> NotebookWeekLedgerFit.Form {
        let day: Double = NotebookWeekLedgerFit.dayColumn(drawing: 30, weekday: weekday)
        return NotebookWeekLedgerFit.form(width: width, labelColumn: label, dayColumn: day, days: 7)
    }

    @Test("A day's column is its head or its weekday with a little paper, whichever is wider")
    func dayColumn() {
        #expect(NotebookWeekLedgerFit.dayColumn(drawing: 30, weekday: 18.6) == 30)
        #expect(NotebookWeekLedgerFit.dayColumn(drawing: 30, weekday: 34) == 34 + NotebookWeekLedgerFit.weekdayGap)
        #expect(NotebookWeekLedgerFit.dayColumn(drawing: .nan, weekday: -3) == NotebookWeekLedgerFit.weekdayGap)
    }

    @Test("The default size keeps the design's columns on every phone from 375 pt; a 320-pt layout stacks the names")
    func defaultSize() {
        // 76 + 7 × 30 = 286.
        #expect(Self.form(338, label: 76, weekday: 18.6) == .columns)
        #expect(Self.form(311, label: 76, weekday: 22) == .columns)
        #expect(Self.form(256, label: 76, weekday: 18.6) == .stacked, "286 pt of names and heads in a 256-pt card")
    }

    @Test("Roger's zoomed phone of 9 November 2026 (320 pt, xLarge) stacks in both languages")
    func zoomedXLarge() {
        #expect(Self.form(256, label: 88.7, weekday: 21.9) == .stacked)
        #expect(Self.form(256, label: 88.7, weekday: 26) == .stacked)
    }

    @Test("xxxLarge: columns on a 402-pt phone in English, stacked in Chinese, whose weekdays are wider; stacked on 375 pt")
    func xxxLarge() {
        // English 114 + 7 × 30.7 = 328.9; Chinese 114 + 7 × 36 = 366.
        #expect(Self.form(338, label: 114, weekday: 28.7) == .columns)
        #expect(Self.form(338, label: 114, weekday: 34) == .stacked)
        #expect(Self.form(311, label: 114, weekday: 28.7) == .stacked, "324 pt of names and heads overflowed 311 before")
        #expect(Self.form(256, label: 114, weekday: 34) == .stacked)
    }

    @Test("The accessibility sizes stack while seven weekdays fit, and list when they do not")
    func accessibilitySizes() {
        // AX1: English 7 × 35.8 = 250.3, Chinese 7 × 42 = 294. AX3: English 7 × 50.9 = 356.3.
        #expect(Self.form(256, label: 132, weekday: 33.8) == .stacked)
        #expect(Self.form(256, label: 132, weekday: 40) == .list)
        #expect(Self.form(338, label: 132, weekday: 40) == .stacked)
        #expect(Self.form(338, label: 132, weekday: 48.9) == .list)
    }

    @Test("Exactly fitting counts; a point less does not")
    func threshold() {
        #expect(NotebookWeekLedgerFit.form(width: 286, labelColumn: 76, dayColumn: 30, days: 7) == .columns)
        #expect(NotebookWeekLedgerFit.form(width: 285, labelColumn: 76, dayColumn: 30, days: 7) == .stacked)
        #expect(NotebookWeekLedgerFit.form(width: 210, labelColumn: 76, dayColumn: 30, days: 7) == .stacked)
        #expect(NotebookWeekLedgerFit.form(width: 209, labelColumn: 76, dayColumn: 30, days: 7) == .list)
    }

    @Test("A width not measured yet gives the design's columns")
    func unmeasured() {
        #expect(NotebookWeekLedgerFit.form(width: 0, labelColumn: 76, dayColumn: 30, days: 7) == .columns)
        #expect(NotebookWeekLedgerFit.form(width: .infinity, labelColumn: 76, dayColumn: 30, days: 7) == .columns)
        #expect(NotebookWeekLedgerFit.form(width: .nan, labelColumn: 76, dayColumn: 30, days: 7) == .columns)
    }
}

@Suite("DayStripFit: seven days in a row while they fit, else even rows")
struct DayStripFitTests {

    /// The page's strip: the least head (18 pt) and its ring's room (12 pt).
    private static let leastColumn: Double = 30

    @Test("The page's strip keeps one row at the default size, down to a 320-pt layout, its heads given way to the column")
    func oneRow() {
        #expect(DayStripFit.columns(count: 7, width: 298, minimumColumn: Self.leastColumn) == 7)
        #expect(DayStripFit.columns(count: 7, width: 216, minimumColumn: Self.leastColumn) == 7)
        // 402 pt: 298 / 7 = 42.6 a column, a 30.6-pt head where 34 ran off the screen; 320 pt: an 18.9-pt head.
        #expect(abs(DayStripFit.headSide(preferred: 34, column: 298.0 / 7, ringRoom: 12) - 30.571) < 0.01)
        #expect(abs(DayStripFit.headSide(preferred: 34, column: 216.0 / 7, ringRoom: 12) - 18.857) < 0.01)
        // A wide phone (440 pt) keeps the design's 34.
        #expect(DayStripFit.headSide(preferred: 34, column: 336.0 / 7, ringRoom: 12) == 34)
    }

    @Test("Letters wider than a seventh of the line take two rows, four over three")
    func twoRows() {
        // AX3 in Chinese on a 320-pt layout: "小" 35.5 pt and 4 pt of paper; five would fit, seven take two rows.
        #expect(DayStripFit.columns(count: 7, width: 216, minimumColumn: 39.5) == 4)
        #expect(DayStripFit.rows(count: 7, columns: 4) == 2)
        // Six fit: still four over three, never six over one.
        #expect(DayStripFit.columns(count: 7, width: 6 * 40, minimumColumn: 40) == 4)
        // Three fit: three rows of three at most.
        #expect(DayStripFit.columns(count: 7, width: 3 * 40, minimumColumn: 40) == 3)
        #expect(DayStripFit.rows(count: 7, columns: 3) == 3)
        // Not even one: one a row.
        #expect(DayStripFit.columns(count: 7, width: 20, minimumColumn: 40) == 1)
    }

    @Test("Exactly seven columns' width counts; a point less wraps")
    func threshold() {
        #expect(DayStripFit.columns(count: 7, width: 210, minimumColumn: 30) == 7)
        #expect(DayStripFit.columns(count: 7, width: 209, minimumColumn: 30) == 4)
    }

    @Test("Nothing measured, or one day: one row")
    func degenerate() {
        #expect(DayStripFit.columns(count: 7, width: 0, minimumColumn: 30) == 7)
        #expect(DayStripFit.columns(count: 7, width: .nan, minimumColumn: 30) == 7)
        #expect(DayStripFit.columns(count: 7, width: 216, minimumColumn: 0) == 7)
        #expect(DayStripFit.columns(count: 1, width: 10, minimumColumn: 30) == 1)
        #expect(DayStripFit.columns(count: 0, width: 216, minimumColumn: 30) == 1)
        #expect(DayStripFit.rows(count: 0, columns: 4) == 0)
        #expect(DayStripFit.headSide(preferred: 34, column: 8, ringRoom: 12) == 0)
    }
}

@Suite("BesideOrUnderFit: a piece beside its text while the text keeps its line or half the line")
struct BesideOrUnderFitTests {

    @Test("The body-age veil (92 pt at the default size, scaled as body) beside its words, under them from AX1 on 320 pt")
    func veil() {
        // The words' one-line width: about 150 pt at the default size, 260 at AX1.
        #expect(BesideOrUnderFit.fitsBeside(width: 216, piece: 92, gap: 14, text: 150))
        #expect(BesideOrUnderFit.fitsBeside(width: 298, piece: 124.5, gap: 14, text: 200), "xxxLarge on 402 pt")
        #expect(!BesideOrUnderFit.fitsBeside(width: 216, piece: 151.5, gap: 14, text: 260), "AX1 on 320 pt")
        #expect(!BesideOrUnderFit.fitsBeside(width: 216, piece: 287, gap: 14, text: 560), "AX5: wider than the line")
    }

    @Test("A calibration check's count beside its words at the default size, under them at xxxLarge on 320 pt")
    func calibrationCount() {
        // The line after the check mark: 216 − 22 − 10 at the default size, 216 − 29.8 − 10 at xxxLarge; the words' longest
        // line (a gate's sentence) far wider than either.
        #expect(BesideOrUnderFit.fitsBeside(width: 184, piece: 75.1, gap: 8, text: 400))
        #expect(!BesideOrUnderFit.fitsBeside(width: 176.2, piece: 101.7, gap: 8, text: 600))
        #expect(BesideOrUnderFit.fitsBeside(width: 258.2, piece: 101.7, gap: 8, text: 600), "xxxLarge on 402 pt")
    }

    @Test("A short text that keeps its whole line stays beside, though under half the line")
    func shortText() {
        // Offered exactly its one-line width (a stack measuring it): 92 + 14 + 80.
        #expect(BesideOrUnderFit.fitsBeside(width: 186, piece: 92, gap: 14, text: 80))
        #expect(!BesideOrUnderFit.fitsBeside(width: 185, piece: 92, gap: 14, text: 80))
    }

    @Test("Exactly half counts; less does not; an unmeasured line keeps them beside")
    func threshold() {
        #expect(BesideOrUnderFit.fitsBeside(width: 200, piece: 90, gap: 10, text: 300))
        #expect(!BesideOrUnderFit.fitsBeside(width: 200, piece: 91, gap: 10, text: 300))
        #expect(BesideOrUnderFit.fitsBeside(width: 0, piece: 500, gap: 10, text: 300))
        #expect(BesideOrUnderFit.fitsBeside(width: .infinity, piece: 500, gap: 10, text: 300))
    }
}
