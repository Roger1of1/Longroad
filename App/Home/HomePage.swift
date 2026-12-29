import AppCore
import AppPresentation
import FocusSession
import SceneEngine
import SceneRendering
import SwiftUI

/// 首页此刻画什么（`SceneScreenContent` builds it at each moment of Home's text schedule, `HomeTextSchedule`，交给版面）：
/// 哪几条读数、出不出数、会话条目、哪颗主按钮（`HomeLayout`，纯函数）与会话条目本身（`FocusPanelState`）, the verdict line (`HomeVerdictLine`, nil when Home draws none),
/// the summary line under it (`HomeSummary`) and whether Home offers "See an example" (`ExampleEntry`: on the verdict's card, or
/// under the lock card).
struct HomeFrame {
    let layout: HomeLayout.Layout
    let panel: FocusPanelState?
    let readouts: HomeReadouts
    let summary: HomeSummary
    let verdict: HomeVerdictLine?
    /// The day in one sentence, whatever Home says at the moment: Details' title, and a sample day's headline (`dayWords`).
    let dayLine: DayLine?
    let offersExample: Bool
    /// The session entry shows focus's first-use lines (U-10, `SceneScreenModel.showsFocusFirstUse`).
    let focusFirstUse: Bool
    /// "Remind me then" stands beside the session's next walk (`SceneScreenModel.offersWalkReminder`).
    let offersWalkReminder: Bool

    /// The frame at `date` from Home's two models (`SceneScreenContent`, and `ExampleHomeScreen` on sample data). `chrome` is the
    /// scene model's, resolved once by the caller for the whole frame; `access` and `panel` are the caller's (Home knows DEBUG's
    /// sample sessions and lock, the example has neither).
    @MainActor
    static func make(
        scene: SceneScreenModel, readouts: HomeReadoutsModel, chrome: SceneChromeState, access: HomeLayout.Access,
        panel: FocusPanelState?, calendar: Calendar, at date: Date, offersExample: Bool
    ) -> HomeFrame {
        let layout: HomeLayout.Layout = Self.layout(scene: scene, readouts: readouts, access: access, panel: panel)
        let values: HomeReadouts = HomeReadouts.make(
            scene: scene, chrome: chrome, readouts: readouts, calendar: calendar, at: date, slopeSeries: nil
        )
        let summary: HomeSummary = HomeSummary.make(
            access: access, isLoaded: values.isLoaded, slope: values.slope, weather: values.weather, road: values.road,
            entries: layout.entries, figureAge: values.figureAge
        )
        let dayLine: DayLine? = DayLine.make(
            sentence: scene.daySentence(at: date, under: chrome), parts: values.isLoaded ? layout.parts : [], person: values.figureAge,
            sky: values.weather
        )
        return HomeFrame(
            layout: layout, panel: panel, readouts: values, summary: summary, verdict: scene.verdictLine(under: chrome),
            dayLine: dayLine, offersExample: offersExample, focusFirstUse: scene.showsFocusFirstUse(panel),
            offersWalkReminder: scene.offersWalkReminder(panel)
        )
    }

    /// The layout alone (the footer, on Home's text schedule, reads only this).
    @MainActor
    static func layout(
        scene: SceneScreenModel, readouts: HomeReadoutsModel, access: HomeLayout.Access, panel: FocusPanelState?
    ) -> HomeLayout.Layout {
        HomeLayout.layout(
            access: access, stage: stage(of: panel), bodyAgeOptOut: readouts.bodyAgeOptOut, hidesAgeLine: readouts.hidesAgeLine,
            focusMinutes: scene.focusMinutes
        )
    }

    /// The session's stage on Home (no panel: idle).
    static func stage(of panel: FocusPanelState?) -> HomeLayout.SessionStage {
        switch panel?.progress.stage {
        case .reading?: .reading
        case .walking?: .walking
        case .exercising?: .exercising
        case nil: .idle
        }
    }
}

#if DEBUG
/// The classic Home, DEBUG's alone since 28 December 2026 (D-UI-34): the UI suite's default until U-1 step 3 turns it to the scene Home
/// and this page goes (docs/handoffs/2026-11-24-ui-plan.md). No build a person gets compiles it.
///
/// 首页（D-UI-8、D-UI-9；样稿 field-notebook 的 Home）：页眉（设置 + 日期）、画、今天一行（首跑带回填细线）、会话条目（专注时）；
/// 页脚是专注按钮（"Focus 40 min" /「End focus」）与「How do you feel?」。整页可滚动，页脚不动。判定都在模型与纯函数里，这里只排版与接线。
///
/// Two layers since D-UI-14 (26 October 2026; mocks A2 and D; Roger: "on Home I don't want too much information at once; tapping
/// should reveal more"): the public Home shows the picture, the date, the one-sentence verdict, one summary line in words
/// (`HomeSummaryLine`) and the two actions, in upright Alegreya Sans. A pen-blue "Notes ›" under the summary unfolds the four
/// readout entries in place (`HomeEntries`: slope, weather, today's road, body age), the notebook layer; tapping an entry opens
/// its detail sheet as before. The section starts closed and closes again when the app goes to the background
/// (`SceneScreenContent`). During a focus session the session entry sits under the summary, above "Notes".
struct HomePage: View {
    let model: SceneScreenModel
    /// 此刻首页画什么（按 `context.date` 算，`SceneScreenContent.homeFrame(at:)`）。
    let homeFrame: (Date) -> HomeFrame
    /// The footer's part of it alone (`SceneScreenContent.homeLayout(at:)`).
    let homeLayout: (Date) -> HomeLayout.Layout
    /// The Notes section is open.
    let notesExpanded: Bool
    let mentionsWhoop: Bool
    let noted: NotedSegment?
    let actions: HomeActions
    /// The Notes rows of this opening have been told to arrive (`HomeNotesUnfold`); true: they are simply there (the example).
    var notesRowsArrived: Bool = true
    /// The example's marker and way out in place of Settings and Home's actions (`ExampleHomeScreen`); nil on the person's own
    /// Home.
    var example: HomeExampleChrome? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The cold-launch opening (docs/specs/notebook-motion.md, "The opening"): begun when Home's first data is read or after
    /// `Opening.longestWait`. Played once per run of the app (each part remembers it), and never for the example.
    @State private var opening = HomeOpening()

    /// What the opening's parts are handed: nil for the example's Home, which is simply there.
    private var openingForParts: HomeOpening? {
        example == nil ? opening : nil
    }

    var body: some View {
        ScrollViewReader { proxy in
            page
                .onChange(of: notesExpanded) { _, isOpen in
                    if isOpen { scroll(proxy, to: Self.verdictAnchor, anchor: .top) }
                }
                .onChange(of: sessionScrollRequests) {
                    scroll(proxy, to: Self.sessionAnchor, anchor: .bottom)
                }
                .task {
                    // Never held up by a slow store: the opening starts at the latest after `Opening.longestWait`.
                    try? await Task.sleep(for: .seconds(NotebookMotion.Opening.longestWait))
                    opening.begin()
                }
                .onAppear {
                    // Home can appear with Notes already open (the DEBUG `homeMore` screen opens it while Home is still
                    // being set up), when `onChange` does not fire.
                    if notesExpanded { scroll(proxy, to: Self.verdictAnchor, anchor: .top) }
                }
        }
    }

    /// Counts the times the session entry came up or changed its stretch (`HomeBody.onSessionShown`); each one scrolls the
    /// entry into view.
    @State private var sessionScrollRequests: Int = 0

    /// Opening Notes scrolls the verdict's piece to the top (mock D), so the summary, the toggle and the entries it unfolded are
    /// on screen above the footer rather than under it.
    fileprivate static let verdictAnchor: String = "home.verdict"

    /// When the session entry comes up (a session starts, or Home opens on one) and when its stretch changes (reading to the walk
    /// break and back), the page scrolls the entry's foot just above the footer (3 November 2026). Under the 428-pt picture and
    /// the verdict, the entry's timer shape sat below the fold on a 6.1-6.3" iPhone, with no scroll indicator to say so (Mac
    /// round of 2 November 2026, `focus_en`, `segmentRating_en`). The page scrolls only as far as the entry needs, the order and
    /// sizes unchanged, as opening Notes does; where everything fits, nothing moves.
    fileprivate static let sessionAnchor: String = "home.session"

    /// Scrolls once what it brings up is laid out: in the update that inserts it the page is not yet tall enough (Mac close-out
    /// of 26 October 2026: the Notes shot still showed the picture and the entries under the footer).
    private func scroll(_ proxy: ScrollViewProxy, to anchorID: String, anchor: UnitPoint) {
        let animation: Animation? = reduceMotion ? nil : .easeOut(duration: 0.35)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(150))
            withAnimation(animation) {
                proxy.scrollTo(anchorID, anchor: anchor)
            }
        }
    }

    /// The page scrolls above its footer, which stays put below it with no paper of its own (`PageFooter`): the pad's grid, margin
    /// rule and grain run on unbroken behind the actions strip, and nothing scrolls behind it.
    private var page: some View {
        VStack(spacing: 0) {
            scroll
            if let example {
                ExampleHomeFooter(chrome: example)
            } else {
                HomeTextTimeline(model: model, restarts: false) { date in
                    HomeFooter(layout: homeLayout(date), actions: actions, opening: openingForParts)
                }
            }
        }
    }

    private var scroll: some View {
        let landing: NotificationLanding? = model.landing
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let example {
                    ExampleHomeHeader(time: example.time)
                } else {
                    HomeHeader(onSettings: actions.openSettings, onNotebook: actions.openNotebook)
                }
                if let landing {
                    NotificationLandingCard(
                        landing: landing,
                        onFeedback: { notificationID, useful in
                            Task { await model.landingFeedback(useful: useful, for: notificationID) }
                        },
                        onDismiss: { model.dismissLanding() },
                        onCheckIn: actions.checkIn
                    )
                    // Each notification its own card: an answer given on one is never shown, or sent, as the next one's.
                    .id(landing.notificationID)
                    .padding(.horizontal, NotebookMetrics.trailingGutter)
                    .padding(.bottom, 12)
                    .transition(.opacity)
                }
                HomePicture(model: model, fixedTime: example?.time)
                    .openingPart(.picture, of: openingForParts)
                    .padding(.horizontal, HomePicture.horizontalInset)
                // The verdict on its paper piece 12 pt under the picture, then the Notes entries (D-UI-14 mock A2, D-UI-15).
                entriesTimeline
            }
            .padding(.bottom, 24)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: landing)
        }
        .scrollIndicators(.hidden)
        .homeScrollClipped()
    }

    /// 会话条目与读数条目的时刻表：与画同一张（`SceneSchedule`：快照的转换时刻 ∪ 每分钟），换天气的那一刻天气条目与画一起换，
    /// 不按自己的一分钟晚到最多一分钟; in a session with the session's boundaries too (`HomeTextSchedule`), while the entry's
    /// timer shape and progress word tick every second by themselves (`SessionEntry`). 身份同画（`SceneScheduleIdentity`: its
    /// moments and the session, so a refresh keeps the section, and VoiceOver's focus in it).
    /// The verdict line is read on the same schedule (the evening subtitle at 20:00 and the trial's last day land on scheduled
    /// moments), so the verdict's piece and what is on it change together.
    private var entriesTimeline: some View {
        HomeTextTimeline(model: model) { date in
            homeBody(at: date)
        }
    }

    private func homeBody(at date: Date) -> HomeBody {
        HomeBody(
            state: homeFrame(date), notesExpanded: notesExpanded, notesRowsArrived: notesRowsArrived, mentionsWhoop: mentionsWhoop,
            noted: noted, actions: actions, opening: openingForParts, onDataRead: { opening.begin() },
            onSessionShown: { sessionScrollRequests += 1 }
        )
    }
}
#endif

/// 首页上的动作（由 `SceneScreenContent` 接到模型与弹层）。
struct HomeActions {
    let openSettings: () -> Void
    let openSetup: () -> Void
    let openTrialPaywall: () -> Void
    let startFocus: () -> Void
    let endFocus: () -> Void
    let checkIn: () -> Void
    /// Opens or closes the Notes section (D-UI-14).
    let toggleNotes: () -> Void
    let openDetail: (HomeLayout.Entry) -> Void
    /// 分段自评：交回画这一条时的读段与这一段走动（「Noted …」那一行按它认）。
    let rateSegment: (SegmentRatingPrompt, SelfRating, ClosedRange<Date>) -> Void
    /// Opens "See an example" (`HomeFrame.offersExample`).
    let seeExample: () -> Void
    /// The Notes rows have appeared on the page: they may arrive (`HomeNotesUnfold.rowsAppeared`).
    var notesRowsAppeared: () -> Void = {}
    /// Opens the Notebook hub (every reading in one anatomy, and the week's ledger).
    var openNotebook: () -> Void = {}
    /// "Remind me then" (`HomeFrame.offersWalkReminder`): asks for notifications, and has the session's walks announced.
    var remindOfWalks: () -> Void = {}
}

/// 首页的画（规格 10.6；裁定 R-P6-6 的美术接缝不变）：`TimelineView(SceneSchedule(snapshot:))` 只在快照的转换时刻与每分钟取一次
/// 语义参数，交 `SceneView(parameters:context: .appScreen(focusTimer:focusEnd:layoutInsets:sketchesOnPage:))`；肢体动画由渲染器自己驱动
/// (`focusEnd`: the session's end, kept through its 15-minute retention, so the figure stretches after a focus session).
/// The schedule's identity (`SceneScheduleIdentity`) changes with its moments and the session, not with every snapshot a refresh
/// writes: a refresh redraws the picture in place and its figure's clock goes on. 画上没有手势（A1：开始专注只在页脚的按钮）；标识
/// `scene.canvas`.
///
/// Painted on the page (D-UI-14, variant P1; Roger, 26 October 2026: "第一种可以"): no tape and no frame. The watercolor ends in
/// a ragged wash edge with a slightly darker wet rim. Since D-UI-15 v3 (27 October 2026) the painting is sunk into the pad along
/// its own wash edge, with no rectangular well and no frame (`WashFrame` with Home's masks, `WashMasks.home`).
/// - Frame: the page's width less 8 pt on either side (`horizontalInset`), at 386 : 428, the mock's frame on a 402-pt screen.
///   The scene is laid out inside it, 22 pt from the top and 16 pt from the other sides of that frame (`WashMasks.sceneInsets`),
///   so the edge only ever cuts wash and the ends of the ground line; the sky and the hill fill the whole frame.
/// - A full sketch is drawn on the pad (28 October 2026). With nothing painted (no settlement yet, no sleep record, entitlement
///   locked: `SceneParameters.paintsWash` false; spec 10.6 "an unfinished sketch, never yesterday's picture"), there is no wash
///   to sink into the pad, so there is no rim and no recess: the pencil figure and the dashed ground sit on the page itself, with
///   its grid and margin rule, like the first lines of a drawing before the paint (`sketchesOnPage` leaves the blank sky clear).
///   The recess around a blank sheet read as an empty slot waiting to be filled. A painting with a sketched figure (calibration,
///   low watch wear) or a blank sky over a painted hill keeps the recess: something in it is painted.
/// - Widgets and the Lock Screen keep their own full-bleed pictures.
/// - Lit by the local time of the moment it stands at (D-UI-17, Roger, 9 November 2026: "按真实时间"): the day's painting by day,
///   a dusk and a night as it gets dark, in both appearances; the schedule's minute takes the light on.
struct HomePicture: View {
    let model: SceneScreenModel
    /// The moment the picture stands at, instead of the schedule's (the example, which is one moment of a day; only the figure's
    /// own animation moves). Nil on Home.
    var fixedTime: Date? = nil

    /// The space either side of the picture's frame (the frame is the page's width less twice this).
    static let horizontalInset: CGFloat = 8

    /// The body drawn at `date` (`HomeFigure.body`; the example keeps the reference, its snapshot has no age, and takes no preview).
    private func figureBody(for parameters: SceneParameters, at date: Date) -> SceneFigureBody? {
        HomeFigure.body(model: model, parameters: parameters, at: date, previews: fixedTime == nil)
    }

    /// The chrome is resolved once per scheduled moment, for both the drawn snapshot and the parameters.
    var body: some View {
        let drawn: SceneSnapshot? = model.drawnSnapshot
        TimelineView(SceneSchedule(snapshot: drawn)) { context in
            let date: Date = fixedTime ?? AppClock.shown(context.date)
            let chrome: SceneChromeState = model.chrome
            let parameters: SceneParameters = model.parameters(at: date, under: chrome)
            let focusTimer: SceneFocusTimer? = model.drawnSnapshot(under: chrome).flatMap {
                SceneFocusTimer.current(in: $0, at: date)
            }
            WashFrame(masks: .home, isPainted: parameters.paintsWash) {
                SceneView(
                    parameters: parameters,
                    context: .appScreen(
                        focusTimer: focusTimer, focusEnd: model.session?.end, layoutInsets: WashMasks.home.sceneInsets,
                        sketchesOnPage: true, daylight: SceneDaylight(at: date, calendar: .autoupdatingCurrent)
                    )
                )
            }
            // The day's body (the daily age's phase 2): the drawn age in the person's figure family (`DrawnFigure`).
            .environment(\.sceneFigureBody, figureBody(for: parameters, at: date))
        }
        // The figure's refresh and DEBUG's launch arguments for it, as the scene Home's picture has them (`HomeFigure.Wiring`).
        .modifier(HomeFigure.Wiring())
        .id(model.sceneScheduleIdentity(drawn: drawn))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Scene.canvas)
    }
}

#if DEBUG
/// The verdict, the summary line, the session entry while focusing, and the Notes toggle with the readout entries under it while
/// it is open (D-UI-14). 首页读数还没读过一次时各条按「还没有」画（之前的值是半截的：首跑与「昨晚还没进来」都不是真话）;
/// the summary line is not drawn until then (`HomeSummary`).
///
/// On the aged pad (D-UI-15 v3, 27 October 2026): the verdict with "Today" in its left column, the summary, the session entry and
/// the toggle share one card (seed 1), 12 pt under the picture's frame; each open Notes entry is a card of its own under it
/// (`HomeEntries`). All of Home's cards run between the same edges, 16 pt inside the screen's (`NotebookMetrics.pieceInset`),
/// with the same gaps; the text keeps the 72-pt column and ends 16 pt inside the card. No card is drawn when there is nothing
/// to put on it (entitlement pending).
private struct HomeBody: View {
    let state: HomeFrame
    let notesExpanded: Bool
    let notesRowsArrived: Bool
    let mentionsWhoop: Bool
    let noted: NotedSegment?
    let actions: HomeActions
    /// Home's opening, or nil (the example).
    let opening: HomeOpening?
    /// Home's first data has been read: the opening may begin.
    let onDataRead: () -> Void
    /// The session entry came up or changed its stretch (Home scrolls it into view, `HomePage.sessionAnchor`).
    let onSessionShown: () -> Void

    @Environment(\.notebookMotion) private var motion

    /// VoiceOver moves to the first entry when the toggle opens the section (the toggle's value says it is open).
    @AccessibilityFocusState private var firstEntryFocused: Bool

    /// The verdict's card.
    private static let pieceSeed: Int = 1

    private var showsSummary: Bool { state.layout.showsSummary && !state.summary.isEmpty }
    private var sessionPanel: FocusPanelState? { state.layout.showsSessionEntry ? state.panel : nil }
    private var hasVerdictBlock: Bool {
        state.verdict != nil || state.offersExample || showsSummary || sessionPanel != nil || state.layout.showsNotes
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if hasVerdictBlock {
                verdictBlock
                    .padding(.top, NotebookMetrics.pieceSpacing)
            }
            if state.layout.showsNotes, notesExpanded {
                HomeEntries(
                    entries: state.layout.entries, showsValues: state.layout.showsValues && state.readouts.isLoaded,
                    readouts: state.readouts, onOpen: actions.openDetail, firstEntryFocus: $firstEntryFocused,
                    rowsArrived: notesRowsArrived, onRowsAppeared: actions.notesRowsAppeared
                )
                .padding(.top, NotebookMetrics.pieceSpacing)
                .transition(notesTransition)
            }
        }
        .onChange(of: state.readouts.isLoaded, initial: true) { _, isLoaded in
            if isLoaded { onDataRead() }
        }
    }

    /// The Notes section folds away by fading out; it unfolds row by row (`paperRow`), so in full motion it has no fade of its own
    /// on the way in.
    private var notesTransition: AnyTransition {
        motion == .full ? .asymmetric(insertion: .identity, removal: .opacity) : .opacity
    }

    /// The verdict's card and what is on it (15 pt of card above the verdict, 4 under the toggle). Until the first settled picture
    /// "See an example ›" follows the verdict, which then says there is nothing to see yet (`ExampleEntry`): the answer comes
    /// right after the sentence, high enough on the card to be on screen without scrolling.
    private var verdictBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let verdict = state.verdict {
                TodayLine(state: verdict.state, label: verdict.label, backfillFill: verdict.backfillFill, onSetup: actions.openSetup,
                          onTrialEndingSoon: actions.openTrialPaywall, firstPictureDay: verdict.firstPictureDay)
            }
            if state.offersExample {
                ExampleLink(identifier: AccessibilityID.Scene.exampleLink, action: actions.seeExample)
                    .padding(.leading, NotebookMetrics.textLeading - 6)
                    .padding(.top, 4)
            }
            if showsSummary {
                // 10 pt under the verdict or the example link; first on the card (no verdict line drawn), it keeps only the
                // card's own 15 pt, as the verdict does, so the card does not open on an empty band (Roger's iPhone, 9 November 2026).
                HomeSummaryLine(summary: state.summary)
                    .padding(.top, state.verdict == nil && !state.offersExample ? 0 : 10)
                    .openingPart(.summary, of: opening)
            }
            if let panel = sessionPanel {
                SessionEntry(
                    panel: panel, now: state.readouts.now, mentionsWhoop: mentionsWhoop, noted: noted, firstUse: state.focusFirstUse,
                    onRemind: state.offersWalkReminder ? actions.remindOfWalks : nil,
                    onRateSegment: { prompt, rating in actions.rateSegment(prompt, rating, panel.progress.interval) }
                )
                .padding(.top, 6)
                .id(HomePage.sessionAnchor)
                .onAppear(perform: onSessionShown)
                .onChange(of: HomeFrame.stage(of: panel)) { onSessionShown() }
            }
            if state.layout.showsNotes {
                HomeNotesToggle(isExpanded: notesExpanded, action: toggleNotes)
                    .padding(.leading, NotebookMetrics.textLeading - 6)
                    .padding(.top, 4)
            }
        }
        .padding(.top, 15)
        .padding(.bottom, 4)
        .padding(.trailing, NotebookMetrics.pieceTextTrailing - NotebookMetrics.trailingGutter)
        .frame(maxWidth: .infinity, alignment: .leading)
        .notebookPiece(seed: Self.pieceSeed, outset: NotebookMetrics.homePieceOutset)
        .openingPart(.verdict, of: opening)
        .id(HomePage.verdictAnchor)
    }

    /// Opening moves VoiceOver to the first entry once the rows exist: set in the same update that inserts them, the focus has
    /// no view to land on, and VoiceOver puts it back on the button it just activated. So the focus is set a moment later.
    private func toggleNotes() {
        let opens: Bool = !notesExpanded
        actions.toggleNotes()
        guard opens else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(Self.focusDelayMilliseconds))
            firstEntryFocused = true
        }
    }

    /// How long after opening the focus moves (after the rows' fade-in has started and VoiceOver has handled the activation).
    private static var focusDelayMilliseconds: Int { 350 }
}
#endif

/// 页脚的动作行（样稿 `.actions`）：专注按钮（"Focus 40 min" /「End focus」，同一个位置、同一个视图，A1）与「How do you feel?」（`scene.checkInLink`）。
/// 两样都没有时（权益未判定、锁定且不在会话中）不画。容器标识 `scene.bottomLinks`。
///
/// D-UI-14 (mock A2): the row spans the picture's width, 16 pt from either edge, the button at the left and "How do you feel?" at
/// the right (in the 314-pt text column the two do not fit side by side). One set of buttons in `RowOrColumnLayout`, stacked
/// when the line is too narrow (larger text, longer languages), instead of the `ViewThatFits` copies the audit flags (as on the
/// lock card and the onboarding pages).
///
/// D-UI-15 v3 (27 October 2026): the two actions share one card, the strip (seed 4), between the same edges as Home's other
/// cards and 8 pt beyond the buttons on every side; Start focus is a pen outline on it (mock S1) with concentric corners. The
/// strip grows with the buttons, stacked or side by side. The classic Home's alone since 26 December 2026: on the scene Home a session
/// starts from Details, and "How do you feel?" is a mark on the ground (D-UI-30, `SceneHomeOverlay`).
struct HomeFooter: View {
    let layout: HomeLayout.Layout
    let actions: HomeActions
    /// Home's opening, or nil: the strip arrives with the first action, the check-in link with the second.
    var opening: HomeOpening? = nil

    var body: some View {
        if layout.primary != nil || layout.showsCheckIn {
            HomeActionStrip(identifier: AccessibilityID.Scene.bottomLinks) { buttons }
                .openingPart(.firstAction, of: opening)
        }
    }

    @ViewBuilder
    private var buttons: some View {
        if let primary = layout.primary {
            FocusToggleButton(
                isSessionActive: primary == .endFocus, minutes: layout.focusMinutes, onStart: actions.startFocus, onEnd: actions.endFocus
            )
        }
        if layout.showsCheckIn {
            Button(action: actions.checkIn) {
                Label {
                    Text("scene.link.checkIn")
                } icon: {
                    MarkImage(.checkIn)
                }
            }
            .buttonStyle(.notebookSecondary)
            .accessibilityIdentifier(AccessibilityID.Scene.checkInLink)
            .openingPart(.secondAction, of: opening)
        }
    }
}

/// Home's actions strip (D-UI-15 v3): one card (seed 4) at the foot of the page, between the edges of Home's other cards and 8 pt
/// beyond the buttons on every side, the buttons side by side and spread, or stacked when the line is too narrow
/// (`RowOrColumnLayout`). It grows with the buttons. A container with the caller's identifier (`scene.bottomLinks` on Home,
/// `example.actions` in the example). `top`: a row over the buttons on the same card (`SceneFootRow`: a focus session's on the scene Home,
/// the days to try in "How it works"); none on every other page.
struct HomeActionStrip<Top: View, Buttons: View>: View {
    let identifier: String
    let top: Top
    let buttons: Buttons

    init(identifier: String, @ViewBuilder top: () -> Top, @ViewBuilder buttons: () -> Buttons) {
        self.identifier = identifier
        self.top = top()
        self.buttons = buttons()
    }

    /// The actions strip's card.
    private static var stripSeed: Int { 4 }
    /// The strip around the buttons, 8 pt on every side.
    private static var stripOutset: EdgeInsets {
        EdgeInsets(
            top: NotebookMetrics.actionStripPadding, leading: NotebookMetrics.actionStripPadding,
            bottom: NotebookMetrics.actionStripPadding, trailing: NotebookMetrics.actionStripPadding
        )
    }

    var body: some View {
        PageFooter(leading: NotebookMetrics.actionStripContentInset, trailing: NotebookMetrics.actionStripContentInset) {
            VStack(spacing: 0) {
                top
                RowOrColumnLayout(rowSpacing: 4, columnSpacing: 4, distribution: .spread) {
                    buttons
                }
                .frame(maxWidth: .infinity, minHeight: NotebookMetrics.buttonHeight, alignment: .leading)
            }
            .notebookPiece(seed: Self.stripSeed, outset: Self.stripOutset)
            .padding(.vertical, NotebookMetrics.actionStripPadding)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }
}

extension HomeActionStrip where Top == EmptyView {
    /// The buttons alone.
    init(identifier: String, @ViewBuilder buttons: () -> Buttons) {
        self.init(identifier: identifier, top: { EmptyView() }, buttons: buttons)
    }
}

/// 锁定首页（D-UI-10 第 11 条，A6；R-P5-B6）：线稿 + 整幅画是一个按钮「What's included in Longroad」（开付费墙）+ 锁定卡；
/// 没有读数与今天一行。进行中的专注照常显示会话条目与「End focus」（R-P6-9）。
struct LockedHomePage: View {
    let model: SceneScreenModel
    let reason: LockReason
    let homeFrame: (Date) -> HomeFrame
    /// The footer's part of it alone (`SceneScreenContent.homeLayout(at:)`).
    let homeLayout: (Date) -> HomeLayout.Layout
    let mentionsWhoop: Bool
    let noted: NotedSegment?
    let actions: HomeActions
    let restore: () -> Void
    /// 点画（整幅画是一个按钮「What's included in Longroad」）开付费墙（入口 `.sceneTap`）。
    let openPaywallFromScene: () -> Void
    /// 锁定卡的主按钮开付费墙（入口 `.locked`；解锁先开付费墙，A6、R-P6-8）。
    let openPaywallFromCard: () -> Void
    /// 锁定卡的「What's included」开付费墙并滚到包含哪些功能那一张表（入口 `.lockedIncluded`）。
    let openIncludedFromCard: () -> Void

    var body: some View {
        // The footer below the scroll view, as on the classic Home (`HomePage.page`).
        VStack(spacing: 0) {
            scroll
            HomeTextTimeline(model: model, restarts: false) { date in
                HomeFooter(layout: homeLayout(date), actions: actions)
            }
        }
    }

    private var scroll: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HomeHeader(onSettings: actions.openSettings)
                Button(action: openPaywallFromScene) {
                    HomePicture(model: model)
                        .accessibilityHidden(true)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("locked.scene"))
                .accessibilityIdentifier(AccessibilityID.Scene.canvas)
                .padding(.horizontal, HomePicture.horizontalInset)
                // One frame per scheduled moment for the session card and the example link (UI review U5, 8 November 2026).
                HomeTextTimeline(model: model) { date in
                    lockedBody(state: homeFrame(date))
                }
            }
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .homeScrollClipped()
    }

    /// The session card (during a session), the lock card and, for a Home that never had a picture, the example link.
    private func lockedBody(state: HomeFrame) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            LockedSession(state: state, mentionsWhoop: mentionsWhoop, noted: noted, actions: actions)
            LockCard(
                reason: reason, since: model.lockedSince, isRestoring: model.isRestoring, restoreFailure: model.restoreFailure,
                onPrimary: openPaywallFromCard, onRestore: restore, onIncluded: openIncludedFromCard, onSettings: actions.openSettings
            )
            // 12 pt under the picture's frame (or the session's card), as Home's cards keep (D-UI-15 v3).
            .padding(.top, NotebookMetrics.pieceSpacing)
            // A locked Home that never had a picture (the trial skipped in onboarding) still offers the example, on the pad
            // under the lock card (`ExampleEntry`).
            if state.offersExample {
                ExampleLink(identifier: AccessibilityID.Scene.exampleLink, action: actions.seeExample)
                    .padding(.leading, NotebookMetrics.textLeading - 6)
                    .padding(.top, NotebookMetrics.pieceSpacing)
            }
        }
    }
}

extension View {
    /// Home's scrolling content stops at the top safe area (decided by the lead, 10 November 2026; design QA finding 5). A scroll
    /// view shows its content through the bar above it, and Home has no bar of its own: once the page had scrolled (Notes open,
    /// a session's entry brought into view) the painting's wash or the date line sat behind the status bar's clock, and in Dark
    /// the white clock stood on the light daytime wash (`home-more_en_dark_default`, `focus_zh-Hans_light_default` of the
    /// 9 November Mac round). Clipped to its own frame, which the layout keeps inside the safe area, the content ends in a
    /// straight edge under the status bar, as under any opaque bar; the pad itself (paper, grid, margin rule) is the page's
    /// background and still fills the strip, so at rest the screen is unchanged and the clock always sits on paper. No fade: a
    /// fade is what failed the contrast audit at the footer.
    ///
    /// The figure's clock still counts that strip as in sight (`SceneViewport.viewport` stretches the scroll view's bounds to
    /// the window's top), so a figure hidden there keeps walking unseen for the 62 pt of scroll it takes to leave it: no visual
    /// effect, and SceneRendering's to change.
    func homeScrollClipped() -> some View {
        clipped()
    }
}

/// 锁定时进行中的会话条目（R-P6-9）。A card of its own 12 pt under the picture's frame (D-UI-15 v3), as the verdict card sits on the
/// open Home: the locked Home has no verdict card to hold it.
private struct LockedSession: View {
    let state: HomeFrame
    let mentionsWhoop: Bool
    let noted: NotedSegment?
    let actions: HomeActions

    var body: some View {
        if state.layout.showsSessionEntry, let panel = state.panel {
            SessionEntry(
                panel: panel, now: state.readouts.now, mentionsWhoop: mentionsWhoop, noted: noted, firstUse: state.focusFirstUse,
                onRemind: state.offersWalkReminder ? actions.remindOfWalks : nil, placement: .ownCard,
                onRateSegment: { prompt, rating in actions.rateSegment(prompt, rating, panel.progress.interval) }
            )
            .padding(.top, NotebookMetrics.pieceSpacing)
        }
    }
}
