import AppCore
import AppPresentation
import Insights
import os
import SceneRendering
import SwiftUI
import VitalsCore

/// 打开 app 只有这一屏：Field Notebook 的首页（D-UI-8、D-UI-9；计划第 5 节第 2 步）。判定全在 `SceneScreenModel`（画面、今天一行、
/// 会话、锁定、落点）与 `HomeReadoutsModel`（四条读数与详情页）两个模型与 `Readouts/` 的纯函数里（有单测），这里只排版与接线。
///
/// - **版面**（`HomePage`）：页眉（设置 + 日期）、画、今天一行、the summary line、会话条目、the Notes toggle with the readout
///   entries under it (D-UI-14)；页脚「Start focus」/「End focus」与「How do you feel?」。哪几条、出不出数、哪颗按钮由 `HomeLayout`
///   定（D-UI-10 第 3、11 条）。The Notes section starts closed and closes when the app goes to the background.
/// - **锁定**（`LockedHomePage`，D-UI-10 第 11 条）：线稿 + 整幅画是一个按钮（开付费墙）+ 锁定卡；没有读数与操作行；进行中的专注照常
///   显示会话条目与「End focus」（R-P6-9）。While the entitlement is pending (R-P6-23) Home shows neither the summary nor the Notes
///   section, and no buttons (`HomeLayout`); until Home's readouts are read once, the entries in Notes say "Not yet".
///   The purchase-free build (`environment.purchasesAvailable == false`) is unlocked from the start: Home never locks, never says the
///   trial ends soon, and never presents the paywall (`paywallPresented`).
/// - **开始与结束**（A1，例外 E1）：页脚一颗按钮，`startFocus()` / `endFocus()`；画上没有手势。结束弹层（成本句 + 五个小人或 OK）
///   收起时记进跳过自评的记忆。
/// - **身体年龄**（A4，D-UI-10 第 3 条）：首页默认遮住，每次进入首页（回到前台）重新遮上；详情页的「Show」「Hide on Home again」
///   改的是同一个状态。不存盘。
/// - **读数**：屏幕出现时与权益、场景修订号、画的快照一变就重读（`HomeReadoutsModel.load()`）；详情页打开时读它的序列。
/// - **落点卡片**（裁定 R-P6-12）：点开急性 / 周报通知后放在页眉下面，有用 / 无关记一次反馈后收起，关闭不记。
/// - **The figure under a sheet** (D-UI-16): SwiftUI keeps Home on screen under its sheets, so the picture's figure would walk on
///   unseen. While a full-height sheet hides it (`HomeSheetCover`) the page sets `sceneAnimationPaused`, once the sheet has risen
///   over the picture (`pictureCoverDelay`), and clears it the moment SwiftUI reports the sheet closed. The renderer holds the walk
///   by itself while the app is not active and while the figure is scrolled out of sight (`SceneAnimationClock`).
struct SceneScreenContent: View {
    let environment: AppEnvironment
    @State private var model: SceneScreenModel
    @State private var readouts: HomeReadoutsModel
    @State private var showsSettings = false
    /// 「How do you feel?」（感觉打卡与身体不适）。
    @State private var showsCheckIn = false
    /// What the picture showed when the check-in opened (`openCheckIn()`), stored with the check-in (LP6 protocol section 3).
    @State private var checkInExposure: CheckInExposure?
    /// 打开设置时直达的子页（今天一行「需要本人处理」的链接）；页眉的设置按钮打开首页（nil）。
    @State private var settingsRoute: SettingsRoute?
    @State private var detail: HomeDetailRoute?
    /// 首页的身体年龄此刻显出（每次进入首页默认遮住）。
    @State private var bodyAgeRevealed = false
    /// Home's Notes section is open (D-UI-14): closed on every entry to Home, like the body-age veil.
    @State private var notesExpanded = false
    /// 这一段走动里点过的分段自评（只为画「Noted …」那一行）。
    @State private var notedSegment: NotedSegment?
    /// The session-end sheet stands at full height (`SessionEndSheet` keeps it current).
    @State private var endSheetAtFullHeight = false
    /// A sheet hides Home's picture, its figure holds still (`sceneAnimationPaused`).
    @State private var pictureCovered = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.calendar) private var calendar
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let logger = Logger(subsystem: "com.longroad.app", category: "scene-screen")

    init(environment: AppEnvironment) {
        self.environment = environment
        _model = State(initialValue: SceneScreenModel(
            scene: environment, focus: environment, entitlement: environment, whoop: environment, health: environment,
            settings: environment, language: AppLanguage.current, now: environment.now
        ))
        _readouts = State(initialValue: HomeReadoutsModel(
            insights: environment, scene: environment, experiment: environment, health: environment, settings: environment,
            whoop: environment, entitlement: environment, language: AppLanguage.current, now: environment.now
        ))
    }

    var body: some View {
        page
            // Only the page's picture: the sheets below are presented from outside this modifier.
            .environment(\.sceneAnimationPaused, pictureCovered)
            .notebookPage(pattern: .grid(offset: NotebookMetrics.homeGridOffset))
            .sheet(isPresented: paywallPresented, onDismiss: { model.otherSheetDismissed() }) {
                PaywallSheet(entryPoint: model.paywallEntryPoint)
            }
            .sheet(item: $model.endSheet, onDismiss: { endSheetDismissed() }) { summary in
                SessionEndSheet(summary: summary, atFullHeight: $endSheetAtFullHeight) { rating in
                    Task { await model.rate(rating, sessionID: summary.sessionID) }
                }
            }
            .sheet(isPresented: $showsSettings, onDismiss: { model.otherSheetDismissed() }) {
                SettingsScreen(route: settingsRoute)
            }
            .sheet(isPresented: $showsCheckIn, onDismiss: { model.otherSheetDismissed() }) {
                CheckInSheet(port: environment, exposure: checkInExposure)
            }
            .sheet(item: $detail, onDismiss: { model.otherSheetDismissed() }) { route in
                HomeDetailSheet(page: route.page, scene: model, readouts: readouts, bodyAgeRevealed: $bodyAgeRevealed, now: environment.now) {
                    detail = nil
                }
            }
            // The session-end sheet waits while another sheet is up (one sheet at a time); `onDismiss` above opens it after.
            .onChange(of: otherSheetPresented) { _, presented in
                model.otherSheetPresented = presented
            }
            .task(id: sheetCover.hidesPicture) {
                await coverPicture(sheetCover.hidesPicture)
            }
            .task {
                #if DEBUG
                // `-DVScreen landing`：样例落点先放进落点端口，走与点开通知同一条路径（模型取走 → 首页画在页眉下面）。
                if DebugLaunchScreen.current == .landing, environment.pendingLanding == nil {
                    environment.pendingLanding = DebugLaunchScreen.sampleLanding
                }
                #endif
                await model.load()
                await readouts.load()
                #if DEBUG
                await runDebugLaunch()
                #endif
                // 每分钟重读一次快照（观察者与后台刷新写的新快照不会通知这一屏）；屏幕消失即停。
                await model.keepFresh()
            }
            .onChange(of: environment.sceneRevision) {
                Task {
                    await model.reloadIfSceneChanged()
                    await readouts.reloadIfSceneChanged()
                }
            }
            // 点开通知留下的落点、权益判定出来（未判定时落点先留在端口里）：立即重读，不等下一分钟。
            .onChange(of: environment.pendingLanding) {
                Task { await model.load() }
            }
            // 权益一变（解锁、锁上、判定出来）：画面与读数都重读（锁上时读数立即清空，`HomeReadoutsModel.admitsReadouts`）。
            .onChange(of: environment.entitlement) {
                Task {
                    await model.load()
                    await readouts.load()
                }
            }
            // 画的快照换了（每分钟重读到新的一张）、设置里关掉或打开身体年龄：读数跟着重读。
            .onChange(of: model.drawnSnapshot?.generatedAt) {
                Task { await readouts.load() }
            }
            .onChange(of: readouts.bodyAgeOptOut) {
                Task { await readouts.load() }
            }
            // 每次进入首页，身体年龄重新遮上（A4），and the Notes section closes again (D-UI-14).
            .onChange(of: scenePhase) { _, phase in
                if phase == .background {
                    bodyAgeRevealed = false
                    notesExpanded = false
                }
            }
            // A locked Home has no Notes: after an unlock (restore, purchase) in the foreground the section starts closed too.
            .onChange(of: lockReason != nil) { _, locked in
                if locked { notesExpanded = false }
            }
            .onOpenURL { url in
                handle(url)
            }
    }

    // MARK: - 版面

    @ViewBuilder
    private var page: some View {
        if let reason = lockReason {
            LockedHomePage(
                model: model, reason: reason, homeFrame: { date in homeFrame(at: date) }, homeLayout: { date in homeLayout(at: date) },
                refreshInterval: refreshInterval, mentionsWhoop: mentionsWhoop, noted: notedSegment, actions: actions,
                restore: { Task { await model.restorePurchases() } },
                openPaywallFromScene: { model.requestPaywall(from: .sceneTap) },
                openPaywallFromCard: { model.requestPaywall(from: .locked) },
                openIncludedFromCard: { model.requestPaywall(from: .lockedIncluded) }
            )
        } else {
            HomePage(
                model: model, homeFrame: { date in homeFrame(at: date) }, homeLayout: { date in homeLayout(at: date) },
                refreshInterval: refreshInterval, notesExpanded: notesExpanded, bodyAgeRevealed: bodyAgeRevealed,
                mentionsWhoop: mentionsWhoop, noted: notedSegment, actions: actions
            )
        }
    }

    private var lockReason: LockReason? {
        lockReason(under: model.chrome)
    }

    /// 锁定的原因（DEBUG 的 `-DVScreen locked` 不改权益，按「试用已结束」画；the purchase-free build has no lock to draw）。
    private func lockReason(under chrome: SceneChromeState) -> LockReason? {
        if case .locked(let reason) = chrome { return reason }
        #if DEBUG
        if DebugLaunchScreen.current == .locked, environment.purchasesAvailable { return .trialEnded }
        #endif
        return nil
    }

    /// 会话中每秒刷新（计时形状），否则每分钟。
    private var refreshInterval: TimeInterval {
        model.isSessionActive || hasDebugSession ? 1 : 60
    }

    /// 夜间来源是 WHOOP（运动那一句才提 WHOOP）。
    private var mentionsWhoop: Bool {
        readouts.nightSource == .whoop
    }

    /// 此刻首页画什么。时刻表的 `context.date` 是上一个排定时刻：空闲时每分钟排一次，刚按下「Start focus」的那一下它可能还在一分钟前
    ///（会话还没开始），所以取它与时钟里较晚的那个，按钮与会话条目当场换过来。The chrome is resolved once for the whole frame.
    private func homeFrame(at scheduled: Date) -> HomeFrame {
        let date: Date = max(scheduled, environment.now())
        let chrome: SceneChromeState = model.chrome
        let panel: FocusPanelState? = panel(at: date, under: chrome)
        let homeAccess: HomeLayout.Access = access(under: chrome)
        let layout: HomeLayout.Layout = homeLayout(access: homeAccess, panel: panel)
        let values: HomeReadouts = HomeReadouts.make(
            scene: model, chrome: chrome, readouts: readouts, calendar: calendar, at: date, slopeSeries: nil
        )
        let summary: HomeSummary = HomeSummary.make(
            access: homeAccess, isLoaded: values.isLoaded, slope: values.slope, weather: values.weather, road: values.road,
            entries: layout.entries
        )
        return HomeFrame(layout: layout, panel: panel, readouts: values, summary: summary, verdict: model.verdictLine(under: chrome))
    }

    /// The footer's layout alone (`HomeFooter`, redrawn every second in a session): the access and the session's stage, without
    /// the readouts and the summary the rest of the frame reads.
    private func homeLayout(at scheduled: Date) -> HomeLayout.Layout {
        let date: Date = max(scheduled, environment.now())
        let chrome: SceneChromeState = model.chrome
        return homeLayout(access: access(under: chrome), panel: panel(at: date, under: chrome))
    }

    private func homeLayout(access: HomeLayout.Access, panel: FocusPanelState?) -> HomeLayout.Layout {
        HomeLayout.layout(
            access: access, stage: Self.stage(of: panel), bodyAgeOptOut: readouts.bodyAgeOptOut, hidesAgeLine: readouts.hidesAgeLine
        )
    }

    /// The paywall sheet, as the model requests it. Never in the purchase-free build, where nothing locks and no trial ends.
    private var paywallPresented: Binding<Bool> {
        Binding {
            environment.purchasesAvailable && model.paywallRequested
        } set: { presented in
            model.paywallRequested = presented
        }
    }

    /// Opens the check-in with the picture Home draws at this moment as its exposure: the full-height sheet then covers it.
    private func openCheckIn() {
        checkInExposure = model.checkInExposure(at: environment.now())
        showsCheckIn = true
    }

    /// A sheet other than the session-end sheet is up or on its way.
    private var otherSheetPresented: Bool {
        paywallPresented.wrappedValue || showsSettings || showsCheckIn || detail != nil
    }

    /// What Home's sheets leave of its picture.
    private var sheetCover: HomeSheetCover {
        HomeSheetCover.resolve(
            otherSheetPresented: otherSheetPresented, endSheetPresented: model.endSheet != nil,
            endSheetAtFullHeight: endSheetAtFullHeight
        )
    }

    /// How long a sheet takes to rise over the picture. Until then the figure walks on, so that it does not stop in sight.
    // Ruled value, the spec gives none (30 October 2026): a little longer than the system's sheet presentation, about half a second.
    private static let pictureCoverDelay: Duration = .milliseconds(600)

    /// Holds the figure once a full-height sheet has risen over the picture, and lets it walk on the moment the cover lifts. One
    /// task per change of cover (`task(id:)`), so a sheet closed before it has risen never stops the figure.
    private func coverPicture(_ hides: Bool) async {
        guard hides else {
            pictureCovered = false
            return
        }
        do {
            try await Task.sleep(for: Self.pictureCoverDelay)
        } catch {
            return
        }
        pictureCovered = true
    }

    private func endSheetDismissed() {
        endSheetAtFullHeight = false
        model.endSheetDismissed()
    }

    private func access(under chrome: SceneChromeState) -> HomeLayout.Access {
        if lockReason(under: chrome) != nil { return .locked }
        return chrome.isPendingEntitlement ? .pendingEntitlement : .open
    }

    /// 会话条目（DEBUG 的 `-DVScreen segmentRating` 画一段样例走动，`exerciseSession` a sample exercise session）。
    private func panel(at date: Date, under chrome: SceneChromeState) -> FocusPanelState? {
        #if DEBUG
        if let sample = DebugLaunchScreen.current?.samplePanel(at: date) { return sample }
        #endif
        return model.panel(at: date, under: chrome)
    }

    private var hasDebugSession: Bool {
        #if DEBUG
        DebugLaunchScreen.current?.samplePanel(at: environment.now()) != nil
        #else
        false
        #endif
    }

    private static func stage(of panel: FocusPanelState?) -> HomeLayout.SessionStage {
        switch panel?.progress.stage {
        case .reading?: .reading
        case .walking?: .walking
        case .exercising?: .exercising
        case nil: .idle
        }
    }

    // MARK: - 动作

    private var actions: HomeActions {
        HomeActions(
            openSettings: {
                settingsRoute = nil
                showsSettings = true
            },
            openSetup: { openSettings(for: model.chrome) },
            openTrialPaywall: { model.requestPaywall(from: .settings) },
            startFocus: { Task { await model.startFocus() } },
            endFocus: { Task { await model.endFocus() } },
            checkIn: { openCheckIn() },
            revealBodyAge: { bodyAgeRevealed = true },
            toggleNotes: {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                    notesExpanded.toggle()
                }
            },
            openDetail: { page in detail = HomeDetailRoute(page: page) },
            rateSegment: { prompt, rating, walk in
                notedSegment = NotedSegment(walk: walk, rating: rating)
                Task { await model.rateSegment(prompt, rating: rating) }
            }
        )
    }

    /// 今天一行的链接对应的设置子页：连接 / 重连 WHOOP → WHOOP 页；去健康 app 填生日性别 → 档案页（那里有去健康 app 的入口）。
    private func openSettings(for state: SceneChromeState) {
        if case .setup(let prompt) = state {
            switch prompt {
            case .reconnectWhoop, .connectWhoop: settingsRoute = .whoop
            case .completeProfileInHealth: settingsRoute = .profile
            }
        } else {
            settingsRoute = nil
        }
        showsSettings = true
    }

    // MARK: - 链接

    /// 组件的唯一深链（`longroad://scene`）落在这一屏：收起叠在上面的设置页与详情页（方法页在设置页的导航栈里，一起收起），回到首页。
    /// WHOOP 回调由 `ASWebAuthenticationSession` 在会话内截获，不在这里处理（`AppLink`）；其余链接记日志忽略。
    private func handle(_ url: URL) {
        switch AppLink.parse(url) {
        case .scene:
            showsSettings = false
            detail = nil
        case .whoopCallback:
            // 不记 URL：里面带授权码。
            logger.notice("WHOOP 回调经 onOpenURL 到达（应由授权会话截获），忽略")
        case .unknown:
            logger.notice("未知链接，忽略：scheme=\(url.scheme ?? "", privacy: .public) host=\(url.host() ?? "", privacy: .public)")
        }
    }

    #if DEBUG
    /// `-DVScreen` 直达（`DebugLaunchScreen`）：设置页、「How do you feel?」与详情页直接弹出；专注中 / 结束弹层经会话的公开入口真开
    ///（并结束）一场。
    private func runDebugLaunch() async {
        switch DebugLaunchScreen.current {
        case let screen? where screen.opensSettings:
            showsSettings = true
        case .checkIn:
            openCheckIn()
        case .focus:
            if !model.isSessionActive { await model.startFocus() }
        case .sessionEnd:
            if !model.isSessionActive { await model.startFocus() }
            await model.endFocus()
        case .homeMore:
            notesExpanded = true
        case let screen?:
            if let page = screen.detailPage { detail = HomeDetailRoute(page: page) }
        case nil:
            break
        }
    }
    #endif
}
