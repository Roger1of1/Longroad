import AppCore
import AppPresentation
import Insights
import SceneEngine
import SceneRendering
import SwiftUI
import VitalsCore

/// 打开 app 只有这一屏：Field Notebook 的首页（D-UI-8、D-UI-9；计划第 5 节第 2 步）。判定全在 `SceneScreenModel`（画面、今天一行、
/// 会话、锁定、落点）与 `HomeReadoutsModel`（四条读数与详情页）两个模型与 `Readouts/` 的纯函数里（有单测），这里只排版与接线。
///
/// - **版面**（`HomePage`）：页眉（设置 + 日期）、画、今天一行、the summary line、会话条目、the Notes toggle with the readout
///   entries under it (D-UI-14)；页脚的专注按钮（"Focus 40 min" /「End focus」）与「How do you feel?」。哪几条、出不出数、哪颗按钮由 `HomeLayout`
///   定（D-UI-10 第 3、11 条）。The Notes section starts closed and closes when the app goes to the background.
/// - **锁定**（`LockedHomePage`，D-UI-10 第 11 条）：线稿 + 整幅画是一个按钮（开付费墙）+ 锁定卡；没有读数与操作行；进行中的专注照常
///   显示会话条目与「End focus」（R-P6-9）。While the entitlement is pending (R-P6-23) Home shows neither the summary nor the Notes
///   section, and no buttons (`HomeLayout`); until Home's readouts are read once, the entries in Notes say "Not yet".
///   The purchase-free build (`environment.purchasesAvailable == false`) is unlocked from the start: Home never locks, never says the
///   trial ends soon, and never presents the paywall (`paywallPresented`).
/// - **开始与结束**（A1，例外 E1）：页脚一颗按钮，`startFocus()` / `endFocus()`；画上没有手势。结束弹层（结束句 + 五张脸或 OK）
///   收起时记进跳过自评的记忆。
/// - **读数**：屏幕出现时与权益、场景修订号、画的快照一变就重读（`HomeReadoutsModel.load(drawnAt:)`）；详情页打开时读它的序列。
///   A refresh changes both the revision and the drawn snapshot: the readouts read once for the pair
///   (`HomeReadoutsModel.reloadIfChanged(drawnAt:)`).
/// - **落点卡片**（裁定 R-P6-12）：点开急性 / 周报通知后放在页眉下面，有用 / 无关记一次反馈后收起，关闭不记。
/// - **The figure under a sheet** (D-UI-16): SwiftUI keeps Home on screen under its sheets, so the picture's figure would walk on
///   unseen. While a full-height sheet hides it (`HomeSheetCover`) the page holds the figure (`HomePictureCover`), once the sheet
///   has risen over the picture, and lets it walk on the moment SwiftUI reports the sheet closed. The renderer holds the walk by
///   itself while the app is not active and while the figure is scrolled out of sight (`SceneAnimationClock`).
/// - **The sample day** (D-UI-25, 25 December 2026; `docs/plans/2026-12-24-clear-first-minute.md`, 3.2): where the scene Home is drawn,
///   a painted sample day (`SampleHomeScreen`) stands on Home until the person's own first settled picture: with "Use my data" while Health
///   is put off, with a sentence on where their own day is once it is asked for. `SceneHomePageKind` says which page stands, `turnPage`
///   turns it, and the sample's own sheets are `SampleSheets`. Nothing of the sample reaches this screen's models or the composition root.
/// - **See an example** (31 October 2026, `ExampleEntry`; the classic Home alone since the sample day): until the first settled picture
///   the verdict's card (or, locked, the pad under the lock card) offers Home on sample data (`ExampleHomeScreen`), full screen over
///   Home, which it covers like a sheet; closing it comes back here. Nothing of the example reaches this screen's models either.
struct SceneScreenContent: View {
    let environment: AppEnvironment
    @State private var model: SceneScreenModel
    @State private var readouts: HomeReadoutsModel
    @State private var showsSettings = false
    /// 「How do you feel?」（感觉打卡与身体不适）: the classic Home's sheet, and the scene Home's quick note (D-UI-30, 26 December 2026).
    @State private var showsCheckIn = false
    @State private var showsQuickNote = false
    /// What the picture showed when the check-in opened (`openCheckIn()`), stored with the check-in (LP6 protocol section 3).
    @State private var checkInExposure: CheckInExposure?
    /// 打开设置时直达的子页（今天一行「需要本人处理」的链接）；页眉的设置按钮打开首页（nil）。
    @State private var settingsRoute: SettingsRoute?
    @State private var detail: HomeDetailRoute?
    /// The Notebook hub is open over Home.
    @State private var showsNotebook = false
    /// The part of the picture a link is about (`AppLink.answer`), until its page is opened (`openAskedPage`).
    @State private var askedPart: ScenePart?
    /// Home's Notes section (D-UI-14): closed on every entry to Home; open, and whether its rows have been told to arrive
    /// (`HomeNotesUnfold`).
    @State private var notesUnfold = HomeNotesUnfold()
    /// 这一段走动里点过的分段自评（只为画「Noted …」那一行）。
    @State private var notedSegment: NotedSegment?
    /// The session-end sheet stands at full height (`SessionEndSheet` keeps it current).
    @State private var endSheetAtFullHeight = false
    /// "See an example" is open over Home.
    @State private var showsExample = false
    /// The page that stands on the scene Home (`turnPage`); nil until the first one does.
    @State private var shownPage: SceneHomePageKind?
    /// A sample day has stood here in this run: the person's own page comes out of it by a fade, without the cold launch's opening.
    @State private var hasShownSample = false
    /// The sample's own sheets: a reading's page, and Details.
    @State private var sampleDetail: HomeDetailRoute?
    @State private var showsSampleDetails = false
    /// "Use my data" on the sample day: the page before Apple's sheet, full screen.
    @State private var showsUseMyData = false
    /// "What do I need?", and that its button was the way out: Settings opens at Apple Health once it has gone.
    @State private var showsNeeds = false
    @State private var checksHealthNext = false
    /// Home's picture, open or locked (`sceneFigurePicture`): its moving figure keeps its own posture state in the pose source, and
    /// it outlives the picture's own identity, which changes with every snapshot and session (`HomePicture`).
    @State private var figurePicture = FigurePicture()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.calendar) private var calendar
    @Environment(\.openURL) private var openURL
    @Environment(\.notebookMotion) private var motion
    @Environment(SampleDays.self) private var sampleDays
    @Environment(OpenedLinks.self) private var links

    init(environment: AppEnvironment) {
        self.environment = environment
        _model = State(initialValue: SceneScreenModel(
            scene: environment, focus: environment, entitlement: environment, whoop: environment, health: environment,
            settings: environment, language: AppLanguage.current, now: environment.now
        ))
        // The composition root's zone, read at each use: it follows a time-zone change with the process alive, as the check-in's
        // does (`AppEnvironment.timeZone`), so "today" on Home is the picture's day after a flight.
        _readouts = State(initialValue: HomeReadoutsModel(
            insights: environment, scene: environment, experiment: environment, health: environment, settings: environment,
            whoop: environment, entitlement: environment, checkIn: environment, language: AppLanguage.current,
            timeZone: { environment.timeZone }, now: environment.now
        ))
    }

    var body: some View {
        // Only the page's picture: the sheets are presented from outside the cover modifier.
        let covered = page
            .environment(\.sceneFigurePicture, figurePicture)
            .modifier(HomePictureCover(hidesPicture: sheetCover.hidesPicture))
            .notebookPage(pattern: .grid(offset: NotebookMetrics.homeGridOffset))
        sampleSheets(over: sheets(over: covered))
            .task(id: pageAsk) { [ask = pageAsk] in
                await turnPage(ask)
            }
            // While the sample stands in for a picture that is on its way, its status follows the reading.
            .task(id: awaitsFirstPicture) {
                if awaitsFirstPicture { await model.followFirstPicture() }
            }
            .task(id: linkAsk) { [ask = linkAsk] in
                await openAskedPage(ask)
            }
            // The session-end sheet waits while another sheet is up (one sheet at a time); `onDismiss` (`sheets(over:)`) opens it after.
            // The openers tell the model at once (`openSheet`); this keeps it current as sheets close.
            .onChange(of: otherSheetPresented) { _, presented in
                model.otherSheetPresented = presented
            }
            .task {
                #if DEBUG
                // `-DVScreen landing`：样例落点先放进落点端口，走与点开通知同一条路径（模型取走 → 首页画在页眉下面）。
                if DebugLaunchScreen.current == .landing, environment.pendingLanding == nil {
                    environment.pendingLanding = DebugLaunchScreen.sampleLanding
                }
                #endif
                await model.load()
                await readouts.load(drawnAt: drawnAt)
                #if DEBUG
                await runDebugLaunch()
                #endif
                // 每分钟重读一次快照（观察者与后台刷新写的新快照不会通知这一屏）；屏幕消失即停。
                await model.keepFresh()
            }
            .onChange(of: environment.sceneRevision) {
                Task {
                    await model.reloadIfSceneChanged()
                    await readouts.reloadIfChanged(drawnAt: drawnAt)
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
                    await readouts.load(drawnAt: drawnAt)
                }
            }
            // 画的快照换了（每分钟重读到新的一张）：读数跟着重读, unless the revision's reload above already read for this
            // snapshot. 设置里关掉或打开身体年龄：always.
            .onChange(of: drawnAt) {
                Task { await readouts.reloadIfChanged(drawnAt: drawnAt) }
            }
            .onChange(of: readouts.bodyAgeOptOut) {
                Task { await readouts.load(drawnAt: drawnAt) }
            }
            // The Notes section closes again once the app has been in the background (D-UI-14). Back from the system settings, "Remind me
            // then" is done if notifications were allowed there.
            // A link whose page could not open yet (a sheet lay over Home) is not kept for another visit.
            .onChange(of: scenePhase) { _, phase in
                if phase == .background {
                    notesUnfold.close()
                    askedPart = nil
                }
                if phase == .active { Task { await model.returnedToApp() } }
            }
            // A locked Home has no Notes: after an unlock (restore, purchase) in the foreground the section starts closed too.
            .onChange(of: lockReason != nil) { _, locked in
                if locked { notesUnfold.close() }
            }
            // Also the link that started the app: it came before this screen did (`OpenedLinks`).
            .onChange(of: links.waiting, initial: true) {
                if let link = links.take() { follow(link) }
            }
    }

    /// Home's sheets and the example's full-screen cover over `page` (apart from `body`, so that the compiler type-checks each
    /// in reasonable time).
    private func sheets<Page: View>(over page: Page) -> some View {
        page
            .sheet(isPresented: paywallPresented, onDismiss: { otherSheetDismissed() }) {
                PaywallSheet(entryPoint: model.paywallEntryPoint)
            }
            .sheet(item: $model.endSheet, onDismiss: { endSheetDismissed() }) { summary in
                // The session Home already holds (the one that just ended), so the sheet does not read it again through the port.
                SessionEndSheet(summary: summary, session: model.session, atFullHeight: $endSheetAtFullHeight) { rating in
                    Task { await model.rate(rating, sessionID: summary.sessionID) }
                }
                .environment(\.notebookMargins, sheetMargins)
            }
            .sheet(isPresented: $showsSettings, onDismiss: { otherSheetDismissed() }) {
                SettingsScreen(route: settingsRoute)
            }
            .sheet(isPresented: $showsCheckIn, onDismiss: { checkInDismissed() }) {
                CheckInSheet(port: environment, exposure: checkInExposure)
            }
            .sheet(isPresented: $showsQuickNote, onDismiss: { checkInDismissed() }) {
                QuickNoteSheet(port: environment, exposure: checkInExposure)
            }
            .sheet(isPresented: $showsNotebook, onDismiss: { otherSheetDismissed() }) {
                NotebookHubSheet(
                    scene: model, readouts: readouts, now: environment.now, offersWidget: model.hasSettledSnapshot,
                    homeFrame: { date in homeFrame(at: date) }, checkIn: pageCheckIn, home: SceneHome.isChosen ? homeInDetails : nil
                ) {
                    showsNotebook = false
                }
                .environment(\.notebookMargins, sheetMargins)
            }
            .sheet(item: $detail, onDismiss: { otherSheetDismissed() }) { route in
                HomeDetailSheet(page: route.page, scene: model, readouts: readouts, now: environment.now, checkIn: pageCheckIn) {
                    detail = nil
                }
                .environment(\.notebookMargins, sheetMargins)
            }
            // Its own models on sample data, its own sheets; it covers Home as a sheet does (`otherSheetPresented`).
            .fullScreenCover(isPresented: $showsExample, onDismiss: { otherSheetDismissed() }) {
                ExampleHomeScreen(origin: .home) {
                    showsExample = false
                }
            }
    }

    /// The sheets of the sample day (D-UI-25), over the whole screen as Home's own are, and counted with them (`otherSheetPresented`).
    private func sampleSheets<Page: View>(over page: Page) -> some View {
        page
            .modifier(SampleSheets(
                session: sampleDays.shown?.session, detail: $sampleDetail, showsDetails: $showsSampleDetails, home: homeInDetails,
                onDismiss: { otherSheetDismissed() }
            ))
            .sheet(isPresented: $showsNeeds, onDismiss: { needsDismissed() }) {
                FirstRunNeedsPage(
                    checkHealth: {
                        checksHealthNext = true
                        showsNeeds = false
                    },
                    close: NotebookCloseAction(identifier: AccessibilityID.Detail.close) { showsNeeds = false }
                )
                .environment(\.notebookMargins, sheetMargins)
            }
            .fullScreenCover(isPresented: $showsUseMyData, onDismiss: { otherSheetDismissed() }) {
                UseMyDataScreen(environment: environment) { showsUseMyData = false }
            }
    }

    // MARK: - 版面

    /// The scene Home (the picture over the whole screen, product v3) takes the place of the classic Home where it is chosen
    /// (`SceneHome`: the Beta builds' default, DEBUG's `-DVHome scene`, never the public build). Since UI plan lane 3 part 2 (U-1 step 1,
    /// 23 November 2026) it draws its own morning without a sleep record and the entitlement's pending seconds (`SceneHomeSketch`); before
    /// the first settled picture the sample day stands in its place (D-UI-25), and only the locked Home keeps its own page.
    @ViewBuilder
    private var page: some View {
        if SceneHome.isChosen {
            scenePages
        } else if let reason = lockReason {
            lockedPage(reason)
        } else {
            HomePage(
                model: model, homeFrame: { date in homeFrame(at: date) }, homeLayout: { date in homeLayout(at: date) },
                notesExpanded: notesUnfold.isOpen, mentionsWhoop: mentionsWhoop, noted: notedSegment, actions: actions,
                notesRowsArrived: notesUnfold.rowsArrived
            )
        }
    }

    /// The page that stands on the scene Home and, while it gives way to another, both: the sample underneath, the person's own over it.
    private var scenePages: some View {
        ZStack {
            switch standingPage {
            case .sample:
                samplePage
                    .transition(sampleTransition)
                    .zIndex(0)
            case .own:
                HomeScenePage(
                    model: model, homeFrame: { date in homeFrame(at: date) }, mentionsWhoop: mentionsWhoop, noted: notedSegment,
                    actions: actions, playsOpening: !hasShownSample
                )
                .transition(.opacity)
                .zIndex(1)
            case .locked:
                // Without a reason only for the moment in which the lock has gone and the sample has not come yet.
                lockedPage(lockReason ?? .trialEnded)
                    .notebookPage(pattern: .grid(offset: NotebookMetrics.homeGridOffset))
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
    }

    /// How the sheets that open over Home's picture keep their margins: even on both sides over the scene Home, the notebook's over the classic
    /// one, and for Settings and the paywall over both.
    private var sheetMargins: NotebookMargins { SceneHome.isChosen ? .even : .column }

    /// What the scene Home hands to Details with the readings, a sample day's included: Settings and the focus timer are the person's own.
    private var homeInDetails: HomeInDetails {
        HomeInDetails(
            layout: { date in homeLayout(at: date) }, startFocus: actions.startFocus,
            settingsClosed: {
                Task {
                    await model.load()
                    await readouts.load(drawnAt: drawnAt)
                }
            }
        )
    }

    private func lockedPage(_ reason: LockReason) -> some View {
        LockedHomePage(
            model: model, reason: reason, homeFrame: { date in homeFrame(at: date) }, homeLayout: { date in homeLayout(at: date) },
            mentionsWhoop: mentionsWhoop, noted: notedSegment, actions: actions,
            restore: { Task { await model.restorePurchases() } },
            openPaywallFromScene: { openSheet { model.requestPaywall(from: .sceneTap) } },
            openPaywallFromCard: { openSheet { model.requestPaywall(from: .locked) } },
            openIncludedFromCard: { openSheet { model.requestPaywall(from: .lockedIncluded) } }
        )
    }

    // MARK: - Which page stands on the scene Home (D-UI-25)

    /// The page that belongs there at this moment (`SceneHomePageKind`).
    private var wantedPage: SceneHomePageKind {
        let chrome: SceneChromeState = model.chrome
        return SceneHomePageKind.resolve(
            isLookingAround: environment.homePreferences.isLookingAround, isLocked: lockReason(under: chrome) != nil,
            isKnown: model.hasReadPicture && !chrome.isPendingEntitlement, comesFromSample: sampleDays.shown != nil,
            hasPicture: model.hasSettledSnapshot, isInSession: model.isSessionActive
        )
    }

    /// The page that is drawn: where the sample comes or goes, the one `turnPage` has turned to; between the person's own page and the
    /// locked one there is nothing to turn.
    private var standingPage: SceneHomePageKind {
        let wanted: SceneHomePageKind = wantedPage
        guard let shownPage, shownPage == .sample || wanted == .sample else { return wanted }
        return shownPage
    }

    /// What `turnPage` goes by.
    private struct PageAsk: Equatable {
        let page: SceneHomePageKind
        let hasPicture: Bool
        let isCovered: Bool
    }

    private var pageAsk: PageAsk {
        PageAsk(page: wantedPage, hasPicture: model.hasSettledSnapshot, isCovered: otherSheetPresented || model.endSheet != nil)
    }

    /// Turns to the page that belongs there, as `SceneHomePageKind.change` says: the first one is simply there; the person's own first
    /// picture is let in when nothing covers it. Run again whenever one of `ask`'s parts changes, the run before cancelled.
    private func turnPage(_ ask: PageAsk) async {
        guard let shownPage else {
            stand(on: ask.page)
            return
        }
        guard let change = shownPage.change(to: ask.page, hasPicture: ask.hasPicture, isCovered: ask.isCovered) else { return }
        if change == .reveal {
            // A sheet that has just been closed is still on its way down.
            do {
                try await Task.sleep(for: HomePictureCover.delay)
            } catch {
                return
            }
        }
        withAnimation(pageAnimation(of: change)) {
            stand(on: ask.page)
        }
    }

    private func stand(on page: SceneHomePageKind) {
        shownPage = page
        guard page == .sample else { return }
        hasShownSample = true
        // What a link is about belongs to the person's own Home.
        askedPart = nil
    }

    private func pageAnimation(of change: SceneHomePageKind.Change) -> Animation? {
        guard motion != .still else { return nil }
        switch change {
        case .reveal where motion == .full: return NotebookMotion.Sample.ownDay.animation
        case .reveal, .fade: return NotebookMotion.Sample.pageChange.animation
        case .cut: return nil
        }
    }

    /// The sample lies under the page that comes over it and stays whole until that one covers it, as one sample's picture does for the
    /// next (`HomeScenePage.sampleTransition`): two half-clear pages would let the paper through. It comes whole too: the page that gives
    /// way to it fades out above it.
    private var sampleTransition: AnyTransition {
        guard motion != .still else { return .identity }
        let covered: Animation = Animation.linear(duration: 0.01).delay(NotebookMotion.Sample.ownDay.duration)
        return .asymmetric(insertion: .identity, removal: AnyTransition.opacity.animation(covered))
    }

    // MARK: - The sample day

    private var samplePage: some View {
        SampleHomeScreen(place: .home, days: sampleDays, status: sampleStatus, actions: sampleActions)
    }

    /// Where the person's own day is, said over the sample; nil while Health is put off, a sheet without an answer included
    /// (`AppEnvironment.isHealthPutOff`): then "Use my data" stands there. The probe reads Apple Watch nights alone, so for WHOOP's it has
    /// nothing to say; until it has answered it is still looking.
    private var sampleStatus: SampleStatus? {
        let chrome: SceneChromeState = model.chrome
        let outlook: FirstPictureOutlook? = environment.nightSource == .whoop ? nil : model.firstPicture ?? .checking
        return SampleStatus.make(
            isHealthAsked: !environment.isHealthPutOff, chrome: chrome, outlook: outlook, fill: model.backfillFill(under: chrome)
        )
    }

    /// The sample stands in for a picture that is on its way.
    private var awaitsFirstPicture: Bool {
        shownPage == .sample && !environment.isHealthPutOff
    }

    /// "How do you feel?" is the person's own, on their own models: a check-in given over the sample is stored with what their own Home would
    /// have shown, never with the sample's sky.
    private var sampleActions: SampleHomeScreen.Actions {
        SampleHomeScreen.Actions(
            useMyData: { openSheet { showsUseMyData = true } },
            openNeeds: { openSheet { showsNeeds = true } },
            openDestination: { destination in
                switch destination {
                case .setup: actions.openSetup()
                case .paywall: actions.openTrialPaywall()
                }
            },
            openDetail: { page in openSheet { sampleDetail = HomeDetailRoute(page: page) } },
            openDetails: { openSheet { showsSampleDetails = true } },
            checkIn: actions.checkIn
        )
    }

    /// "What do I need?" has closed: on to Settings where its button was the way out.
    private func needsDismissed() {
        guard checksHealthNext else {
            otherSheetDismissed()
            return
        }
        checksHealthNext = false
        openSheet {
            settingsRoute = .appleHealth
            showsSettings = true
        }
    }

    private var lockReason: LockReason? {
        lockReason(under: model.chrome)
    }

    /// The write time of the snapshot Home draws now (the readouts' load key, `HomeReadoutsModel.reloadIfChanged(drawnAt:)`).
    private var drawnAt: Date? {
        model.drawnSnapshot?.generatedAt
    }

    /// 锁定的原因（DEBUG 的 `-DVScreen locked` 不改权益，按「试用已结束」画；the purchase-free build has no lock to draw）。
    private func lockReason(under chrome: SceneChromeState) -> LockReason? {
        if case .locked(let reason) = chrome { return reason }
        #if DEBUG
        if DebugLaunchScreen.current == .locked, environment.purchasesAvailable { return .trialEnded }
        #endif
        return nil
    }

    /// 夜间来源是 WHOOP（运动那一句才提 WHOOP）。
    private var mentionsWhoop: Bool {
        readouts.nightSource == .whoop
    }

    /// 此刻首页画什么。时刻表的 `context.date` 是上一个排定时刻：空闲时每分钟排一次，刚按下「Start focus」的那一下它可能还在一分钟前
    ///（会话还没开始），所以取它与时钟里较晚的那个，按钮与会话条目当场换过来。The chrome is resolved once for the whole frame.
    /// The example is offered until the first settled picture (`ExampleEntry.offersOnHome`), on the classic Home alone.
    private func homeFrame(at scheduled: Date) -> HomeFrame {
        let date: Date = max(scheduled, environment.now())
        let chrome: SceneChromeState = model.chrome
        let panel: FocusPanelState? = panel(at: date, under: chrome)
        let homeAccess: HomeLayout.Access = access(under: chrome)
        let offersExample: Bool = !SceneHome.isChosen && ExampleEntry.offersOnHome(
            access: homeAccess, hasSettledSnapshot: model.hasSettledSnapshot, stage: HomeFrame.stage(of: panel)
        )
        return HomeFrame.make(
            scene: model, readouts: readouts, chrome: chrome, access: homeAccess, panel: panel, calendar: calendar, at: date,
            offersExample: offersExample
        )
    }

    /// The footer's layout alone (`HomeFooter`, on Home's text schedule, `HomeTextSchedule`): the access and the session's stage, without
    /// the readouts and the summary the rest of the frame reads.
    private func homeLayout(at scheduled: Date) -> HomeLayout.Layout {
        let date: Date = max(scheduled, environment.now())
        let chrome: SceneChromeState = model.chrome
        return HomeFrame.layout(scene: model, readouts: readouts, access: access(under: chrome), panel: panel(at: date, under: chrome))
    }

    /// The paywall sheet, as the model requests it. Never in the purchase-free build, where nothing locks and no trial ends.
    private var paywallPresented: Binding<Bool> {
        Binding {
            environment.purchasesAvailable && model.paywallRequested
        } set: { presented in
            model.paywallRequested = presented
        }
    }

    /// Opens Home's own check-in with the picture it draws at this moment as its exposure: from the scene Home the quick note, which leaves
    /// that picture in sight; from the classic one the full sheet, which covers it.
    private func openCheckIn() {
        checkInExposure = model.checkInExposure(at: environment.now())
        if SceneHome.isChosen {
            showsQuickNote = true
        } else {
            showsCheckIn = true
        }
    }

    /// The full check-in for the pages (`HomeDetailSheet.checkIn`), wherever Home's own foot has its button.
    private var pageCheckIn: (() -> CheckInOpening)? {
        guard homeLayout(at: environment.now()).showsCheckIn else { return nil }
        return { CheckInOpening(port: environment, exposure: model.checkInExposure(at: environment.now())) }
    }

    /// A sheet other than the session-end sheet is up or on its way (the example's full-screen cover counts as one, and so do the sample
    /// day's sheets).
    private var otherSheetPresented: Bool {
        paywallPresented.wrappedValue || showsSettings || showsCheckIn || showsQuickNote || showsNotebook || detail != nil || showsExample
            || samplePresents
    }

    private var samplePresents: Bool {
        sampleDetail != nil || showsSampleDetails || showsUseMyData || showsNeeds
    }

    /// Opens one of Home's other sheets (`open` sets its state) and tells the model in the same main-actor turn. Left to
    /// `onChange(of: otherSheetPresented)`, the model would hear of it only at the next view update: a session-end summary that a
    /// reload presented in between would reach SwiftUI in the same update as this sheet, and SwiftUI would show one of the two
    /// and leave the other's binding set. Read back from `otherSheetPresented`, so a paywall request in the purchase-free build,
    /// which presents nothing, holds nothing.
    private func openSheet(_ open: () -> Void) {
        open()
        model.otherSheetPresented = otherSheetPresented
    }

    /// Another sheet has closed: the model re-reads the session before it opens a held summary (`otherSheetDismissed()`).
    private func otherSheetDismissed() {
        Task { await model.otherSheetDismissed() }
    }

    /// The mark "not feeling well" may have been set in it, or taken back: the pages say so at once.
    private func checkInDismissed() {
        otherSheetDismissed()
        Task { await readouts.loadUnwellMark() }
    }

    /// What Home's sheets leave of its picture.
    private var sheetCover: HomeSheetCover {
        HomeSheetCover.resolve(
            otherSheetPresented: otherSheetPresented, quickNotePresented: showsQuickNote, endSheetPresented: model.endSheet != nil,
            endSheetAtFullHeight: endSheetAtFullHeight
        )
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

    // MARK: - 动作

    private var actions: HomeActions {
        HomeActions(
            openSettings: {
                openSheet {
                    settingsRoute = nil
                    showsSettings = true
                }
            },
            openSetup: { openSheet { openSettings(for: model.chrome) } },
            openTrialPaywall: { openSheet { model.requestPaywall(from: .settings) } },
            // Locked, Start focus requests the paywall (no suspension before it, so the model hears of it in the same turn).
            startFocus: {
                Task {
                    await model.startFocus()
                    model.otherSheetPresented = otherSheetPresented
                }
            },
            endFocus: { Task { await model.endFocus() } },
            checkIn: { openSheet { openCheckIn() } },
            toggleNotes: {
                // Folding is quicker than unfolding (`Paper.fold`); the rows arrive one after another once they are on the page.
                withAnimation(motion.movement(NotebookMotion.Paper.fold.animation)) {
                    notesUnfold.toggle()
                }
            },
            openDetail: { page in openSheet { detail = HomeDetailRoute(page: page) } },
            rateSegment: { prompt, rating, walk in
                notedSegment = NotedSegment(walk: walk, rating: rating)
                Task { await model.rateSegment(prompt, rating: rating) }
            },
            seeExample: { openSheet { showsExample = true } },
            notesRowsAppeared: { notesUnfold.rowsAppeared() },
            openNotebook: { openSheet { showsNotebook = true } },
            remindOfWalks: {
                Task {
                    // Refused in the system settings: only the person can allow them again, there.
                    if await model.remindOfWalks() == .refused, let url = URL.notificationSettings { openURL(url) }
                }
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

    /// 组件的深链（`longroad://scene`，根视图收下的，`OpenedLinks`）落在这一屏：收起叠在上面的设置页与详情页（方法页在设置页的导航栈里，
    /// 一起收起），回到首页。
    /// The example closes too: the link means the person's own Home. While the widget says a line of its own, its link names what the line
    /// is about (`longroad://scene?answer=recovery`, D-UI-25), and over the scene Home the page that explains it opens (D-UI-29); the
    /// classic Home is simply there, and so is a sample day, whose pages are not the person's.
    private func follow(_ link: AppLink) {
        switch link {
        case .scene:
            showHome()
        case .answer(let part):
            showHome()
            if SceneHome.isChosen, standingPage == .own { askedPart = part }
        case .whoopCallback, .unknown:
            // Never kept (`OpenedLinks.opened(_:)`).
            break
        }
    }

    /// What `openAskedPage` goes by.
    private struct LinkAsk: Equatable {
        let part: ScenePart?
        /// Home's readings are read, and no sheet lies over it.
        let isFree: Bool
    }

    private var linkAsk: LinkAsk {
        LinkAsk(part: askedPart, isFree: readouts.isLoaded && !otherSheetPresented && model.endSheet == nil)
    }

    /// Opens the page of the part a link is about: what the widget's line said, explained. A part that has no page here (the person, with
    /// body age off) leaves Home as it is, and so does a person who has opened something else before the page could come.
    private func openAskedPage(_ ask: LinkAsk) async {
        guard let part = ask.part, ask.isFree else { return }
        do {
            // A sheet the link has closed is still on its way down.
            try await Task.sleep(for: HomePictureCover.delay)
        } catch {
            if askedPart == part { askedPart = nil }
            return
        }
        askedPart = nil
        guard standingPage == .own, homeLayout(at: environment.now()).parts.contains(part) else { return }
        openSheet { detail = HomeDetailRoute(page: part.page) }
    }

    /// (The full check-in stays: an answer may be half given on it. The quick note holds none.)
    private func showHome() {
        showsSettings = false
        showsQuickNote = false
        detail = nil
        showsNotebook = false
        showsExample = false
        sampleDetail = nil
        showsSampleDetails = false
        showsUseMyData = false
        showsNeeds = false
    }

    #if DEBUG
    /// `-DVScreen` 直达（`DebugLaunchScreen`）：设置页、「How do you feel?」与详情页直接弹出；专注中 / 结束弹层经会话的公开入口真开
    ///（并结束）一场。`example` / `exampleRain` open the example over Home (its day: `ExampleHomeScreen`).
    private func runDebugLaunch() async {
        switch DebugLaunchScreen.current {
        case let screen? where screen.opensSettings:
            openSheet { showsSettings = true }
        case .checkIn:
            openSheet { openCheckIn() }
        case .focus, .firstFocus:
            if !model.isSessionActive { await model.startFocus() }
        case .sessionEnd:
            if !model.isSessionActive { await model.startFocus() }
            await model.endFocus()
        case .homeMore:
            notesUnfold = HomeNotesUnfold(isOpen: true)
        case .example, .exampleRain:
            openSheet { showsExample = true }
        case .notebook, .notebookWeek, .widgetOffer:
            openSheet { showsNotebook = true }
        case .firstRunNeeds:
            openSheet { showsNeeds = true }
        case let screen?:
            if let page = screen.detailPage { openSheet { detail = HomeDetailRoute(page: page) } }
        case nil:
            break
        }
    }
    #endif
}
