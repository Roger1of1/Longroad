import AppPresentation
import SceneEngine
import SwiftUI

/// The two tabs of the Notebook hub: "Today" and "Last 7 days" (a rolling seven days, so not "This week": Roger, 21 November
/// 2026, outside review A-19; the case keeps its name).
enum NotebookHubTab: String, CaseIterable, Identifiable {
    case today
    case week

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .today: "home.notebook.tab.today"
        case .week: "home.notebook.tab.week \(NotebookWeek.dayCount)"
        }
    }
}

/// The Notebook hub (product v3, "the place where a person's data lives"): a sheet over Home with every reading in one anatomy
/// (Today) and a ledger of the last seven days (Last 7 days). Additive: Home's Notes and the detail pages stay as they are, and a card opens
/// its reading's detail page as a sheet over the hub (the hub owns that route).
///
/// - The paper is the detail sheets' (`NotebookPaper(.sheet)`, laid once as the sheet's background), the title and the date in
///   small caps sit right of the margin rule, and the two tabs are text buttons with a pen-blue underline under the chosen one.
/// - The readouts are Home's own (`homeFrame`, each minute), so a card never disagrees with Home's Notes; the rest of the day's
///   weather is read for the sky's bar (Home's strip is eight hours). The figure's last seven days are read when the hub opens
///   (`HomeReadoutsModel.loadFigureWeek()`, for Today's card), the week's ledger when its tab is first shown
///   (`HomeReadoutsModel.loadWeek()`, outside review A-33); both again once the hub is open past midnight, on a clock that ticks
///   each minute (A-18: the day was read only when the sheet's body was, so a hub open over midnight kept yesterday).
/// - Each tab has its own scroll position: switching starts the other at its top (A-37).
struct NotebookHubSheet: View {
    let scene: SceneScreenModel
    let readouts: HomeReadoutsModel
    let now: @Sendable () -> Date
    /// The person's own picture is there, so the foot of Today may say how to put it on the Home Screen (`WidgetOfferCard`). Never over a
    /// sample day.
    var offersWidget: Bool = false
    /// Home's frame at a moment (layout, readouts): the hub shows the same readouts Home's Notes does.
    let homeFrame: (Date) -> HomeFrame
    /// The moment the pages opened from here stand at instead of the clock's (a sample day: `HomeDetailSheet.fixedTime`); nil on Home.
    var fixedTime: Date? = nil
    let onClose: () -> Void

    @State private var showsWidgetOffer = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab: NotebookHubTab = NotebookHubSheet.startingTab
    @State private var detail: HomeDetailRoute?
    @Environment(\.sampleMark) private var sampleMark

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
        #if DEBUG
        // `-DVLayoutWidth 320`: the hub laid out as a 320-pt layout lays it out (`DebugSheetLayoutWidth`; the UI tests).
        .modifier(DebugSheetLayoutWidth())
        #endif
        // The paper is laid once, as the detail sheets' is (a second layer would double the grid).
        .presentationBackground {
            NotebookPaper(.sheet, pattern: .grid(offset: 0), showsMarginRule: true)
                #if DEBUG
                .modifier(DebugSheetLayoutWidth(isPaper: true))
                #endif
        }
        .presentationCornerRadius(NotebookMetrics.sheetCornerRadius)
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
        .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Notebook.sheet))
        .sheet(item: $detail) { route in
            HomeDetailSheet(page: route.page, scene: scene, readouts: readouts, now: now, fixedTime: fixedTime) {
                detail = nil
            }
        }
        // Asked again on the way back from the Home Screen: with the widget placed, the card has done its work.
        .task(id: scenePhase) {
            guard offersWidget, scenePhase == .active else { return }
            showsWidgetOffer = await WidgetOffer.stands()
        }
        // The loads' keys are read on a clock that ticks each minute, so that a new day reads again while the hub stays open.
        .background {
            TimelineView(.everyMinute) { _ in
                let day: Int = readouts.today.dayNumber
                Color.clear
                    .task(id: day) {
                        await readouts.loadFigureWeek()
                    }
                    .task(id: WeekLoadKey(day: day, shown: tab == .week)) {
                        if tab == .week { await readouts.loadWeek() }
                    }
                    .accessibilityHidden(true)
            }
        }
    }

    /// What the ledger was read for: the day, while the week's tab is shown (switching back to it on the same day reads it again,
    /// cheaply, so that today's steps are current).
    private struct WeekLoadKey: Equatable {
        let day: Int
        let shown: Bool
    }

    // MARK: Header and tabs

    /// The title with the date, and the close button (the detail sheets' top row: a pencil grabber over it).
    private var header: some View {
        HStack(alignment: .center, spacing: 0) {
            LabelStampLayout(alignment: .firstTextBaseline, gap: 12) {
                Text("home.notebook.title")
                    .notebookText(.pageTitle)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let sampleMark {
                    headerStamp(Text(sampleMark.key))
                        .accessibilityIdentifier(AccessibilityID.Sample.detailsStamp)
                } else {
                    TimelineView(.everyMinute) { context in
                        headerStamp(Text(AppClock.shown(context.date), format: .dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                    }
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

    /// What stands beside the title: today's date, or that this is a sample day.
    private func headerStamp(_ text: Text) -> some View {
        text
            .notebookText(.headerLabel)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// "Today" and "Last 7 days": side by side while they fit, under one another when the text is large. The words are 24 pt apart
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

    /// The scroll view's top, where a tab starts.
    private static let scrollTop: String = "notebook.hub.top"

    private func scrolling(at date: Date) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                content(at: date)
                    .padding(.horizontal, NotebookMetrics.pieceInset)
                    .padding(.bottom, 72)
                    // The paper rises as the sheet arrives, and what is written on it waits for it (`Paper.sheetRise`, `Paper.sheetLead`).
                    .sheetPaper()
                    .id(Self.scrollTop)
            }
            .scrollIndicators(.hidden)
            // A tab starts at its top: "Last 7 days" never opens half-way down because "Today" was (the paper does not rise again).
            .onChange(of: tab) {
                proxy.scrollTo(Self.scrollTop, anchor: .top)
            }
        }
    }

    @ViewBuilder
    private func content(at date: Date) -> some View {
        switch tab {
        case .today:
            VStack(alignment: .leading, spacing: NotebookMetrics.pieceSpacing) {
                today(at: date)
                if showsWidgetOffer {
                    WidgetOfferCard {
                        WidgetOffer.isClosed = true
                        showsWidgetOffer = false
                    }
                }
            }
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
            detail: readouts.todayDetail, figureWeek: figureWeek, family: scene.figureFamily,
            onOpen: { entry in detail = HomeDetailRoute(page: entry) }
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
