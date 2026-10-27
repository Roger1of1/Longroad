import AppCore
import AppPresentation
import FocusSession
import SceneRendering
import SwiftUI

/// 首页此刻画什么（`SceneScreenContent` 每秒或每分钟按时刻算一次，交给版面）：哪几条读数、出不出数、会话条目、哪颗主按钮
/// （`HomeLayout`，纯函数）与会话条目本身（`FocusPanelState`）, and the summary line under the verdict (`HomeSummary`).
struct HomeFrame {
    let layout: HomeLayout.Layout
    let panel: FocusPanelState?
    let readouts: HomeReadouts
    let summary: HomeSummary
}

/// 首页（D-UI-8、D-UI-9；样稿 field-notebook 的 Home）：页眉（设置 + 日期）、画、今天一行（首跑带回填细线）、会话条目（专注时）；
/// 页脚是「Start focus」/「End focus」与「How do you feel?」。整页可滚动，页脚不动。判定都在模型与纯函数里，这里只排版与接线。
///
/// Two layers since D-UI-14 (26 October 2026; mocks A2 and D; Roger: "on Home I don't want too much information at once; tapping
/// should reveal more"): the public Home shows the picture, the date, the one-sentence verdict, one summary line in words
/// (`HomeSummaryLine`) and the two actions, in upright Alegreya Sans. A pen-blue "Notes ›" under the summary unfolds the four
/// readout entries in place (`HomeEntries`: slope, weather, today's road, body age still veiled), the notebook layer; tapping an
/// entry opens its detail sheet as before. The section starts closed and closes again when the app goes to the background, as
/// body age veils again (`SceneScreenContent`). During a focus session the session entry sits under the summary, above "Notes".
struct HomePage: View {
    let model: SceneScreenModel
    /// 此刻首页画什么（按 `context.date` 算，`SceneScreenContent.homeFrame(at:)`）。
    let homeFrame: (Date) -> HomeFrame
    /// 会话中每秒刷新（会话条目的计时形状），否则每分钟（读数的记录时刻、天气的剩余时长；条目另按画的时刻表，见 `entriesTimeline`）。
    let refreshInterval: TimeInterval
    /// The Notes section is open.
    let notesExpanded: Bool
    let bodyAgeRevealed: Bool
    let mentionsWhoop: Bool
    let noted: NotedSegment?
    let actions: HomeActions

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { proxy in
            page
                .onChange(of: notesExpanded) { _, isOpen in
                    if isOpen { scrollToVerdict(proxy) }
                }
                .onAppear {
                    // Home can appear with Notes already open (the DEBUG `homeMore` screen opens it while Home is still
                    // being set up), when `onChange` does not fire.
                    if notesExpanded { scrollToVerdict(proxy) }
                }
        }
    }

    /// Opening Notes scrolls the verdict's piece to the top (mock D), so the summary, the toggle and the entries it unfolded are
    /// on screen above the footer rather than under it.
    fileprivate static let verdictAnchor: String = "home.verdict"

    /// Scrolls once the unfolded entries are laid out: in the update that inserts them the page is not yet tall enough to bring
    /// the verdict up (Mac close-out of 26 October 2026: the Notes shot still showed the picture and the entries under the footer).
    private func scrollToVerdict(_ proxy: ScrollViewProxy) {
        let animation: Animation? = reduceMotion ? nil : .easeOut(duration: 0.35)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(150))
            withAnimation(animation) {
                proxy.scrollTo(Self.verdictAnchor, anchor: .top)
            }
        }
    }

    /// The page scrolls above its footer, which stays put below it with no paper of its own (`PageFooter`): the pad's grid, margin
    /// rule and grain run on unbroken behind the actions strip, and nothing scrolls behind it.
    private var page: some View {
        VStack(spacing: 0) {
            scroll
            TimelineView(.periodic(from: .now, by: refreshInterval)) { context in
                HomeFooter(layout: homeFrame(context.date).layout, actions: actions)
            }
        }
    }

    private var scroll: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HomeHeader(onSettings: actions.openSettings)
                if let landing = model.landing {
                    NotificationLandingCard(
                        landing: landing,
                        onFeedback: { useful in Task { await model.landingFeedback(useful: useful) } },
                        onDismiss: { model.dismissLanding() }
                    )
                    .padding(.horizontal, NotebookMetrics.trailingGutter)
                    .padding(.bottom, 12)
                    .transition(.opacity)
                }
                HomePicture(model: model)
                    .padding(.horizontal, HomePicture.horizontalInset)
                // The verdict on its paper piece 12 pt under the picture, then the Notes entries (D-UI-14 mock A2, D-UI-15).
                entriesTimeline
            }
            .padding(.bottom, 24)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: model.landing)
        }
        .scrollIndicators(.hidden)
    }

    /// 会话条目与读数条目的时刻表：会话中每秒（计时形状）；空闲时与画同一张（`SceneSchedule`：快照的转换时刻 ∪ 每分钟），
    /// 换天气的那一刻天气条目与画一起换，不按自己的一分钟晚到最多一分钟。身份同画（快照与会话一变，从此刻重新排起）。
    /// The verdict line is read on the same schedule (the evening subtitle at 20:00 and the trial's last day land on scheduled
    /// moments; in a session every second covers them), so the verdict's piece and what is on it change together.
    @ViewBuilder
    private var entriesTimeline: some View {
        if refreshInterval < SceneRenderingConstants.Animation.parameterRefreshInterval {
            TimelineView(.periodic(from: .now, by: refreshInterval)) { context in
                homeBody(at: context.date)
            }
        } else {
            TimelineView(SceneSchedule(snapshot: model.drawnSnapshot)) { context in
                homeBody(at: context.date)
            }
            .id(model.sceneScheduleIdentity)
        }
    }

    private func homeBody(at date: Date) -> HomeBody {
        HomeBody(
            state: homeFrame(date), verdict: verdictLine, notesExpanded: notesExpanded, bodyAgeRevealed: bodyAgeRevealed,
            mentionsWhoop: mentionsWhoop, noted: noted, actions: actions
        )
    }

    /// The verdict line now; nil when Home draws none (locked, entitlement pending, or nothing to say).
    private var verdictLine: HomeVerdictLine? {
        let state: SceneChromeState = model.chrome
        guard let label = TodayLineLabel.kind(state.todayLine), state != .empty else { return nil }
        let backfillFill: Double? = state == .firstRun(.fetchingHistory) ? model.backfillFill : nil
        return HomeVerdictLine(state: state, label: label, backfillFill: backfillFill)
    }
}

/// The verdict line's state at one moment (`TodayLine`'s inputs).
private struct HomeVerdictLine {
    let state: SceneChromeState
    let label: TodayLineLabel.Kind
    let backfillFill: Double?
}

/// 首页上的动作（由 `SceneScreenContent` 接到模型与弹层）。
struct HomeActions {
    let openSettings: () -> Void
    let openSetup: () -> Void
    let openTrialPaywall: () -> Void
    let startFocus: () -> Void
    let endFocus: () -> Void
    let checkIn: () -> Void
    let revealBodyAge: () -> Void
    /// Opens or closes the Notes section (D-UI-14).
    let toggleNotes: () -> Void
    let openDetail: (HomeLayout.Entry) -> Void
    /// 分段自评：交回画这一条时的读段与这一段走动（「Noted …」那一行按它认）。
    let rateSegment: (SegmentRatingPrompt, SelfRating, ClosedRange<Date>) -> Void
}

/// 首页的画（规格 10.6；裁定 R-P6-6 的美术接缝不变）：`TimelineView(SceneSchedule(snapshot:))` 只在快照的转换时刻与每分钟取一次
/// 语义参数，交 `SceneView(parameters:context: .appScreen(focusTimer:layoutInsets:))`；肢体动画由渲染器自己驱动。时刻表的身份随画的
/// 快照与会话变，会话开始或结束后从此刻重新排起。画上没有手势（A1：开始专注只在页脚的按钮）；标识 `scene.canvas`。
///
/// Painted on the page (D-UI-14, variant P1; Roger, 26 October 2026: "第一种可以"): no tape and no frame. The watercolor ends in
/// a ragged wash edge with a slightly darker wet rim and a faint bleed, and the notebook's grid and margin rule print through it.
/// Since D-UI-15 v3 (27 October 2026) the painting is sunk into the pad along its own ragged wash edge, with no rectangular well
/// and no frame: light from the top left, the wash's top and leading walls throw a shadow onto the painting and its lower
/// trailing lip catches the light.
/// - Frame: the page's width less 8 pt on either side (`horizontalInset`), at 386 : 428, the mock's frame on a 402-pt screen.
///   The scene is laid out inside it, 22 pt from the top and 16 pt from the other sides of that frame (`sceneInsets`), so the
///   edge only ever cuts wash and the ends of the ground line; the sky and the hill fill the whole frame.
/// - Two static masks, made once by `tools/watercolor-art/build_wash_masks.py` (asset catalog `wash-edge`, `wash-rim`) and
///   stretched over the frame: the rim lays a warm grey over the picture with multiply (pooled pigment), and the edge masks the
///   group. No image filter runs per frame; while the figure walks the masked group is composited offscreen, as any masked view
///   is. Reduce Motion keeps it still, as before.
/// - The painting blends normally in both appearances (D-UI-15 v3), so its colours are exact on the aged pad.
/// - The recess is two more static alpha masks stretched over the frame and drawn over the picture, tinted by their tokens:
///   `wash-recess-shadow` (`recess-shadow`) and `wash-recess-lip` (`recess-lip`), each with a light and a dark appearance, made
///   from `wash-edge` by `tools/watercolor-art/build_wash_recess.py` (the designer's depth.py). Nothing blurs or redraws per
///   frame.
/// - Widgets and the Lock Screen keep their own full-bleed pictures; the onboarding tour's example keeps its tape.
struct HomePicture: View {
    let model: SceneScreenModel

    /// The space either side of the picture's frame (the frame is the page's width less twice this).
    static let horizontalInset: CGFloat = 8
    /// The mock's frame on a 402-pt screen (README "Building P1 in the app"), and where the scene sits inside it.
    private static let frameSize = CGSize(width: 386, height: 428)
    private static let sceneInsets = SceneLayoutInsets(
        top: 22 / frameSize.height, leading: 16 / frameSize.width, bottom: 16 / frameSize.height, trailing: 16 / frameSize.width
    )
    /// The pooled pigment at the wash's edge: a warm grey (#968A7E), part of the painting like the art's own colours, multiplied
    /// through `wash-rim` (peak alpha 0.6) in both appearances.
    private static let rimPigment = Color(red: 150 / 255, green: 138 / 255, blue: 126 / 255)

    var body: some View {
        TimelineView(SceneSchedule(snapshot: model.drawnSnapshot)) { context in
            SceneView(
                parameters: model.parameters(at: context.date),
                context: .appScreen(
                    focusTimer: model.drawnSnapshot.flatMap { SceneFocusTimer.current(in: $0, at: context.date) },
                    layoutInsets: Self.sceneInsets
                )
            )
        }
        .id(model.sceneScheduleIdentity)
        .overlay {
            Image(decorative: "wash-rim")
                .renderingMode(.template)
                .resizable()
                .foregroundStyle(Self.rimPigment)
                .blendMode(.multiply)
                .allowsHitTesting(false)
        }
        .compositingGroup()
        .mask {
            Image(decorative: "wash-edge")
                .resizable()
        }
        .aspectRatio(Self.frameSize.width / Self.frameSize.height, contentMode: .fit)
        .overlay { recess }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Scene.canvas)
    }

    /// The recess along the wash edge: the walls' shadow, then the lit lip, over the picture (static masks, tinted).
    private var recess: some View {
        ZStack {
            Image(decorative: "wash-recess-shadow")
                .renderingMode(.template)
                .resizable()
                .foregroundStyle(NotebookColor.recessShadow.color)
            Image(decorative: "wash-recess-lip")
                .renderingMode(.template)
                .resizable()
                .foregroundStyle(NotebookColor.recessLip.color)
        }
        .allowsHitTesting(false)
    }
}

extension SceneScreenModel {
    /// 画的时刻表（`SceneSchedule`）的身份：画的快照（生成时刻）与会话（起止）。身份一变，时刻表从此刻重新排起（画与空闲时的首页条目共用）。
    @MainActor
    fileprivate var sceneScheduleIdentity: [Date?] {
        [drawnSnapshot?.generatedAt, session?.start, session?.end]
    }
}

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
    let verdict: HomeVerdictLine?
    let notesExpanded: Bool
    let bodyAgeRevealed: Bool
    let mentionsWhoop: Bool
    let noted: NotedSegment?
    let actions: HomeActions

    /// VoiceOver moves to the first entry when the toggle opens the section (the toggle's value says it is open).
    @AccessibilityFocusState private var firstEntryFocused: Bool

    /// The verdict's card.
    private static let pieceSeed: Int = 1

    private var showsSummary: Bool { state.layout.showsSummary && !state.summary.isEmpty }
    private var sessionPanel: FocusPanelState? { state.layout.showsSessionEntry ? state.panel : nil }
    private var hasVerdictBlock: Bool { verdict != nil || showsSummary || sessionPanel != nil || state.layout.showsNotes }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if hasVerdictBlock {
                verdictBlock
                    .padding(.top, NotebookMetrics.pieceSpacing)
            }
            if state.layout.showsNotes, notesExpanded {
                HomeEntries(
                    entries: state.layout.entries, showsValues: state.layout.showsValues && state.readouts.isLoaded,
                    readouts: state.readouts, bodyAgeRevealed: bodyAgeRevealed, onRevealBodyAge: actions.revealBodyAge,
                    onOpen: actions.openDetail, firstEntryFocus: $firstEntryFocused
                )
                .padding(.top, NotebookMetrics.pieceSpacing)
                .transition(.opacity)
            }
        }
    }

    /// The verdict's card and what is on it (15 pt of card above the verdict, 4 under the toggle).
    private var verdictBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let verdict {
                TodayLine(state: verdict.state, label: verdict.label, backfillFill: verdict.backfillFill, onSetup: actions.openSetup,
                          onTrialEndingSoon: actions.openTrialPaywall)
            }
            if showsSummary {
                HomeSummaryLine(summary: state.summary)
                    .padding(.top, 10)
            }
            if let panel = sessionPanel {
                SessionEntry(
                    panel: panel, now: state.readouts.now, mentionsWhoop: mentionsWhoop, noted: noted,
                    onRateSegment: { prompt, rating in actions.rateSegment(prompt, rating, panel.progress.interval) }
                )
                .padding(.top, 6)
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

/// 页脚的动作行（样稿 `.actions`）：「Start focus」/「End focus」（同一个位置、同一个视图，A1）与「How do you feel?」（`scene.checkInLink`）。
/// 两样都没有时（权益未判定、锁定且不在会话中）不画。容器标识 `scene.bottomLinks`。
///
/// D-UI-14 (mock A2): the row spans the picture's width, 16 pt from either edge, the button at the left and "How do you feel?" at
/// the right (in the 314-pt text column the two do not fit side by side). One set of buttons in `RowOrColumnLayout`, stacked
/// when the line is too narrow (larger text, longer languages), instead of the `ViewThatFits` copies the audit flags (as on the
/// lock card and the onboarding pages).
///
/// D-UI-15 v3 (27 October 2026): the two actions share one card, the strip (seed 4), between the same edges as Home's other
/// cards and 8 pt beyond the buttons on every side; Start focus is a pen outline on it (mock S1) with concentric corners. The
/// strip grows with the buttons, stacked or side by side.
struct HomeFooter: View {
    let layout: HomeLayout.Layout
    let actions: HomeActions

    /// The actions strip's card.
    private static let stripSeed: Int = 4
    /// The strip around the buttons, 8 pt on every side.
    private static let stripOutset = EdgeInsets(
        top: NotebookMetrics.actionStripPadding, leading: NotebookMetrics.actionStripPadding,
        bottom: NotebookMetrics.actionStripPadding, trailing: NotebookMetrics.actionStripPadding
    )

    var body: some View {
        if layout.primary != nil || layout.showsCheckIn {
            PageFooter(leading: NotebookMetrics.actionStripContentInset, trailing: NotebookMetrics.actionStripContentInset) {
                RowOrColumnLayout(rowSpacing: 4, columnSpacing: 4, distribution: .spread) {
                    buttons
                }
                .frame(maxWidth: .infinity, minHeight: NotebookMetrics.buttonHeight, alignment: .leading)
                .notebookPiece(seed: Self.stripSeed, outset: Self.stripOutset)
                .padding(.vertical, NotebookMetrics.actionStripPadding)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(AccessibilityID.Scene.bottomLinks)
        }
    }

    @ViewBuilder
    private var buttons: some View {
        if let primary = layout.primary {
            FocusToggleButton(isSessionActive: primary == .endFocus, onStart: actions.startFocus, onEnd: actions.endFocus)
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
        }
    }
}

/// 锁定首页（D-UI-10 第 11 条，A6；R-P5-B6）：线稿 + 整幅画是一个按钮「What's included in Longroad」（开付费墙）+ 锁定卡；
/// 没有读数与今天一行。进行中的专注照常显示会话条目与「End focus」（R-P6-9）。
struct LockedHomePage: View {
    let model: SceneScreenModel
    let reason: LockReason
    let homeFrame: (Date) -> HomeFrame
    let refreshInterval: TimeInterval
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
        // The footer below the scroll view, as on the open Home (`HomePage.page`).
        VStack(spacing: 0) {
            scroll
            TimelineView(.periodic(from: .now, by: refreshInterval)) { context in
                HomeFooter(layout: homeFrame(context.date).layout, actions: actions)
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
                TimelineView(.periodic(from: .now, by: refreshInterval)) { context in
                    LockedSession(state: homeFrame(context.date), mentionsWhoop: mentionsWhoop, noted: noted, actions: actions)
                }
                LockCard(
                    reason: reason, since: model.lockedSince, isRestoring: model.isRestoring, restoreFailure: model.restoreFailure,
                    onPrimary: openPaywallFromCard, onRestore: restore, onIncluded: openIncludedFromCard, onSettings: actions.openSettings
                )
                .padding(.top, 20)
            }
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
    }
}

/// 锁定时进行中的会话条目（R-P6-9）。
private struct LockedSession: View {
    let state: HomeFrame
    let mentionsWhoop: Bool
    let noted: NotedSegment?
    let actions: HomeActions

    var body: some View {
        if state.layout.showsSessionEntry, let panel = state.panel {
            SessionEntry(
                panel: panel, now: state.readouts.now, mentionsWhoop: mentionsWhoop, noted: noted,
                onRateSegment: { prompt, rating in actions.rateSegment(prompt, rating, panel.progress.interval) }
            )
            .padding(.top, 20)
        }
    }
}
