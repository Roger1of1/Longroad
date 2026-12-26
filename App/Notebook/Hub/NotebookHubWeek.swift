import AppPresentation
import Foundation
import Insights
import SceneEngine
import SceneRendering
import SwiftUI
import VitalsCore

/// The "Last 7 days" tab of Details: a ledger card of the last seven days, today last and washed in pen, one row for each reading that
/// has data. The person's row is each day's head (the records the "You today" page already loads), recovery a small slope glyph by
/// the day's tier, sleep and steps a bar a day with a dashed line at the person's usual. Which rows there are and
/// what they read is `NotebookWeek`'s; a day without a value shows the notebook's dash. A tap on a head says that day's reason in one
/// line under the row, as on the page "You today" (D-UI-25, 25 December 2026); a second tap takes it away.
///
/// The ledger keeps the design's arrangement while it can be made to fit comfortably, Apple's way (`NotebookWeekLedgerFit`;
/// Roger, 30 November 2026: "就根据苹果原生态的逻辑，如果真要换排版没办法才能看得舒服的话那就换"), not by the text size: the row
/// names in the design's column beside the seven days when both fit; else the names' column as narrow as the names, each day's
/// drawing giving way to its column (down to about three quarters of the head) and the weekday stamps narrow ("W", "三") when
/// "Wed" and "周三" do not fit; only then each row's name over the seven columns, which take the card's width; and each row a
/// list of its days, a line a day, when not even seven columns fit. The names, the stamps and the width are measured as drawn
/// (`measurers`, `OfferedWidthLayout`). Roger, on Beta 2233.2: the tab ran off the right edge of his phone. Until then the names
/// and seven columns were drawn at every size below AX1 whatever the width: 286 pt of names and heads at the default size in a
/// 256-pt card on a 320-pt layout (Display Zoom on a small iPhone), 324 pt at xxxLarge in a 311-pt card on a 375-pt phone; and a
/// weekday wider than its column was cut to "…" (Chinese at xxxLarge).
///
/// VoiceOver reads the ledger by row: a row is one element named for its reading, and its value is the week in order, each day
/// with its weekday and its value ("Friday, 7 hours, 24 minutes. Saturday, 6 hours, 50 minutes. …"; the person's with the reason: "Friday: you slept
/// less, Looking old. …"). One element a row, not one a day: a day's drawing is far smaller than a finger (28 × 17 pt, the audit's
/// "Hit area is too small" in the Mac round on 477ff45c, 17 November 2026), and a row's seven short days heard in one go tell the
/// week in four stops instead of twenty-eight, with no gesture to learn; the charts' adjustable stepping suits their tens of points,
/// not seven.
struct NotebookHubWeekView: View {
    let week: NotebookWeek
    /// The figure-age page's week: each day's recorded level (matched to the ledger's days by day).
    let heads: [FigureAgePage.Day]
    let family: String

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.notebookMotion) private var motion
    @Environment(\.notebookMargins) private var margins
    @ScaledMetric(relativeTo: .caption) private var labelWidth: CGFloat = 76
    /// The day whose head was tapped: its reason stands under the row.
    @State private var chosen: LocalDay?
    /// The width the tab offers the ledger (`OfferedWidthLayout`); nil until laid out.
    @State private var offeredWidth: CGFloat?
    /// The widest weekday stamp as drawn now, abbreviated ("Wed") and narrow ("W") (`measurers`).
    @State private var weekdayWidth: CGFloat = 0
    @State private var narrowWeekdayWidth: CGFloat = 0
    /// The widest row name (with its unit) as drawn now, on one line (`measurers`).
    @State private var namesWidth: CGFloat = 0

    /// The ledger's rows; the raw values are their identifiers' (`AccessibilityID.Notebook.weekRow`).
    private enum Row: String, CaseIterable {
        case figure
        case recovery
        case sleep
        case road
    }

    private static let cellHeight: CGFloat = 48
    private static let barBox: CGFloat = 38
    /// The drawings' widths: a head, recovery's slope glyph, a bar.
    private static let headSide: CGFloat = 30
    private static let slopeGlyph = CGSize(width: 28, height: 17)
    private static let barWidth: CGFloat = 14

    private var rows: [Row] {
        var shown: [Row] = []
        if people.contains(where: { $0.level != nil }) { shown.append(.figure) }
        if !week.recovery.isEmpty { shown.append(.recovery) }
        if week.sleep != nil { shown.append(.sleep) }
        if week.steps != nil { shown.append(.road) }
        return shown
    }

    private var hasUsual: Bool {
        week.sleep?.usual != nil || week.steps?.usual != nil
    }

    var body: some View {
        let shown: [Row] = rows
        OfferedWidthLayout {
            VStack(alignment: .leading, spacing: 12) {
                if shown.isEmpty {
                    Text("home.notebook.week.empty \(NotebookWeek.dayCount)")
                        .notebookText(.body)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.leading, margins.textLeading - margins.pieceTrailing)
                } else {
                    rangeCaption
                        .padding(.leading, margins.textLeading - margins.pieceTrailing)
                    ledger(shown, arrangement: arrangement(shown))
                    if hasUsual {
                        Text("home.notebook.week.legend")
                            .notebookText(.fine)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.leading, margins.textLeading - margins.pieceTrailing)
                    }
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { width in
            if offeredWidth != width { offeredWidth = width }
        }
        .background(alignment: .topLeading) { measurers(shown) }
        .choiceFeedback(chosen)
        .padding(.top, 18)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Notebook.week)
    }

    // MARK: Fit

    /// The ledger's width inside its card's padding; nil until the tab's width is measured.
    private var innerWidth: CGFloat? {
        offeredWidth.map { width in width - 2 * NotebookMetrics.pieceTextInset }
    }

    /// The arrangement that fits the width offered (`NotebookWeekLedgerFit`); the design's columns until that width, the names
    /// and the stamps are measured.
    private func arrangement(_ shown: [Row]) -> NotebookWeekLedgerFit.Arrangement {
        guard let innerWidth, namesWidth > 0, weekdayWidth > 0, narrowWeekdayWidth > 0 else {
            return NotebookWeekLedgerFit.Arrangement(form: .columns, labelColumn: Double(labelColumn), narrowWeekdays: false)
        }
        return NotebookWeekLedgerFit.arrangement(
            width: Double(innerWidth), designLabel: Double(labelColumn), names: Double(namesWidth),
            drawing: Double(drawingWidth(shown)), weekday: Double(weekdayWidth), narrowWeekday: Double(narrowWeekdayWidth),
            days: week.days.count
        )
    }

    /// A day's column in `arrangement`, for its drawings (unbounded until measured, and in the list).
    private func column(_ arrangement: NotebookWeekLedgerFit.Arrangement) -> CGFloat {
        guard let innerWidth, arrangement.form != .list else { return .infinity }
        return CGFloat(NotebookWeekLedgerFit.column(width: Double(innerWidth), arrangement: arrangement, days: week.days.count))
    }

    /// The widest drawing a day's column holds in the rows shown.
    private func drawingWidth(_ shown: [Row]) -> CGFloat {
        let widths: [CGFloat] = shown.map { (row: Row) -> CGFloat in
            switch row {
            case .figure: Self.headSide
            case .recovery: Self.slopeGlyph.width
            case .sleep, .road: Self.barWidth
            }
        }
        return widths.max() ?? Self.headSide
    }

    /// Every day's weekday stamp, abbreviated and narrow, and every row's name, drawn unseen at their own widths: the widest of
    /// each is what the arrangement must hold.
    private func measurers(_ shown: [Row]) -> some View {
        ZStack(alignment: .topLeading) {
            widest(of: week.days.indices.map { index in weekday(index, style: .abbreviated) }, into: $weekdayWidth)
            widest(of: week.days.indices.map { index in weekday(index, style: .narrow) }, into: $narrowWeekdayWidth)
            widest(of: shown.map { row in label(row) }, into: $namesWidth)
        }
        .hidden()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The pieces stacked at their own widths, the widest written to `width`.
    private func widest<Piece: View>(of pieces: [Piece], into width: Binding<CGFloat>) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(pieces.indices, id: \.self) { index in
                pieces[index]
                    .fixedSize()
            }
        }
        .fixedSize()
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { measured in
            if width.wrappedValue != measured { width.wrappedValue = measured }
        }
    }

    // MARK: Layout

    private var rangeCaption: some View {
        let first: Date = date(of: week.days.first?.day)
        let last: Date = date(of: week.days.last?.day)
        let start: Text = Text(first, format: .dateTime.month(.abbreviated).day())
        let end: Text = Text(last, format: .dateTime.month(.abbreviated).day())
        return Text("home.notebook.week.range \(start) \(end)")
            .notebookText(.sectionCaption)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func ledger(_ shown: [Row], arrangement: NotebookWeekLedgerFit.Arrangement) -> some View {
        let day: CGFloat = column(arrangement)
        let stamps: Date.FormatStyle.Symbol.Weekday = arrangement.narrowWeekdays ? .narrow : .abbreviated
        VStack(alignment: .leading, spacing: 0) {
            switch arrangement.form {
            case .columns:
                let names = CGFloat(arrangement.labelColumn)
                dayHeader(leading: names, style: stamps)
                ForEach(shown, id: \.self) { row in
                    rule
                    gridRow(row, names: names, column: day)
                    if row == .figure { reason }
                }
            case .stacked:
                dayHeader(leading: 0, style: stamps)
                ForEach(shown, id: \.self) { row in
                    rule
                    stackedRow(row, column: day)
                    if row == .figure { reason }
                }
            case .list:
                ForEach(shown, id: \.self) { row in
                    listRow(row)
                    rule
                }
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, NotebookMetrics.pieceTextInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .notebookPiece(seed: 13)
    }

    private var rule: some View {
        Rectangle()
            .fill(NotebookColor.cardRule.color)
            .frame(height: NotebookMetrics.hairline)
            .accessibilityHidden(true)
    }

    /// The weekday names over the columns, today's in pen; `leading` is the names' column before them (none when stacked), and
    /// `style` the stamps' length ("Wed", or "W" when that does not fit).
    private func dayHeader(leading: CGFloat, style: Date.FormatStyle.Symbol.Weekday) -> some View {
        HStack(alignment: .center, spacing: 0) {
            if leading > 0 {
                Color.clear
                    .frame(width: leading, height: 1)
            }
            ForEach(week.days.indices, id: \.self) { index in
                weekday(index, style: style)
                    .frame(maxWidth: .infinity, minHeight: 32)
                    .background(week.days[index].isToday ? NotebookColor.penWash.color : Color.clear)
            }
        }
        .accessibilityHidden(true)
    }

    /// The design's names' column.
    private var labelColumn: CGFloat { min(labelWidth, 132) }

    private func weekday(_ index: Int, style: Date.FormatStyle.Symbol.Weekday) -> some View {
        let day: NotebookWeek.Day = week.days[index]
        return Text(date(of: day.day), format: .dateTime.weekday(style))
            .notebookText(.stamp, color: day.isToday ? NotebookColor.pen : NotebookColor.ink2)
            .lineLimit(1)
    }

    private func gridRow(_ row: Row, names: CGFloat, column: CGFloat) -> some View {
        HStack(alignment: .center, spacing: 0) {
            label(row)
                .frame(width: names, alignment: .leading)
            days(row, column: column)
        }
        .modifier(SpokenRow(name: rowName(row), week: spokenWeek(row), identifier: AccessibilityID.Notebook.weekRow(row.rawValue)))
    }

    /// The names do not fit beside the columns: the reading's name on a line of its own, then its seven days across the card.
    private func stackedRow(_ row: Row, column: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            label(row)
                .padding(.top, 8)
            HStack(alignment: .center, spacing: 0) {
                days(row, column: column)
            }
        }
        .modifier(SpokenRow(name: rowName(row), week: spokenWeek(row), identifier: AccessibilityID.Notebook.weekRow(row.rawValue)))
    }

    /// A row's seven days, each in its column (`column` wide: its drawing gives way to it), today's washed in pen.
    private func days(_ row: Row, column: CGFloat) -> some View {
        ForEach(week.days.indices, id: \.self) { index in
            touchable(row, index) {
                drawing(row, index, column: column)
                    .frame(maxWidth: .infinity, minHeight: Self.cellHeight)
            }
            .background(week.days[index].isToday ? NotebookColor.penWash.color : Color.clear)
        }
    }

    /// A day's place in a row. The person's take a tap, the whole place at once, and the chosen one stands on a blue that shows on
    /// today's wash too; the other rows' days only stand there.
    @ViewBuilder
    private func touchable<Drawn: View>(_ row: Row, _ index: Int, @ViewBuilder drawn: () -> Drawn) -> some View {
        if row == .figure {
            let day: LocalDay = people[index].day
            let drawing: Drawn = drawn()
            Button {
                choose(day)
            } label: {
                drawing
                    .background {
                        if chosen == day {
                            RoundedRectangle(cornerRadius: 10)
                                .fill(NotebookColor.penChosen.color)
                        }
                    }
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        } else {
            drawn()
        }
    }

    private func choose(_ day: LocalDay) {
        withAnimation(motion.movement(NotebookMotion.Paper.fold.animation)) {
            chosen = chosen == day ? nil : day
        }
    }

    /// Why the person looked so on the chosen day, under their row (in the list, under the day's own line); VoiceOver has it in the
    /// row's own words.
    @ViewBuilder
    private var reason: some View {
        if let day = people.first(where: { $0.day == chosen }) {
            ReadoutText.dayReason(day, calendar: calendar)
                .notebookText(.body)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 8)
                .accessibilityIdentifier(AccessibilityID.Detail.figureAgeDayReason)
                .transition(.opacity)
        }
    }

    /// Not even seven columns fit: the reading's name, then a line for each day.
    private func listRow(_ row: Row) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            label(row)
                .padding(.top, 10)
            ForEach(week.days.indices, id: \.self) { index in
                touchable(row, index) {
                    HStack(alignment: .center, spacing: 12) {
                        weekday(index, style: .abbreviated)
                            .frame(minWidth: 56, alignment: .leading)
                        drawing(row, index, column: .infinity)
                            .frame(minWidth: 56, minHeight: NotebookMetrics.minimumHitTarget)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 2)
                }
                .background(week.days[index].isToday ? NotebookColor.penWash.color : Color.clear)
                if row == .figure, people[index].day == chosen { reason }
            }
        }
        .modifier(SpokenRow(name: rowName(row), week: spokenWeek(row), identifier: AccessibilityID.Notebook.weekRow(row.rawValue)))
    }

    private func label(_ row: Row) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            rowName(row)
                .notebookText(.marginLabel)
                .fixedSize(horizontal: false, vertical: true)
            if let caption = rowCaption(row) {
                caption
                    .notebookText(.secondary)
                    .textCase(.lowercase)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: Words

    private func rowName(_ row: Row) -> Text {
        switch row {
        case .figure: Text("home.notebook.week.you")
        case .recovery: Text("home.notebook.week.recovery")
        case .sleep: Text("home.notebook.week.sleep")
        case .road: Text("home.notebook.week.road")
        }
    }

    /// The unit under a row's name ("hours"); none under "You" and "Recovery", whose picture words ("the figure", "the slope") are
    /// gone since 28 November 2026 (Roger, the UI text audit's L6), nor under "Steps", which is its own unit (D-UI-25).
    private func rowCaption(_ row: Row) -> Text? {
        switch row {
        case .figure, .recovery, .road: nil
        case .sleep: Text("home.notebook.week.hours")
        }
    }

    // MARK: Cells

    /// A row's week as VoiceOver reads it, the days in order, one sentence each ("Friday, 7 hours, 24 minutes. Saturday, 6 hours, 50 minutes.").
    private func spokenWeek(_ row: Row) -> Text {
        let days: [Text] = week.days.indices.map { (index: Int) -> Text in spokenDay(row, index) }
        guard let first = days.first else { return Text(verbatim: "") }
        return days.dropFirst().reduce(first) { (said: Text, next: Text) -> Text in
            Text("home.notebook.week.days.a11y \(said) \(next)")
        }
    }

    /// One day of a row as VoiceOver reads it: the weekday and the value ("Friday, 7 hours, 24 minutes"), and of the person's row the reason
    /// that a tap shows, with how they looked ("Friday: you slept less, Looking old").
    private func spokenDay(_ row: Row, _ index: Int) -> Text {
        switch row {
        case .figure:
            let why: Text = ReadoutText.dayReason(people[index], calendar: calendar)
            return ReadoutText.dayLook(people[index]).map { look in Text("home.notebook.week.day.a11y \(why) \(look)") } ?? why
        case .recovery:
            return spoken(slope(index).map { slope in Text(ReadoutText.recoveryWord(slope)) }, on: index)
        case .sleep:
            let parts: DurationParts? = week.sleep?.values[index].flatMap { hours in DurationParts.make(hours: hours) }
            return spoken(parts.map { parts in Text(verbatim: parts.spoken(locale)) }, on: index)
        case .road:
            return spoken(week.steps?.values[index].map { steps in ReadoutText.steps(Int(steps.rounded())) }, on: index)
        }
    }

    /// A day's value after its weekday; nil: none that day.
    private func spoken(_ value: Text?, on index: Int) -> Text {
        let name: Text = Text(date(of: week.days[index].day), format: .dateTime.weekday(.wide))
        let what: Text = value ?? Text("home.notebook.week.none")
        return Text("home.notebook.week.day.a11y \(name) \(what)")
    }

    /// A day's drawing in a row (not an accessibility element of its own: the row speaks for its days, `spokenWeek`), at its own
    /// size or the day's `column` less 2 pt of paper, whichever is smaller (`NotebookWeekLedgerFit.drawingWidth`).
    @ViewBuilder
    private func drawing(_ row: Row, _ index: Int, column: CGFloat) -> some View {
        let isToday: Bool = week.days[index].isToday
        switch row {
        case .figure:
            if let level = people[index].level {
                let side = CGFloat(NotebookWeekLedgerFit.drawingWidth(design: Double(Self.headSide), column: Double(column)))
                SceneFigureHead(figureBody: DrawnFigure.headBody(level: level, family: family))
                    .frame(width: side, height: side)
            } else {
                dash
            }
        case .recovery:
            if let slope = slope(index) {
                let width = CGFloat(
                    NotebookWeekLedgerFit.drawingWidth(design: Double(Self.slopeGlyph.width), column: Double(column))
                )
                let height: CGFloat = Self.slopeGlyph.height * width / Self.slopeGlyph.width
                MarkImage(NotebookMark.tier(slope))
                    .frame(width: width, height: height)
                    .foregroundStyle(isToday ? NotebookColor.pen.color : NotebookColor.ink.color)
            } else {
                dash
            }
        case .sleep:
            if let bars = week.sleep {
                barCell(bars, index, isToday: isToday, column: column)
            }
        case .road:
            if let bars = week.steps {
                barCell(bars, index, isToday: isToday, column: column)
            }
        }
    }

    private var dash: some View {
        Text(verbatim: "\u{2013}")
            .notebookText(.secondary)
    }

    /// A bar from the cell's floor, and the dashed line at the usual across the cell (the cells touch, so the line runs on).
    private func barCell(_ bars: NotebookWeek.Bars, _ index: Int, isToday: Bool, column: CGFloat) -> some View {
        let box: CGFloat = Self.barBox
        let barWidth = CGFloat(NotebookWeekLedgerFit.drawingWidth(design: Double(Self.barWidth), column: Double(column)))
        let value: Double? = bars.normalised[index]
        return ZStack(alignment: .bottom) {
            if let usual = bars.usualNormalised {
                HubDashedLine()
                    .stroke(NotebookColor.ink3.color, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .frame(height: 1)
                    .padding(.bottom, CGFloat(usual) * box)
            }
            if let value {
                RoundedRectangle(cornerRadius: 2)
                    .fill(isToday ? NotebookColor.pen.color : NotebookColor.ink2.color)
                    .frame(width: barWidth, height: max(3, CGFloat(value) * box))
            } else {
                dash
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: box + 6, alignment: .bottom)
    }

    // MARK: Data

    /// The person of each column, by the night before that day (`NotebookWeek.people`): one for every day of the week.
    private var people: [FigureAgePage.Day] { week.people(heads) }

    private func slope(_ index: Int) -> SlopeTier? {
        guard week.recovery.indices.contains(index) else { return nil }
        return week.recovery[index]
    }

    /// Noon of a local day on the person's calendar (a date to format a weekday from).
    private func date(of day: LocalDay?) -> Date {
        guard let day else { return Date(timeIntervalSince1970: 0) }
        let components = DateComponents(year: day.year, month: day.month, day: day.day, hour: 12)
        return calendar.date(from: components) ?? Date(timeIntervalSince1970: 0)
    }
}

/// A row as VoiceOver meets it: one element, its reading's name with the week as its value.
private struct SpokenRow: ViewModifier {
    let name: Text
    let week: Text
    let identifier: String

    func body(content: Content) -> some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(name)
            .accessibilityValue(week)
            .accessibilityIdentifier(identifier)
    }
}

/// A horizontal line through the middle of its frame.
private struct HubDashedLine: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}
