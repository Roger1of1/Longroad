import Foundation
import Testing
@testable import AppPresentation

/// The Notebook's fit rules (30 November 2026, Roger on Beta 2233.2: the "Last 7 days" tab and the "You, today" page ran off the
/// right edge; the same morning: "就根据苹果原生态的逻辑，如果真要换排版没办法才能看得舒服的话那就换"). The widths are the views' at
/// the sizes named, worked out from the fonts' advance widths and the text styles' Dynamic Type steps (Reddit Mono 0.5625 em a
/// digit or letter; a CJK glyph 1 em), rounded; the names' widths are estimates (the app measures them as drawn):
///
/// - The ledger's inner width is the screen less 64 pt (the hub's 16-pt sheet inset and the card's 16-pt padding, both sides):
///   256 on a 320-pt layout, 311 on a 375-pt phone, 338 on a 402-pt one, 376 on a 440-pt Pro Max. Its design's names' column is
///   76 pt scaled as a caption (88.7 at xLarge, about 101 at xxLarge, 114 at xxxLarge, 132 from AX1). A weekday stamp ("Wed",
///   "周三") is 18.6 / 22 pt at the default size, 21.9 / 26 at xLarge, 28.7 / 34 at xxxLarge, 33.8 / 40 at AX1, 48.9 / 58 at
///   AX3; the narrow one ("W", "三") a third of the English and half the Chinese. The widest name ("Recovery" in small capitals,
///   "恢复") is about 68 / 28 pt at the default size and, in English, about 155 pt at AX3 (the 8b45bab5 Mac round's screenshot,
///   where "RECOVE" alone took 115 pt of the design's 132).
/// - The "You, today" page's strip is the sheet's text column less the card's padding: the screen less 104 pt (216 on a 320-pt
///   layout, 298 on a 402-pt phone).
/// Pure types only: also built and run on Linux.
@Suite("NotebookWeekLedgerFit: the design's columns, closer columns, stacked or listed, by the width it has")
struct NotebookWeekLedgerFitTests {

    private typealias Arrangement = NotebookWeekLedgerFit.Arrangement

    private static func arrange(
        _ width: Double, design: Double, names: Double, weekday: Double, narrow: Double, drawing: Double = 30
    ) -> Arrangement {
        NotebookWeekLedgerFit.arrangement(
            width: width, designLabel: design, names: names, drawing: drawing, weekday: weekday, narrowWeekday: narrow, days: 7
        )
    }

    private static func columns(_ names: Double, narrow: Bool = false) -> Arrangement {
        Arrangement(form: .columns, labelColumn: names, narrowWeekdays: narrow)
    }

    private static func stacked(narrow: Bool = false) -> Arrangement {
        Arrangement(form: .stacked, labelColumn: 0, narrowWeekdays: narrow)
    }

    private static let list = Arrangement(form: .list, labelColumn: 0, narrowWeekdays: false)

    @Test("A day's column is its head or its weekday with a little paper, whichever is wider")
    func dayColumn() {
        #expect(NotebookWeekLedgerFit.dayColumn(drawing: 30, weekday: 18.6) == 30)
        #expect(NotebookWeekLedgerFit.dayColumn(drawing: 30, weekday: 34) == 34 + NotebookWeekLedgerFit.weekdayGap)
        #expect(NotebookWeekLedgerFit.dayColumn(drawing: .nan, weekday: -3) == NotebookWeekLedgerFit.weekdayGap)
    }

    @Test("The design's columns, unchanged, wherever they fit: every phone from 375 pt at the default size, the Pro Max at xxxLarge")
    func design() {
        // 76 + 7 × 30 = 286.
        #expect(Self.arrange(338, design: 76, names: 68, weekday: 18.6, narrow: 6.2) == Self.columns(76))
        #expect(Self.arrange(311, design: 76, names: 28, weekday: 22, narrow: 11) == Self.columns(76))
        // English 114 + 7 × 30.7 = 328.9 on 402 and on 440.
        #expect(Self.arrange(338, design: 114, names: 105, weekday: 28.7, narrow: 9.6) == Self.columns(114))
        #expect(Self.arrange(376, design: 114, names: 105, weekday: 28.7, narrow: 9.6) == Self.columns(114))
    }

    @Test("A 320-pt layout (an iPhone 17 Pro under Display Zoom, Roger's) keeps the columns at the standard sizes, drawn closer")
    func zoomedStandardSizes() {
        // The default size: the names' column is the names (68 + 8), the days 25.7 pt each, the head 23.7, "Wed" kept.
        #expect(Self.arrange(256, design: 76, names: 68, weekday: 18.6, narrow: 6.2) == Self.columns(76))
        #expect(abs(NotebookWeekLedgerFit.column(width: 256, arrangement: Self.columns(76), days: 7) - 25.714) < 0.01)
        #expect(abs(NotebookWeekLedgerFit.drawingWidth(design: 30, column: 256.0 / 7 - 76.0 / 7) - 23.714) < 0.01)
        // xLarge, Roger's size: English 80 + 8 beside 24-pt days, "Wed" just fits; Chinese 33 + 8 beside 30.7-pt days.
        #expect(Self.arrange(256, design: 88.7, names: 80, weekday: 21.9, narrow: 7.3) == Self.columns(88))
        #expect(Self.arrange(256, design: 88.7, names: 33, weekday: 26, narrow: 13) == Self.columns(41))
        // xxLarge in English: 23-pt days, "W" instead of "Wed".
        #expect(Self.arrange(256, design: 101, names: 87, weekday: 25.3, narrow: 8.4) == Self.columns(95, narrow: true))
    }

    @Test("xxxLarge on a 320-pt layout: English stacks its names (its days would be under 22 pt), Chinese keeps them beside")
    func zoomedXXXLarge() {
        // English: 105 + 8 leaves 20.4 pt a day; stacked, each day 36.6 pt, "Wed" fits, the head full size.
        #expect(Self.arrange(256, design: 114, names: 105, weekday: 28.7, narrow: 9.6) == Self.stacked())
        #expect(NotebookWeekLedgerFit.drawingWidth(design: 30, column: 256.0 / 7) == 30)
        // Chinese: 43 + 8 leaves 29.3 pt a day, "周三" (36) does not fit, "三" does.
        #expect(Self.arrange(256, design: 114, names: 43, weekday: 34, narrow: 17) == Self.columns(51, narrow: true))
    }

    @Test("The accessibility sizes: beside while the days keep their room, stacked, then a list when not even \"W\" fits")
    func accessibilitySizes() {
        // AX1 on a 402-pt phone: the names' 125 + 8 beside 29.3-pt days with "W".
        #expect(Self.arrange(338, design: 132, names: 125, weekday: 33.8, narrow: 11.3) == Self.columns(133, narrow: true))
        // AX3 on a 402-pt phone: "Recovery" (155) whole in a column wider than the design's 132, beside 25-pt days with "W".
        #expect(Self.arrange(338, design: 132, names: 155, weekday: 48.9, narrow: 16.3) == Self.columns(163, narrow: true))
        // AX1 on 320 pt: English stacks with "Wed"; AX3 stacks with "W".
        #expect(Self.arrange(256, design: 132, names: 125, weekday: 33.8, narrow: 11.3) == Self.stacked())
        #expect(Self.arrange(256, design: 132, names: 170, weekday: 48.9, narrow: 16.3) == Self.stacked(narrow: true))
        // AX5 in Chinese on 320 pt: "三" (41 pt) and its paper are wider than a seventh of the card.
        #expect(Self.arrange(256, design: 132, names: 80, weekday: 82, narrow: 41) == Self.list)
    }

    @Test("Each step's edge: exactly fitting counts; a point less goes to the next")
    func thresholds() {
        // The design's 76 + 7 × 30 = 286; then the closer 50 + 8; then 22-pt days beside it (58 + 154 = 212); then stacked down
        // to 7 × 22 = 154.
        #expect(Self.arrange(286, design: 76, names: 50, weekday: 18, narrow: 6) == Self.columns(76))
        #expect(Self.arrange(285, design: 76, names: 50, weekday: 18, narrow: 6) == Self.columns(58))
        #expect(Self.arrange(212, design: 76, names: 50, weekday: 18, narrow: 6) == Self.columns(58))
        #expect(Self.arrange(211, design: 76, names: 50, weekday: 18, narrow: 6) == Self.stacked())
        #expect(Self.arrange(154, design: 76, names: 50, weekday: 18, narrow: 6) == Self.stacked())
        #expect(Self.arrange(154, design: 76, names: 50, weekday: 21, narrow: 7) == Self.stacked(narrow: true))
        #expect(Self.arrange(153, design: 76, names: 50, weekday: 18, narrow: 6) == Self.list)
    }

    @Test("A name never breaks inside its word: the design's column only while the names hold in it, else the names' own")
    func namesWhole() {
        // The design's 76 pt and its days fit 400 pt, but an 80-pt name does not fit 76: the names' own 88.
        #expect(Self.arrange(400, design: 76, names: 80, weekday: 18.6, narrow: 6.2) == Self.columns(88))
        // AX3 on a 402-pt phone: the first closer columns kept 132 and broke "Recovery" ("RECOVE" over "RY").
        let ax3: Arrangement = Self.arrange(338, design: 132, names: 155, weekday: 48.9, narrow: 16.3)
        #expect(ax3.labelColumn >= 155 + NotebookWeekLedgerFit.nameGap)
        // Names too wide to leave the days 22 pt beside them (190 + 8 leaves 20): they go over the days.
        #expect(Self.arrange(338, design: 132, names: 190, weekday: 48.9, narrow: 16.3) == Self.stacked(narrow: true))
        // Names not measured yet: the design's column stands for them.
        #expect(Self.arrange(256, design: 76, names: 0, weekday: 18.6, narrow: 6.2) == Self.columns(76))
    }

    @Test("Bars only: a drawing smaller than 22 pt keeps its size and sets the least column")
    func smallDrawings() {
        // 58 + 7 × 14 = 156 beside; 150 stacks (21.4 a day, "Wed" and its paper 20.6).
        #expect(Self.arrange(156, design: 76, names: 50, weekday: 18.6, narrow: 6.2, drawing: 14) == Self.columns(58, narrow: true))
        #expect(Self.arrange(150, design: 76, names: 50, weekday: 18.6, narrow: 6.2, drawing: 14) == Self.stacked())
        #expect(NotebookWeekLedgerFit.drawingWidth(design: 14, column: 21.4) == 14)
    }

    @Test("A width not measured yet gives the design's columns; a drawing never outgrows its column")
    func unmeasured() {
        #expect(Self.arrange(0, design: 76, names: 68, weekday: 18.6, narrow: 6.2) == Self.columns(76))
        #expect(Self.arrange(.infinity, design: 76, names: 68, weekday: 18.6, narrow: 6.2) == Self.columns(76))
        #expect(Self.arrange(.nan, design: 76, names: 68, weekday: 18.6, narrow: 6.2) == Self.columns(76))
        #expect(NotebookWeekLedgerFit.column(width: .nan, arrangement: Self.columns(76), days: 7) == .infinity)
        #expect(NotebookWeekLedgerFit.column(width: 256, arrangement: Self.stacked(), days: 7) == 256.0 / 7)
        #expect(NotebookWeekLedgerFit.drawingWidth(design: 30, column: .infinity) == 30)
        #expect(NotebookWeekLedgerFit.drawingWidth(design: 30, column: .nan) == 0)
        #expect(NotebookWeekLedgerFit.drawingWidth(design: 30, column: 1) == 0)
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
