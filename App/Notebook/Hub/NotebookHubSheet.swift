import AppPresentation
import SceneEngine
import SwiftUI

/// The two tabs of the Notebook hub.
enum NotebookHubTab: String, CaseIterable, Identifiable {
    case today
    case week

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .today: "home.notebook.tab.today"
        case .week: "home.notebook.tab.week"
        }
    }
}

/// The Notebook hub (product v3, "the place where a person's data lives"): a sheet over Home with every reading in one anatomy
/// (Today) and a ledger of the week (This week). Additive: Home's Notes and the detail pages stay as they are, and a card opens
/// its reading's detail page as a sheet over the hub (the hub owns that route).
///
/// - The paper is the detail sheets' (`NotebookPaper(.sheet)`, laid once as the sheet's background), the title and the date in
///   small caps sit right of the margin rule, and the two tabs are text buttons with a pen-blue underline under the chosen one.
/// - The readouts are Home's own (`homeFrame`, each minute), so a card never disagrees with Home's Notes; the rest of the day's
///   weather is read for the sky's bar (Home's strip is eight hours). The week is read when the hub opens
///   (`HomeReadoutsModel.loadWeek()`), and again when it is open past midnight (the load key).
/// - The body age is veiled here exactly as on Home (`bodyAgeRevealed`, the same state), and revealing it here shows it there.
struct NotebookHubSheet: View {
    let scene: SceneScreenModel
    let readouts: HomeReadoutsModel
    @Binding var bodyAgeRevealed: Bool
    let now: @Sendable () -> Date
    /// Home's frame at a moment (layout, readouts): the hub shows the same readouts Home's Notes does.
    let homeFrame: (Date) -> HomeFrame
    let onClose: () -> Void

    @State private var tab: NotebookHubTab = NotebookHubSheet.startingTab
    @State private var detail: HomeDetailRoute?
    @Environment(\.calendar) private var calendar

    /// The tab the hub opens on: Today; DEBUG's `-DVScreen notebookWeek` opens the week.
    private static var startingTab: NotebookHubTab {
        #if DEBUG
        return DebugLaunchScreen.current == .notebookWeek ? .week : .today
        #else
        return .today
        #endif
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            tabs
            TimelineView(.everyMinute) { context in
                scrolling(at: max(AppClock.shown(context.date), now()))
            }
        }
        // The paper is laid once, as the detail sheets' is (a second layer would double the grid).
        .presentationBackground {
            NotebookPaper(.sheet, pattern: .grid(offset: 0), showsMarginRule: true)
        }
        .presentationCornerRadius(NotebookMetrics.sheetCornerRadius)
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
        .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Notebook.sheet))
        .sheet(item: $detail) { route in
            HomeDetailSheet(page: route.page, scene: scene, readouts: readouts, bodyAgeRevealed: $bodyAgeRevealed, now: now) {
                detail = nil
            }
        }
        .task(id: weekLoadKey) {
            await readouts.loadWeek()
        }
    }

    /// The day the week was read for: the ledger is read again once the hub is open past midnight.
    private var weekLoadKey: Int {
        readouts.today.dayNumber
    }

    // MARK: Header and tabs

    /// The title with the date, and the close button (the detail sheets' top row: a pencil grabber over it).
    private var header: some View {
        HStack(alignment: .center, spacing: 0) {
            LabelStampLayout(alignment: .firstTextBaseline, gap: 12) {
                Text("scene.notebook.button")
                    .notebookText(.pageTitle)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                TimelineView(.everyMinute) { context in
                    Text(AppClock.shown(context.date), format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
                        .notebookText(.headerLabel)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.leading, NotebookMetrics.textLeading)
            .frame(maxWidth: .infinity, alignment: .leading)
            NotebookCloseButton(close: NotebookCloseAction(identifier: AccessibilityID.Notebook.close, action: onClose))
                .padding(.trailing, 8)
        }
        .padding(.top, 28)
        .overlay(alignment: .top) {
            MarkImage(.grabber)
                .frame(width: 40, height: 6)
                .foregroundStyle(NotebookColor.ink3.color.opacity(0.75))
                .padding(.top, 8)
                .accessibilityHidden(true)
        }
    }

    /// "Today" and "This week": side by side while they fit, under one another when the text is large. The words are 24 pt apart
    /// and the first starts on the text column, as drawn; each button reaches `tabReach` beyond its word on both sides, half the
    /// gap, so a short word is still a full-size target ("Today" alone was 42 pt wide, "今天" less).
    private var tabs: some View {
        RowOrColumnLayout(rowSpacing: 0, columnSpacing: 0) {
            ForEach(NotebookHubTab.allCases) { each in
                tabButton(each)
            }
        }
        .padding(.leading, NotebookMetrics.textLeading - Self.tabReach)
        .padding(.trailing, NotebookMetrics.trailingGutter - Self.tabReach)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// How far a tab button reaches beyond its word on either side: half the 24 pt between the two words.
    private static let tabReach: CGFloat = 12

    private func tabButton(_ each: NotebookHubTab) -> some View {
        let selected: Bool = each == tab
        return Button {
            tab = each
        } label: {
            Text(each.title)
                .notebookText(.entrySentence, color: selected ? NotebookColor.ink : NotebookColor.ink2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: NotebookMetrics.minimumHitTarget - 6)
                .overlay(alignment: .bottom) {
                    if selected {
                        Rectangle()
                            .fill(NotebookColor.pen.color)
                            .frame(height: 2.5)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.bottom, 6)
                .padding(.horizontal, Self.tabReach)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(AccessibilityID.Notebook.tab(each.rawValue))
    }

    // MARK: Content

    private func scrolling(at date: Date) -> some View {
        ScrollView {
            content(at: date)
                .padding(.horizontal, NotebookMetrics.pieceInset)
                .padding(.bottom, 72)
                // The paper rises as the sheet arrives, and what is written on it waits for it (`Paper.sheetRise`, `Paper.sheetLead`).
                .sheetPaper()
        }
        .scrollIndicators(.hidden)
    }

    @ViewBuilder
    private func content(at date: Date) -> some View {
        switch tab {
        case .today:
            today(at: date)
        case .week:
            weekLedger
        }
    }

    private func today(at date: Date) -> some View {
        let frame: HomeFrame = homeFrame(date)
        let chrome: SceneChromeState = scene.chrome
        let drawn: SceneSnapshot? = scene.drawnSnapshot(under: chrome)
        // The sky's bar runs to the end of the day's forecast, not the eight hours Home's strip does.
        let rest: WeatherReadout.State = readouts.weather(drawn: drawn, at: frame.readouts.now, stripHours: .infinity) ?? frame.readouts.weather
        let figureWeek: [FigureAgePage.Day] = readouts.figureAgePage(drawn: drawn)?.week ?? []
        return NotebookHubToday(
            entries: frame.layout.entries, showsValues: frame.layout.showsValues, readouts: frame.readouts, sky: rest,
            detail: readouts.todayDetail, figureWeek: figureWeek, family: scene.figureFamily, bodyAgeRevealed: bodyAgeRevealed,
            onRevealBodyAge: { bodyAgeRevealed = true }, onOpen: { entry in detail = HomeDetailRoute(page: entry) }
        )
    }

    @ViewBuilder
    private var weekLedger: some View {
        if let ledger = readouts.notebookWeek {
            let chrome: SceneChromeState = scene.chrome
            let drawn: SceneSnapshot? = scene.drawnSnapshot(under: chrome)
            NotebookHubWeekView(week: ledger, heads: readouts.figureAgePage(drawn: drawn)?.week ?? [], family: scene.figureFamily)
        }
    }
}
