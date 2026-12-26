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

/// Details (the Notebook hub of product v3, "the place where a person's data lives"): a sheet over Home with every reading in one anatomy
/// (Today) and a ledger of the last seven days (Last 7 days). A card opens its reading's page as a sheet over it (it owns that route).
///
/// - **From the scene Home** (`home`; D-UI-30, 26 December 2026) it holds what that picture does not say: the day at its head with Settings
///   beside the close button (Settings rises over it, and goes back to it), the day in one sentence as its title, and "Focus timer" at the end
///   of Today. Its margins are the ones the caller sets (`notebookMargins`).
/// - **From the classic Home** the head is its name with the date in small caps, right of the margin rule.
/// - The paper is the detail sheets' (`NotebookPaper(.sheet)`, laid once as the sheet's background), and the two tabs are text buttons with a
///   pen-blue underline under the chosen one.
/// - The readouts are Home's own (`homeFrame`, each minute), so a card never disagrees with Home's Notes. The week's ledger and its heads
///   are read when its tab is first shown (`HomeReadoutsModel.loadWeek()`, `loadFigureWeek()`; outside review A-33), and again once the hub
///   is open past midnight, on a clock that ticks each minute (A-18: the day was read only when the sheet's body was, so a hub open over
///   midnight kept yesterday).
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
    /// Home's check-in for those pages (`HomeDetailSheet.checkIn`).
    var checkIn: (() -> CheckInOpening)? = nil
    /// What the scene Home hands over with the readings; nil from the classic Home.
    var home: HomeInDetails? = nil
    let onClose: () -> Void

    @State private var showsWidgetOffer = false
    @State private var tab: NotebookHubTab = NotebookHubSheet.startingTab
    @State private var detail: HomeDetailRoute?
    @State private var showsSettings = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.sampleMark) private var sampleMark
    @Environment(\.notebookMargins) private var margins
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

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
            if home != nil {
                DetailsTopRow(openSettings: { showsSettings = true }, close: close)
            } else {
                header
            }
            if !headScrolls { head }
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
            NotebookPaper(.sheet, margins: margins)
                #if DEBUG
                .modifier(DebugSheetLayoutWidth(isPaper: true))
                #endif
        }
        // Hours, clock times and counts stand among the words, as on the pages.
        .environment(\.notebookLiningFigures, true)
        .presentationCornerRadius(NotebookMetrics.sheetCornerRadius)
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
        .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Notebook.sheet))
        .sheet(item: $detail) { route in
            HomeDetailSheet(page: route.page, scene: scene, readouts: readouts, now: now, fixedTime: fixedTime, checkIn: checkIn) {
                detail = nil
            }
        }
        .sheet(isPresented: $showsSettings, onDismiss: home?.settingsClosed) {
            // Settings are the person's own and keep the notebook's margin, whatever day this is and however these pages are laid.
            SettingsScreen(closesTo: Text("home.notebook.title"))
                .marksSample(nil)
                .environment(\.notebookMargins, .column)
                .environment(\.notebookLiningFigures, false)
        }
        // Asked again on the way back from the Home Screen: with the widget placed, the card has done its work.
        .task(id: scenePhase) {
            guard offersWidget, scenePhase == .active else { return }
            showsWidgetOffer = await WidgetOffer.stands()
        }
        // The load's key is read on a clock that ticks each minute, so that a new day reads again while the hub stays open.
        .background {
            TimelineView(.everyMinute) { _ in
                Color.clear
                    .task(id: WeekLoadKey(day: readouts.today.dayNumber, shown: tab == .week)) {
                        guard tab == .week else { return }
                        await readouts.loadFigureWeek()
                        await readouts.loadWeek()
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

    private var close: NotebookCloseAction {
        NotebookCloseAction(identifier: AccessibilityID.Notebook.close, action: onClose)
    }

    /// At the accessibility text sizes the day's sentence and the tabs scroll with the page: kept in their place they would leave it no room.
    private var headScrolls: Bool { home != nil && dynamicTypeSize.isAccessibilitySize }

    /// What stands under the top row: from the scene Home the day in one sentence, and the tabs.
    private var head: some View {
        VStack(alignment: .leading, spacing: 0) {
            if home != nil {
                TimelineView(.everyMinute) { context in
                    if let words = homeFrame(max(AppClock.shown(context.date), now())).dayWords(locale, calendar: calendar) {
                        PageHeadline(sentence: words, identifier: AccessibilityID.Notebook.headline)
                            .privacySensitive()
                            .padding(.leading, margins.textLeading)
                            .padding(.trailing, margins.textTrailing)
                            .padding(.top, -4)
                            .padding(.bottom, 4)
                    }
                }
            }
            tabs
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// From the classic Home: the title with the date, and the close button.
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
            NotebookCloseButton(close: close)
                .padding(.trailing, 8)
        }
        .padding(.top, 28)
        .modifier(NotebookSheetGrabber())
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
        .padding(.leading, margins.textLeading - Self.tabReach)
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
                VStack(alignment: .leading, spacing: 0) {
                    if headScrolls { head }
                    content(at: date)
                        .padding(.trailing, margins.pieceTrailing)
                }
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

    /// Today's cards stand where the cards on the pages do; the week's ledger needs the sheet's width.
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
                focusTimer(at: date)
            }
            .padding(.leading, margins.pieceLeading)
        case .week:
            weekLedger
                .padding(.leading, margins.pieceTrailing)
        }
    }

    /// The start of a session, where Home says that one can begin.
    @ViewBuilder
    private func focusTimer(at date: Date) -> some View {
        if let home {
            let layout: HomeLayout.Layout = home.layout(date)
            if layout.primary == .startFocus {
                FocusTimerRow(minutes: layout.focusMinutes) {
                    onClose()
                    home.startFocus()
                }
            }
        }
    }

    private func today(at date: Date) -> some View {
        let frame: HomeFrame = homeFrame(date)
        return NotebookHubToday(
            entries: frame.layout.cards, showsValues: frame.layout.showsValues, readouts: frame.readouts, family: scene.figureFamily,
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
