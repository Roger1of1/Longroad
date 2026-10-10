import AppCore
import FocusSession
import Foundation
import Ingestion
import Observation
import os
import SceneEngine
import VitalsCore

/// 主场景屏的模型（阶段 6 Task 9；规格 10.5、10.6 app 屏）。由 app target 里的旧模型迁来（裁定 R-P6-1），经端口读写组合根。
///
/// - **画面**（裁定 R-P6-6，美术接缝）：只读最新一行 `SceneSnapshot`，`parameters(at:)` 给那一刻的**语义参数**（关键帧相位恒 0，
///   `SceneScreenFrame`）；屏幕按 `SceneSchedule`（快照的转换时刻 ∪ 每分钟）取，肢体动画的时钟归渲染器。
/// - **叠层行**（裁定 R-P6-22）：`chrome` 每次从端口与自身状态现取输入、交纯函数 `SceneChrome.resolve`——权益、WHOOP、档案一变，
///   读它的视图就跟着变，不靠谁记得刷新。锁定独占；未判定（R-P6-23）不提示、点按是空操作，画面按访问缓存预判。
/// - **手势**：经 `GestureArbiter` 定成动作；锁定时单击场景开付费墙（不调仲裁、不开会话），未判定时点按是空操作。动作只调专注端口
///  （开始 / 结束 / 自评）；开始之前再问一次端口是否放行新会话（R-P5-B6：锁定或删除进行中不开）。
/// - **会话面板**（Task 10）：`panel(at:)` 给段名、计时与三档读法、走动段的分段自评条（`FocusPanelState`）。锁定时进行中的会话照样
///   显示面板、可结束、可自评（R-P6-9；新会话不开由上面挡）；只有权益未判定的那几秒不显示。分段自评条点一次即在本地收起（不回读是否
///   已评，首击为准由 `segmentRated` 保证），设置里关掉自评时不出（与走动通知不带自评动作同一个开关，阶段 7 裁定 R-P7-B2）。
/// - **落点卡片**（裁定 R-P6-12）：`load()` 从端口取走点开通知留下的落点；锁定时直接丢弃（不留到解锁之后），未判定时先留在端口里。
///   有用 / 无关记一次反馈后收起，关闭不记。
/// - **刷新**：屏幕出现时 `load()`，此后 `keepFresh()` 每 60 秒重读一次（观察者与后台刷新写的新快照不会通知这一屏），
///   `sceneRevision` 变了 `reloadIfSceneChanged()` 立即重读（现有行为，留在模型里）。
///
/// 模型不出字：叠层只给语义枚举，视图 `switch` 成目录键；后端句子（结束弹层的成本句、年龄行的读法）按注入的 `language` 渲染。
/// 时钟与等待都可注入（`now`、`sleep`），测试不读真时钟。
@Observable @MainActor
public final class SceneScreenModel {
    /// 「再点一下取消」之外的临时提示停留多久（秒）。
    // 裁定值，规格未给：沿用改前 app 屏的 3 秒（与年龄行同长，一句短话读得完）。（2026-09-24）
    public static let noticeDuration: TimeInterval = 3
    /// 每隔多久重读一次快照（秒）：观察者与后台刷新写的新快照不会通知这一屏（挂起时进程不跑，这个循环也不跑）。
    // 裁定值，规格未给：沿用改前 app 屏的每分钟一次（与 `SceneRenderingConstants.Animation.parameterRefreshInterval` 同长）。（2026-09-23）
    public static let reloadInterval: TimeInterval = 60

    /// 最新场景快照；nil = 库里还没有（首次启动、还没结算过）。锁定时也照读，但不画（`drawnSnapshot`）。
    public private(set) var snapshot: SceneSnapshot?
    /// 当前会话（进行中，或刚结束、仍在收尾保留期内）。
    public private(set) var session: FocusSessionState?
    /// 点小人后年龄行显示到何时（3 秒，`SceneConstants.Scene.ageLineDuration`）。
    public private(set) var ageLineVisibleUntil: Date?
    /// 会话结束的成本句 + 自评弹层。
    public var endSheet: SessionEndSummary?
    /// 付费墙要弹出（锁定时单击场景、锁定叠层的主按钮、试用将尽那一句）；视图收起时置回 false。
    public var paywallRequested = false
    /// 这一次付费墙从哪里打开（`requestPaywall(from:)` 记下）。
    public private(set) var paywallEntryPoint: PaywallEntryPoint = .sceneTap

    /// 最新一行快照是不是还没有任何结算时写的（T36；例外 E3）。没有快照为 false。
    public private(set) var snapshotIsUnsettled = false
    /// 首次回填的进度记录（例外 E3：只在没有已结算的快照时读；首跑那一句与下面的细线用它，A11）；有已结算的快照后为 nil。
    public private(set) var backfillProgress: BackfillProgress?
    /// 单击场景后「待开始读书」的那一下点击时刻：1.5 秒取消窗（规格 10.5）。
    private var pendingStartAt: Date?
    /// 临时提示与它显示到何时。
    private var shownNotice: SceneNotice?
    private var noticeUntil: Date?
    /// 从端口取来的落点（`landing` 只在放行时给出）。
    private var heldLanding: NotificationLanding?
    /// 本进程里在 app 内点过的分段自评条（会话, 读段）：点一次即收起；同一条再点（连点、两个 Task 交错）不再写。
    private var ratedSegmentPrompts: Set<SegmentRatingPrompt> = []

    @ObservationIgnored private let scenePort: any ScenePort
    @ObservationIgnored private let focusPort: any FocusPort
    @ObservationIgnored private let entitlementPort: any EntitlementPort
    @ObservationIgnored private let whoopPort: any WhoopConnectionPort
    @ObservationIgnored private let healthPort: any HealthAccessPort
    @ObservationIgnored private let settingsPort: any SettingsPort
    @ObservationIgnored private let language: CopyLanguage
    @ObservationIgnored private let clock: @Sendable () -> Date
    @ObservationIgnored private let sleep: @Sendable (TimeInterval) async -> Void
    /// 上一次 `load()` 时端口的 `sceneRevision`。
    @ObservationIgnored private var loadedRevision: Int?
    /// 进行中的等待（测试用 `@testable` 等它们走完）。
    @ObservationIgnored var pendingStartTask: Task<Void, Never>?
    @ObservationIgnored var noticeTask: Task<Void, Never>?
    @ObservationIgnored var ageLineTask: Task<Void, Never>?
    /// 本进程里已经弹过（或关掉）的收尾弹层：同一场不反复补弹。
    @ObservationIgnored private var presentedSummaries: Set<UUID> = []
    /// 此刻弹着的那一场（弹层关掉时记进跳过自评的记忆）。
    @ObservationIgnored private var presentedSummaryID: UUID?
    @ObservationIgnored private let logger = Logger(subsystem: "com.longroad.app", category: "scene-screen")

    /// `now`：此刻（缺省真时钟）；`sleep`：等待若干秒（缺省 `Task.sleep`，任务取消时提前返回）。
    public init(
        scene: any ScenePort,
        focus: any FocusPort,
        entitlement: any EntitlementPort,
        whoop: any WhoopConnectionPort,
        health: any HealthAccessPort,
        settings: any SettingsPort,
        language: CopyLanguage,
        now: @escaping @Sendable () -> Date = { Date() },
        sleep: @escaping @Sendable (TimeInterval) async -> Void = { seconds in try? await Task.sleep(for: .seconds(seconds)) }
    ) {
        scenePort = scene
        focusPort = focus
        entitlementPort = entitlement
        whoopPort = whoop
        healthPort = health
        settingsPort = settings
        self.language = language
        clock = now
        self.sleep = sleep
    }

    // MARK: - 叠层与画面

    /// 叠层行此刻显示什么（第 3.3 节的表）。
    public var chrome: SceneChromeState {
        SceneChrome.resolve(chromeInputs(at: clock()))
    }

    /// 叠层的输入：权益、缓存（只在未判定时读）、WHOOP 与夜间来源、档案、回填、快照此刻的字幕行。
    func chromeInputs(at date: Date) -> SceneChromeInputs {
        let state = entitlementPort.entitlement
        return SceneChromeInputs(
            entitlement: state,
            cachedEntitlement: state == nil ? entitlementPort.cachedEntitlement() : nil,
            now: date,
            pendingStart: pendingStartAt != nil,
            notice: activeNotice(at: date),
            whoopState: whoopPort.whoopState,
            nightSource: whoopPort.nightSource,
            needsProfile: healthPort.needsProfile,
            backfillPhase: backfillProgress?.phase,
            hasSettledSnapshot: hasSettledSnapshot,
            subtitle: snapshot.map { SceneTimelineBuilder.parameters(at: date, snapshot: $0).subtitle } ?? ""
        )
    }

    /// 库里有已结算的快照（首跑看它，例外 E3）。
    public var hasSettledSnapshot: Bool {
        snapshot != nil && !snapshotIsUnsettled
    }

    /// 首跑「回填中」那一句下面的细线填到哪（0…1，A11）：只在叠层是 `.firstRun(.fetchingHistory)` 时给，其余 nil（不画线）。
    /// 不出数字：旁白读 `ProgressBucket.bucket(fraction:)` 的三档词。
    public var backfillFill: Double? {
        guard chrome == .firstRun(.fetchingHistory), let backfillProgress else { return nil }
        return BackfillFill.fraction(backfillProgress)
    }

    /// 今天一行页边的小标（`today` / `now`；锁定与权益未判定时没有这一行）。
    public var todayLineLabel: TodayLineLabel.Kind? {
        TodayLineLabel.kind(chrome.todayLine)
    }

    /// 屏幕要画的快照（时刻表、计时细线、年龄行都从它来）：锁定与「未判定且预判锁定」时为 nil——绝不画上次的场景（R-P5-B6）。
    public var drawnSnapshot: SceneSnapshot? {
        chrome.drawsLastScene ? snapshot : nil
    }

    /// 时刻 `date` 的语义参数（关键帧相位恒 0，肢体动画由渲染器自己驱动）。锁定与预判锁定时是线稿，小人不跟会话。
    public func parameters(at date: Date) -> SceneParameters {
        guard chrome.drawsLastScene else {
            return SceneScreenFrame.noDataParameters(at: date, session: nil, pendingReadingStart: false)
        }
        let pending = pendingStartAt != nil
        guard let snapshot else {
            // 还没结算过：线稿，但小人跟着进行中的会话坐下读书 / 起跑 / 走动段走。
            return SceneScreenFrame.noDataParameters(at: date, session: session, pendingReadingStart: pending)
        }
        return SceneScreenFrame.parameters(snapshot: snapshot, at: date, pendingReadingStart: pending)
    }

    /// 专注中的会话面板（段名、计时、三档读法、走动段的分段自评条）；没有进行中的会话为 nil。
    /// 锁定时照样给（R-P6-9：进行中的会话可结束、可自评）；权益未判定时不给（R-P6-23：判定之前不放出会话）。
    /// 分段自评条在设置里关掉自评、或这一条已在 app 里点过时收起。
    public func panel(at date: Date) -> FocusPanelState? {
        guard !chrome.isPendingEntitlement, let session, let panel = FocusPanelState.make(session: session, at: date) else { return nil }
        guard let prompt = panel.segmentRating else { return panel }
        let asks = settingsPort.preferences.selfRatingEnabled && !ratedSegmentPrompts.contains(prompt)
        return asks ? panel : panel.withoutSegmentRating
    }

    /// 点开通知留下的落点卡片；锁定与未判定时不显示。
    public var landing: NotificationLanding? {
        chrome.admitsInteraction ? heldLanding : nil
    }

    /// 底部的 Open WHOOP 入口只在生效的夜间来源是 WHOOP 时出现（附录 C 裁定 R-P6-36）；Open Health 一直在。
    public var showsWhoopLink: Bool {
        whoopPort.nightSource == .whoop
    }

    /// 底部两个入口：锁定叠层独占时不显示。
    public var showsBottomLinks: Bool {
        !chrome.isLocked
    }

    public var isSessionActive: Bool {
        session.map { !$0.isEnded } ?? false
    }

    /// 年龄行的文字（快照里按语言渲染好的那一行；画面上唯一的年龄数字）。不画快照时为空。
    public var ageLineText: String {
        drawnSnapshot?.base.ageLine ?? ""
    }

    public func showsAgeLine(at date: Date) -> Bool {
        SceneScreenFrame.showsAgeLine(
            visibleUntil: ageLineVisibleUntil, at: date, hidden: settingsPort.preferences.effectivelyHidesAgeLine, text: ageLineText
        )
    }

    // MARK: - 读

    /// 重读最新快照（与它是不是未结算时写的）、首跑状态与当前会话；取走落点；在别处结束、还没自评的会话在保留期内补弹一次。
    /// 回填进度只在没有已结算的快照时读（首跑才用；例外 E3：未结算的快照照样读，T36 之后首跑时多半已经有一张）。
    public func load() async {
        loadedRevision = scenePort.sceneRevision
        do {
            snapshot = try await scenePort.latestSceneSnapshot()
            snapshotIsUnsettled = try await scenePort.latestSceneSnapshotIsUnsettled()
        } catch {
            logger.error("读取场景快照失败：\(String(describing: error), privacy: .public)")
        }
        if hasSettledSnapshot {
            backfillProgress = nil
        } else {
            backfillProgress = await scenePort.backfillProgress()
        }
        await refreshSession()
        takeLanding()
        presentPendingSummaryIfNeeded()
    }

    /// `sceneRevision` 变了（触发 2 结算并刷新了场景）才重读。
    public func reloadIfSceneChanged() async {
        guard scenePort.sceneRevision != loadedRevision else { return }
        await load()
    }

    /// 屏幕在时一直跑：每 `reloadInterval` 秒重读一次；任务取消即停。
    public func keepFresh() async {
        while !Task.isCancelled {
            await sleep(Self.reloadInterval)
            guard !Task.isCancelled else { return }
            await load()
        }
    }

    private func refreshSession() async {
        do {
            session = try await focusPort.currentSession()
        } catch {
            logger.error("读取当前会话失败：\(String(describing: error), privacy: .public)")
        }
    }

    /// 锁定：落点直接丢弃（R-P6-12：不留到解锁之后）；未判定：留在端口里，判定之后的下一次读取再取；放行：取走。
    private func takeLanding() {
        let state = chrome
        if state.isLocked {
            heldLanding = nil
            if scenePort.pendingLanding != nil { scenePort.consumeLanding() }
            return
        }
        guard !state.isPendingEntitlement, let pending = scenePort.pendingLanding else { return }
        scenePort.consumeLanding()
        heldLanding = pending
    }

    private func presentPendingSummaryIfNeeded() {
        let at = clock()
        guard endSheet == nil,
              let pending = SessionEndSummary.pending(
                  state: session, at: at, selfRatingEnabled: settingsPort.preferences.selfRatingEnabled,
                  dismissed: focusPort.ratingMemory.dismissedSessionIDs(at: at), language: language
              ),
              !presentedSummaries.contains(pending.sessionID) else { return }
        present(pending)
    }

    private func present(_ summary: SessionEndSummary) {
        presentedSummaries.insert(summary.sessionID)
        presentedSummaryID = summary.sessionID
        endSheet = summary
    }

    /// 收尾弹层收起（跳过、划掉、「好」，或自评后收起）：记进 App Group，保留期内重开 app 不再补弹这一场。
    /// 自评过的那场本来就不会再弹，记下无害。
    public func endSheetDismissed() {
        guard let id = presentedSummaryID else { return }
        presentedSummaryID = nil
        focusPort.ratingMemory.rememberDismissal(of: id, at: clock())
    }

    // MARK: - 手势

    /// 一次已定的点击（单击要等双击窗过了才到这里，SwiftUI 的仲裁）。锁定 → 付费墙；未判定 → 空操作。
    public func tap(_ kind: TapKind, onFigure: Bool) async {
        let state = chrome
        if state.isPendingEntitlement { return }
        if state.isLocked {
            requestPaywall(from: .sceneTap)
            return
        }
        let action = GestureArbiter.action(
            tap: kind, onFigure: onFigure, sessionActive: isSessionActive, pendingStartAt: pendingStartAt, now: clock()
        )
        await handle(action)
    }

    private func handle(_ action: GestureArbiter.Action) async {
        switch action {
        case .none:
            return
        case .showAgeLine:
            showAgeLine()
        case .startReading:
            beginPendingReadingStart()
        case .cancelStartReading:
            cancelPendingReadingStart()
        case .startExercise:
            await start(.exercise)
        case .endSession:
            await endSession()
        }
    }

    /// 付费墙从 `entryPoint` 打开（锁定叠层的主按钮 `.locked`、锁定时单击场景 `.sceneTap`、试用将尽那一句 `.settings`）。
    public func requestPaywall(from entryPoint: PaywallEntryPoint) {
        paywallEntryPoint = entryPoint
        paywallRequested = true
    }

    /// 小人的「显示年龄」无障碍动作：与点小人同一个显示，返回要公告的那一句（视图发无障碍公告）——读屏用户不必在 3 秒里摸到叠层。
    /// 隐藏或还没有年龄行时公告如实说（`AgeLineSpeech.announcement`）。
    public func showAgeLineForAccessibility() -> String {
        showAgeLine()
        return AgeLineSpeech.announcement(
            ageLine: ageLineText, hidden: settingsPort.preferences.effectivelyHidesAgeLine, language: language
        )
    }

    private func showAgeLine() {
        guard !settingsPort.preferences.effectivelyHidesAgeLine, !ageLineText.isEmpty else { return }
        ageLineVisibleUntil = clock().addingTimeInterval(SceneConstants.Scene.ageLineDuration)
        ageLineTask?.cancel()
        let sleep = self.sleep
        ageLineTask = Task { [weak self] in
            await sleep(SceneConstants.Scene.ageLineDuration)
            guard !Task.isCancelled else { return }
            self?.ageLineVisibleUntil = nil
        }
    }

    /// 单击场景：小人起身走向岩台，1.5 秒后真开始读书；其间再点一下即取消（规格 10.5）。等待本身就是计时器：等完仍是同一次待开始就提交。
    private func beginPendingReadingStart() {
        let tappedAt = clock()
        pendingStartAt = tappedAt
        pendingStartTask?.cancel()
        let sleep = self.sleep
        pendingStartTask = Task { [weak self] in
            await sleep(FocusConstants.sitDownCancelWindow)
            guard !Task.isCancelled else { return }
            await self?.commitPendingReadingStart(tappedAt: tappedAt)
        }
    }

    private func cancelPendingReadingStart() {
        pendingStartTask?.cancel()
        pendingStartTask = nil
        pendingStartAt = nil
    }

    private func commitPendingReadingStart(tappedAt: Date) async {
        guard pendingStartAt == tappedAt else { return }
        pendingStartAt = nil
        await start(.reading)
    }

    // MARK: - 会话（也是 App Shortcuts 与组件之外的入口）

    /// 开始一场专注。锁定 → 付费墙；未判定 → 空操作；端口不放行（锁定或删除进行中）→ 「没能开始」。
    public func start(_ kind: FocusKind) async {
        let state = chrome
        if state.isPendingEntitlement { return }
        if state.isLocked {
            requestPaywall(from: .sceneTap)
            return
        }
        guard await focusPort.allowsNewFocusSessions() else {
            logger.notice("此刻不放行新会话（锁定或删除进行中），不开始")
            show(.startFailed)
            return
        }
        do {
            session = try await focusPort.startFocus(kind)
        } catch AppCoreError.sessionAlreadyActive {
            await refreshSession()
        } catch {
            logger.error("开始会话失败：\(String(describing: error), privacy: .public)")
            show(.startFailed)
        }
        await load()
    }

    /// 本人结束（锁定时也能结束进行中的会话，R-P6-9）。
    public func endSession() async {
        do {
            if let ended = try await focusPort.endFocus() {
                session = ended.state
                present(SessionEndSummary.make(
                    state: ended.state, cost: ended.cost, selfRatingEnabled: settingsPort.preferences.selfRatingEnabled, language: language
                ))
            }
        } catch {
            logger.error("结束会话失败：\(String(describing: error), privacy: .public)")
            show(.endFailed)
        }
        await load()
    }

    /// 一次点击的自评（规格 10.5），点完就收起弹层（锁定时也能评，R-P6-9）。
    public func rate(_ rating: SelfRating) async {
        endSheet = nil
        do {
            try await focusPort.rateSession(rating)
        } catch {
            logger.error("自评写入失败：\(String(describing: error), privacy: .public)")
            show(.ratingNotSaved)
        }
        await refreshSession()
    }

    /// 走动段的分段自评（裁定 R-P6-11）：对象是自评条画出来时对着的那个读段（`prompt`，视图原样交回），点一次即收起；同一条再点不再写
    ///（首击为准；跨入口的重复由 `segmentRated` 保证）。锁定时也能评（R-P6-9）。
    public func rateSegment(_ prompt: SegmentRatingPrompt, rating: SelfRating) async {
        guard ratedSegmentPrompts.insert(prompt).inserted else { return }
        await focusPort.rateSegment(sessionID: prompt.sessionID, readingIndex: prompt.readingIndex, rating: rating)
    }

    /// 锁定叠层的「恢复购买」：结果经权益的转换回调到端口的 `entitlement`，叠层随之消失；失败只记日志。
    /// 锁定叠层「恢复购买」没恢复到：连不上 App Store（`storeUnavailable`），或恢复完仍锁定（`restoreFoundNothing`）。叠层独占、
    /// 临时提示行不显示，视图用提示框说（与付费墙同一说法，`PaywallFailure`；阶段 6 收口跟进）。恢复到了为 nil，叠层随权益自己消失。
    public private(set) var restoreFailure: PaywallFailure?

    /// 提示框的绑定：关掉即清掉。
    public var isShowingRestoreFailure: Bool {
        get { restoreFailure != nil }
        set {
            if !newValue { restoreFailure = nil }
        }
    }

    public func restorePurchases() async {
        restoreFailure = nil
        do {
            try await entitlementPort.restorePurchases()
        } catch {
            logger.error("恢复购买失败：\(String(describing: error), privacy: .public)")
            restoreFailure = .storeUnavailable
            return
        }
        // 组合根的恢复等转换回调写好权益再返回（T4），此刻的权益就是恢复的结果。
        if LockPresentation.reason(for: entitlementPort.entitlement) != nil {
            restoreFailure = .restoreFoundNothing
        }
    }

    // MARK: - 落点

    /// 有用 / 无关：先收起（重复点按不再记），再记一次反馈。
    public func landingFeedback(useful: Bool) async {
        guard let landing = heldLanding else { return }
        heldLanding = nil
        await scenePort.recordNotificationFeedback(notificationID: landing.notificationID, useful: useful)
    }

    /// 关闭：收起，不记反馈。
    public func dismissLanding() {
        heldLanding = nil
    }

    // MARK: - 临时提示

    private func show(_ notice: SceneNotice) {
        shownNotice = notice
        let duration = Self.noticeDuration
        noticeUntil = clock().addingTimeInterval(duration)
        noticeTask?.cancel()
        let sleep = self.sleep
        noticeTask = Task { [weak self] in
            await sleep(duration)
            guard !Task.isCancelled else { return }
            self?.shownNotice = nil
            self?.noticeUntil = nil
        }
    }

    /// 还在显示期内的提示（按注入的时钟，到点即不算，不必等清掉它的那个任务）。
    private func activeNotice(at date: Date) -> SceneNotice? {
        guard let shownNotice, let noticeUntil, date < noticeUntil else { return nil }
        return shownNotice
    }
}
