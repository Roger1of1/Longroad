import AppPresentation
import Foundation
import Insights
import SceneEngine
import SceneRendering
import SwiftUI
import VitalsCore

/// The hub's "Last 7 days" tab: a ledger card of the last seven days, today last and washed in pen, one row for each reading that
/// has data. The figure's row is each day's head (the figure-age records the "You, today" page already loads), recovery a small
/// slope glyph by the day's tier, sleep and road a bar a day with a dashed line at the person's usual. Which rows there are and
/// what they read is `NotebookWeek`'s; a day without a value shows the notebook's dash. At the accessibility sizes the seven
/// columns would not hold the text, so each row becomes a list of its days.
///
/// VoiceOver reads the ledger by row: a row is one element named for its reading, and its value is the week in order, each day
/// with its weekday and its value ("Friday, 7 h 24 min. Saturday, 6 h 50 min. …"). One element a row, not one a day: a day's
/// drawing is far smaller than a finger (28 × 17 pt, the audit's "Hit area is too small" in the Mac round on 477ff45c, 17
/// November 2026), and a row's seven short days heard in one go tell the week in four stops instead of twenty-eight, with no
/// gesture to learn; the charts' adjustable stepping suits their tens of points, not seven.
struct NotebookHubWeekView: View {
    let week: NotebookWeek
    /// The figure-age page's week: each day's recorded level (matched to the ledger's days by day).
    let heads: [FigureAgePage.Day]
    let family: String

    @Environment(\.calendar) private var calendar
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .caption) private var labelWidth: CGFloat = 76

    /// The ledger's rows.
    private enum Row: CaseIterable {
        case figure
        case recovery
        case sleep
        case road
    }

    private static let cellHeight: CGFloat = 48
    private static let barBox: CGFloat = 38

    private var rows: [Row] {
        var shown: [Row] = []
        if week.headLevels(heads).contains(where: { $0 != nil }) { shown.append(.figure) }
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
        VStack(alignment: .leading, spacing: 12) {
            if shown.isEmpty {
                Text("home.notebook.week.empty \(NotebookWeek.dayCount)")
                    .notebookText(.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, NotebookMetrics.textLeading - NotebookMetrics.pieceInset)
            } else {
                rangeCaption
                    .padding(.leading, NotebookMetrics.textLeading - NotebookMetrics.pieceInset)
                ledger(shown)
                if hasUsual {
                    Text("home.notebook.week.legend")
                        .notebookText(.fine)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.leading, NotebookMetrics.textLeading - NotebookMetrics.pieceInset)
                }
            }
        }
        .padding(.top, 18)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Notebook.week)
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
    private func ledger(_ shown: [Row]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if dynamicTypeSize.isAccessibilitySize {
                ForEach(shown, id: \.self) { row in
                    listRow(row)
                    rule
                }
            } else {
                dayHeader
                ForEach(shown, id: \.self) { row in
                    rule
                    gridRow(row)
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

    /// The weekday names over the columns, today's in pen.
    private var dayHeader: some View {
        HStack(alignment: .center, spacing: 0) {
            Color.clear
                .frame(width: labelColumn, height: 1)
            ForEach(week.days.indices, id: \.self) { index in
                weekday(index, style: .abbreviated)
                    .frame(maxWidth: .infinity, minHeight: 32)
                    .background(week.days[index].isToday ? NotebookColor.penWash.color : Color.clear)
            }
        }
        .accessibilityHidden(true)
    }

    private var labelColumn: CGFloat { min(labelWidth, 132) }

    private func weekday(_ index: Int, style: Date.FormatStyle.Symbol.Weekday) -> some View {
        let day: NotebookWeek.Day = week.days[index]
        return Text(date(of: day.day), format: .dateTime.weekday(style))
            .notebookText(.stamp, color: day.isToday ? NotebookColor.pen : NotebookColor.ink2)
            .lineLimit(1)
    }

    private func gridRow(_ row: Row) -> some View {
        HStack(alignment: .center, spacing: 0) {
            label(row)
                .frame(width: labelColumn, alignment: .leading)
            ForEach(week.days.indices, id: \.self) { index in
                drawing(row, index)
                    .frame(maxWidth: .infinity, minHeight: Self.cellHeight)
                    .background(week.days[index].isToday ? NotebookColor.penWash.color : Color.clear)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(rowName(row))
        .accessibilityValue(spokenWeek(row))
    }

    /// The accessibility sizes: the reading's name, then a line for each day.
    private func listRow(_ row: Row) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            label(row)
                .padding(.top, 10)
            ForEach(week.days.indices, id: \.self) { index in
                HStack(alignment: .center, spacing: 12) {
                    weekday(index, style: .abbreviated)
                        .frame(minWidth: 56, alignment: .leading)
                    drawing(row, index)
                        .frame(minWidth: 56, minHeight: NotebookMetrics.minimumHitTarget)
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 2)
                .background(week.days[index].isToday ? NotebookColor.penWash.color : Color.clear)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(rowName(row))
        .accessibilityValue(spokenWeek(row))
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

    /// The unit under a row's name ("hours", "steps"); none under "You" and "Recovery", whose picture words ("the figure", "the
    /// slope") are gone since 28 November 2026 (Roger, the UI text audit's L6).
    private func rowCaption(_ row: Row) -> Text? {
        switch row {
        case .figure, .recovery: nil
        case .sleep: Text("home.notebook.week.hours")
        case .road: Text("home.unit.steps")
        }
    }

    private static func recoveryWord(_ slope: SlopeTier) -> LocalizedStringKey {
        ReadoutText.recoveryWord(slope)
    }

    // MARK: Cells

    /// A row's week as VoiceOver reads it, the days in order, one sentence each ("Friday, 7 h 24 min. Saturday, 6 h 50 min.").
    private func spokenWeek(_ row: Row) -> Text {
        let days: [Text] = week.days.indices.map { (index: Int) -> Text in spokenDay(row, index) }
        guard let first = days.first else { return Text(verbatim: "") }
        return days.dropFirst().reduce(first) { (said: Text, next: Text) -> Text in
            Text("home.notebook.week.days.a11y \(said) \(next)")
        }
    }

    /// One day of a row as VoiceOver reads it: the weekday and the value ("Friday, 7 h 24 min").
    private func spokenDay(_ row: Row, _ index: Int) -> Text {
        let what: Text = spoken(row, index)
        let weekdayWord: Text = Text(date(of: week.days[index].day), format: .dateTime.weekday(.wide))
        return Text("home.notebook.week.day.a11y \(weekdayWord) \(what)")
    }

    /// A day's drawing in a row (not an accessibility element of its own: the row speaks for its days, `spokenWeek`).
    @ViewBuilder
    private func drawing(_ row: Row, _ index: Int) -> some View {
        let isToday: Bool = week.days[index].isToday
        switch row {
        case .figure:
            if let level = level(index) {
                SceneFigureHead(figureBody: DrawnFigure.headBody(level: level, family: family))
                    .frame(width: 30, height: 30)
            } else {
                dash
            }
        case .recovery:
            if let slope = slope(index) {
                MarkImage(NotebookMark.tier(slope))
                    .frame(width: 28, height: 17)
                    .foregroundStyle(isToday ? NotebookColor.pen.color : NotebookColor.ink.color)
            } else {
                dash
            }
        case .sleep:
            if let bars = week.sleep {
                barCell(bars, index, isToday: isToday)
            }
        case .road:
            if let bars = week.steps {
                barCell(bars, index, isToday: isToday)
            }
        }
    }

    private var dash: some View {
        Text(verbatim: "\u{2013}")
            .notebookText(.secondary)
    }

    /// A bar from the cell's floor, and the dashed line at the usual across the cell (the cells touch, so the line runs on).
    private func barCell(_ bars: NotebookWeek.Bars, _ index: Int, isToday: Bool) -> some View {
        let box: CGFloat = Self.barBox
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
                    .frame(width: 14, height: max(3, CGFloat(value) * box))
            } else {
                dash
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: box + 6, alignment: .bottom)
    }

    private func spoken(_ row: Row, _ index: Int) -> Text {
        switch row {
        case .figure:
            guard let level = level(index) else { return Text("home.notebook.week.none") }
            return Text(ReadoutText.figureAgeTitle(level))
        case .recovery:
            guard let slope = slope(index) else { return Text("home.notebook.week.none") }
            return Text(Self.recoveryWord(slope))
        case .sleep:
            guard let hours = week.sleep?.values[index], let parts = DurationParts.make(hours: hours) else {
                return Text("home.notebook.week.none")
            }
            return ReadoutText.duration(parts)
        case .road:
            guard let steps = week.steps?.values[index] else { return Text("home.notebook.week.none") }
            let count: Text = Text(Int(steps.rounded()), format: .number)
            return Text("home.notebook.valueUnit \(count) \(Text("home.unit.steps"))")
        }
    }

    // MARK: Data

    /// The head of column `index`: the night before that day's (`NotebookWeek.headLevels`).
    private func level(_ index: Int) -> FigureAgeLevel? {
        let levels: [FigureAgeLevel?] = week.headLevels(heads)
        return levels.indices.contains(index) ? levels[index] : nil
    }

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

/// A horizontal line through the middle of its frame.
private struct HubDashedLine: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}
