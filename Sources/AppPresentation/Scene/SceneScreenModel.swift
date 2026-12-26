import AppCore
import FocusSession
import Foundation
import Ingestion
import Insights
import Observation
import os
import SceneEngine
import VitalsCore

/// 主场景屏的模型（阶段 6 Task 9；规格 10.5、10.6 app 屏）。由 app target 里的旧模型迁来（裁定 R-P6-1），经端口读写组合根。
///
/// - **画面**（裁定 R-P6-6，美术接缝）：只读最新一行 `SceneSnapshot`，`parameters(at:under:)` 给那一刻的**语义参数**（关键帧相位恒 0，
///   `SceneScreenFrame`）；屏幕按 `SceneSchedule`（快照的转换时刻 ∪ 每分钟）取，肢体动画的时钟归渲染器。
/// - **今天一行**（裁定 R-P6-22）：`chrome` 每次从端口与自身状态现取输入、交纯函数 `SceneChrome.resolve`——权益、WHOOP、档案一变，
///   读它的视图就跟着变，不靠谁记得刷新。锁定独占；未判定（R-P6-23）不提示、点按是空操作，画面按访问缓存预判。
/// - **开始与结束**（Field Notebook，A1，例外 E1）：首页只有一颗专注按钮（"Focus 40 min", `focusMinutes`），会话中原地变「End focus」——`startFocus()` /
///   `endFocus()`。按下即开始（D-UI-10 第 2 条：没有 1.5 秒的取消窗），类型由会话服务按此刻的识别结果定（`FocusPort.startFocus()`）。
///   锁定时开始请求付费墙、未判定时是空操作；开始之前再问一次端口是否放行新会话（R-P5-B6：锁定或删除进行中不开）。单击 / 双击画面、
///   点小人看年龄行都删了（A1、A4）：身体年龄在首页的读数条目里（`HomeReadoutsModel`）。
/// - **会话条目**（Task 10）：`panel(at:under:)` 给段名、计时与三档读法、走动段的分段自评条（`FocusPanelState`）。锁定时进行中的会话照样
///   显示面板、可结束、可自评（R-P6-9；新会话不开由上面挡）；只有权益未判定的那几秒不显示。分段自评条点一次即在本地收起（不回读是否
///   已评，首击为准由 `segmentRated` 保证），设置里关掉自评时不出（与走动通知不带自评动作同一个开关，阶段 7 裁定 R-P7-B2）。
/// - **落点卡片**（裁定 R-P6-12）：`load()` 从端口取走点开通知留下的落点；锁定时直接丢弃（不留到解锁之后），未判定时先留在端口里。
///   有用 / 无关记一次反馈后收起，关闭不记。
/// - **刷新**：屏幕出现时 `load()`，此后 `keepFresh()` 每 60 秒重读一次（观察者与后台刷新写的新快照不会通知这一屏），
///   `sceneRevision` 变了 `reloadIfSceneChanged()` 立即重读（现有行为，留在模型里）。
///
/// 模型不出字：今天一行只给语义枚举，视图 `switch` 成目录键；后端句子（结束弹层的结束句）按注入的 `language` 渲染。
/// 时钟与等待都可注入（`now`、`sleep`），测试不读真时钟。
@Observable @MainActor
public final class SceneScreenModel {
    /// 临时提示（没能开始、没能结束、自评没记上）停留多久（秒）。
    // 裁定值，规格未给：沿用改前 app 屏的 3 秒（一句短话读得完）。（2026-09-24）
    public static let noticeDuration: TimeInterval = 3
    /// 每隔多久重读一次快照（秒）：观察者与后台刷新写的新快照不会通知这一屏（挂起时进程不跑，这个循环也不跑）。
    // 裁定值，规格未给：沿用改前 app 屏的每分钟一次（与 `SceneRenderingConstants.Animation.parameterRefreshInterval` 同长）。（2026-09-23）
    public static let reloadInterval: TimeInterval = 60
    /// How often the sample day's status asks how far the person's own first picture is (seconds): as on the tour's last page, often
    /// enough that the rule moves (`followFirstPicture()`).
    public static let firstPictureRefreshInterval: TimeInterval = OnboardingModel.firstPictureRefreshInterval

    /// 最新场景快照；nil = 库里还没有（首次启动、还没结算过）。锁定时也照读，但不画（`drawnSnapshot`）。
    public private(set) var snapshot: SceneSnapshot?
    /// 当前会话（进行中，或刚结束、仍在收尾保留期内）。
    public private(set) var session: FocusSessionState?
    /// 会话结束的结束句 + 自评弹层。
    public var endSheet: SessionEndSummary?
    /// Another of Home's sheets is up (settings, check-in, a detail page, the paywall, the example); the view keeps this current.
    /// SwiftUI shows one sheet at a time and drops a second one, so a session-end summary that arrives meanwhile (a reload after
    /// a session ended in a widget, a Shortcut or on its own, or an End focus that returns late) is held, and opens once that
    /// sheet has closed (`otherSheetDismissed()`). The view sets it in the same main-actor turn as it opens a sheet, not at the
    /// next view update, so that a summary presented in between is held rather than reaching SwiftUI alongside that sheet.
    @ObservationIgnored public var otherSheetPresented = false
    /// 付费墙要弹出（锁定时点画、锁定卡的主按钮与「What's included」、试用将尽那一句）；视图收起时置回 false。
    public var paywallRequested = false
    /// 这一次付费墙从哪里打开（`requestPaywall(from:)` 记下）。
    public private(set) var paywallEntryPoint: PaywallEntryPoint = .sceneTap

    /// 最新一行快照是不是还没有任何结算时写的（T36；例外 E3）。没有快照为 false。
    public private(set) var snapshotIsUnsettled = false
    /// The store has been asked for the picture once: until then an absent one means "not read yet", not "none"
    /// (`SceneHomePageKind`).
    public private(set) var hasReadPicture = false
    /// 首次回填的进度记录（例外 E3：只在没有已结算的快照时读；首跑那一句与下面的细线用它，A11）；有已结算的快照后为 nil。
    public private(set) var backfillProgress: BackfillProgress?
    /// What the first day holds (UI plan lane 3, `FirstPictureOutlook`), read with the backfill's progress while there is no
    /// settled snapshot: Home's first-run page and line say the same as the onboarding's last page from it. nil with a settled
    /// snapshot, and while the probe cannot answer (Home then says what it says without a history).
    public private(set) var firstPicture: FirstPictureOutlook?
    /// The minutes the focus button names ("Focus 40 min", D-UI-25; `FocusPort.focusMinutes`): the length the next session's first
    /// stretch will have. nil before the first read and while a workout is recognised: the button then says "Start focus".
    public private(set) var focusMinutes: Int?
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
    /// 进行中的等待（测试用 `@testable` 等它走完）。
    @ObservationIgnored var noticeTask: Task<Void, Never>?
    /// 本进程里已经弹过（或关掉）的收尾弹层：同一场不反复补弹。
    @ObservationIgnored private var presentedSummaries: Set<UUID> = []
    /// 此刻弹着的那一场（弹层关掉时记进跳过自评的记忆）。
    @ObservationIgnored private var presentedSummaryID: UUID?
    /// The summary that arrived while another sheet was up; not in `presentedSummaries` until it is shown.
    @ObservationIgnored private var heldSummary: SessionEndSummary?
    /// "Remind me then" led to the system settings, and the person has not been back in the app since.
    @ObservationIgnored private var ledToSystemSettings = false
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

    /// 叠层行此刻显示什么（第 3.3 节的表）。Each read resolves the table afresh from the ports and the model (and, while the
    /// entitlement is pending, decodes the access cache): a view that draws several things in one evaluation reads it once and
    /// passes it to the `under:` accessors below.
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
            notice: activeNotice(at: date),
            whoopState: whoopPort.whoopState,
            nightSource: whoopPort.nightSource,
            needsProfile: healthPort.needsProfile,
            backfillPhase: backfillProgress?.phase,
            hasSettledSnapshot: hasSettledSnapshot,
            hasReadPicture: hasReadPicture,
            // The subtitle alone (`SceneTimelineBuilder.subtitle`), not the full parameters it is part of: the chrome is read for
            // every frame of Home's text (UI review U5, 8 November 2026).
            subtitle: snapshot.map { SceneTimelineBuilder.subtitle(at: date, snapshot: $0) } ?? ""
        )
    }

    /// 库里有已结算的快照（首跑看它，例外 E3）。
    public var hasSettledSnapshot: Bool {
        snapshot != nil && !snapshotIsUnsettled
    }

    /// The person's past nights are being read for the first time, whatever Home's line says at the moment: a notice, a setup
    /// prompt and the trial's last day outrank `.firstRun(.fetchingHistory)` there. Until it is done a missing body age means "not
    /// read yet", not "too few nights" (`HomeReadouts.make`).
    public var isReadingHistory: Bool {
        SceneChrome.firstRun(chromeInputs(at: clock())) == .fetchingHistory
    }

    /// Health gives no birthday or no sex, which every reading against the person's own age needs (`HomeReadouts.make`).
    public var needsProfile: Bool {
        healthPort.needsProfile
    }

    /// 首跑「回填中」那一句下面的细线填到哪（0…1，A11）：只在叠层是 `.firstRun(.fetchingHistory)` 时给，其余 nil（不画线）。
    /// 不出数字：旁白读 `ProgressBucket.bucket(fraction:)` 的三档词。
    public func backfillFill(under chrome: SceneChromeState) -> Double? {
        guard chrome == .firstRun(.fetchingHistory), let backfillProgress else { return nil }
        return BackfillFill.fraction(backfillProgress)
    }

    /// Home's verdict line (`HomeVerdictLine.make`); nil when Home draws none (locked, entitlement pending, nothing to say).
    public func verdictLine(under chrome: SceneChromeState) -> HomeVerdictLine? {
        HomeVerdictLine.make(chrome: chrome, backfillFill: backfillFill(under: chrome), firstPictureDay: firstPicture?.firstPictureDay)
    }

    /// The drawn picture's own sentence at `date` (its advice, or what the system waits for), whatever Home's chrome says at the moment:
    /// Details begins with it (`DayLine`; D-UI-30, 26 December 2026). Nil without one, and until the entitlement is known.
    public func daySentence(at date: Date, under chrome: SceneChromeState) -> String? {
        guard chrome.admitsInteraction, let snapshot else { return nil }
        let sentence: String = SceneTimelineBuilder.subtitle(at: date, snapshot: snapshot)
        return sentence.isEmpty ? nil : sentence
    }

    /// 屏幕要画的快照（时刻表、计时细线、首页读数都从它来）：锁定与「未判定且预判锁定」时为 nil——绝不画上次的场景（R-P5-B6）。
    public func drawnSnapshot(under chrome: SceneChromeState) -> SceneSnapshot? {
        chrome.drawsLastScene ? snapshot : nil
    }

    /// The person's figure family (the daily age's phase 2; `AppPreferences.figureFamily`): Home's picture draws the day's age
    /// (`SceneParameters.figureAge`) in it.
    public var figureFamily: String {
        settingsPort.homePreferences.figureFamily
    }

    /// `drawnSnapshot(under:)` under the chrome now, for a view that needs nothing else from it.
    public var drawnSnapshot: SceneSnapshot? {
        drawnSnapshot(under: chrome)
    }

    /// 时刻 `date` 的语义参数（关键帧相位恒 0，肢体动画由渲染器自己驱动）。锁定与预判锁定时是线稿，小人不跟会话。
    public func parameters(at date: Date, under chrome: SceneChromeState) -> SceneParameters {
        guard chrome.drawsLastScene else {
            return SceneScreenFrame.noDataParameters(at: date, session: nil)
        }
        guard let snapshot else {
            // 还没结算过：线稿，但小人跟着进行中的会话坐下读书 / 起跑 / 走动段走。
            return SceneScreenFrame.noDataParameters(at: date, session: session)
        }
        return SceneScreenFrame.parameters(snapshot: snapshot, at: date)
    }

    /// What the picture shows at `date`, for a check-in opened then (LP6 protocol section 3, exposure; 31 October 2026): the same
    /// chrome, parameters and drawn snapshot the picture uses (`HomePicture`: `parameters(at:under:)` under `chrome`), not a
    /// recomputation. The locked and first-run pictures are line art: no sky, no snapshot. The shadow spirit (LP4 Step C evidence,
    /// 31 October 2026) is the drawn snapshot's current-energy reading at `date`, from what that snapshot knew.
    public func checkInExposure(at date: Date) -> CheckInExposure {
        let chrome: SceneChromeState = self.chrome
        let parameters: SceneParameters = self.parameters(at: date, under: chrome)
        return CheckInExposure(drawn: parameters, snapshot: drawnSnapshot(under: chrome), shownAt: date)
    }

    /// 专注中的会话条目（段名、计时、三档读法、接下来走几分钟、走动段的分段自评条）；没有进行中的会话为 nil。
    /// 锁定时照样给（R-P6-9：进行中的会话可结束、可自评）；权益未判定时不给（R-P6-23：判定之前不放出会话）。
    /// 分段自评条在设置里关掉自评、或这一条已在 app 里点过时收起。
    public func panel(at date: Date, under chrome: SceneChromeState) -> FocusPanelState? {
        guard !chrome.isPendingEntitlement, let session, let panel = FocusPanelState.make(session: session, at: date) else { return nil }
        guard let prompt = panel.segmentRating else { return panel }
        // `homePreferences`, not the whole `preferences`: a change elsewhere in Settings leaves Home's text alone (UI review U15).
        let asks = settingsPort.homePreferences.selfRatingEnabled && !ratedSegmentPrompts.contains(prompt)
        return asks ? panel : panel.withoutSegmentRating
    }

    /// 点开通知留下的落点卡片；锁定与未判定时不显示。
    public var landing: NotificationLanding? {
        chrome.admitsInteraction ? heldLanding : nil
    }

    public var isSessionActive: Bool {
        session.map { !$0.isEnded } ?? false
    }

    /// The moments the session entry changes its stretch (`FocusPanelState.boundaries(of:)`); none without a session.
    public var sessionBoundaries: [Date] {
        session.map(FocusPanelState.boundaries(of:)) ?? []
    }

    /// 锁定卡上的时刻（「ended Thu, Oct 9」「refunded …」）：试用结束的时刻、购买撤销的时刻；从没试用过、放行或未判定为 nil。
    public var lockedSince: Date? {
        guard let state = entitlementPort.entitlement else { return nil }
        switch state {
        case .trialExpired(let endedAt): return endedAt
        case .revoked(let at): return at
        case .trialAvailable, .trialActive, .unlocked: return nil
        }
    }

    // MARK: - 读

    /// 重读最新快照（与它是不是未结算时写的）、首跑状态与当前会话；取走落点；在别处结束、还没自评的会话在保留期内补弹一次。
    /// 回填进度只在没有已结算的快照时读（首跑才用；例外 E3：未结算的快照照样读，T36 之后首跑时多半已经有一张）。
    public func load() async {
        loadedRevision = scenePort.sceneRevision
        // Before the picture and set with it: the button comes with its minutes and does not change its words under the eye.
        let minutes: Int? = await readFocusMinutes()
        do {
            // Both before either is set: between the two reads an unsettled picture would pass for a settled one.
            let latest: SceneSnapshot? = try await scenePort.latestSceneSnapshot()
            let isUnsettled: Bool = try await scenePort.latestSceneSnapshotIsUnsettled()
            snapshot = latest
            snapshotIsUnsettled = isUnsettled
            hasReadPicture = true
        } catch {
            logger.error("读取场景快照失败：\(String(describing: error), privacy: .public)")
        }
        if minutes != focusMinutes { focusMinutes = minutes }
        if hasSettledSnapshot {
            backfillProgress = nil
            firstPicture = nil
        } else {
            await refreshFirstPicture()
        }
        await refreshSession()
        noteFocusIntroducedIfNeeded()
        // 恢复的结果只属于当时那次锁定：不再锁定（买下、开了试用、别处恢复到了）就清掉，日后再锁上时锁定卡不挂着上一次的「没找到 / 连不上」。
        // 权益每变一次视图都调 `load()`（`onChange(of: environment.entitlement)`），另有每分钟一次。
        if LockPresentation.reason(for: entitlementPort.entitlement) == nil { restoreFailure = nil }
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

    /// While the sample day stands in the first picture's place (D-UI-25, `SampleStatus`): how far the reading is and what the watch
    /// holds, every `firstPictureRefreshInterval` seconds instead of once a minute, so that the status and its rule follow. Ends once
    /// asking brings nothing new (`FirstPictureOutlook.isSettled`, and nothing is being read); from there `keepFresh()` is enough, and the
    /// picture itself comes with `sceneRevision`. Without a night it goes on asking: the person may come back from the Health app at any
    /// moment, and the sentence has to turn then. The view's task: cancelled when the sample goes.
    public func followFirstPicture() async {
        while !Task.isCancelled {
            await refreshFirstPicture()
            if hasSettledSnapshot || (firstPicture?.isSettled == true && !isReadingHistory) { return }
            await sleep(Self.firstPictureRefreshInterval)
        }
    }

    /// Reads how far the history is and what the first day holds. Only for a person without a settled picture: one that is loaded while
    /// this waits for its answers has cleared both, and they stay cleared.
    private func refreshFirstPicture() async {
        let progress: BackfillProgress? = await scenePort.backfillProgress()
        let summary: NightHistorySummary? = await scenePort.nightHistory()
        guard !hasSettledSnapshot else { return }
        if progress != backfillProgress { backfillProgress = progress }
        let outlook: FirstPictureOutlook? = summary.map { FirstPictureOutlook.make(summary: $0, progress: progress, now: clock()) }
        if outlook != firstPicture { firstPicture = outlook }
    }

    /// Focus taught at its first use (U-10): once a session's first walk segment has begun, the session entry's first-use lines
    /// go for good (`AppPreferences.focusIntroduced`, written once).
    private func noteFocusIntroducedIfNeeded() {
        guard !settingsPort.homePreferences.focusIntroduced, let session,
              FocusFirstUse.walkHasBegun(session, at: clock()) else { return }
        settingsPort.updatePreferences { $0.focusIntroduced = true }
    }

    /// The session entry shows focus's first-use lines (U-10): on a reading stretch, until a walk has begun once.
    public func showsFocusFirstUse(_ panel: FocusPanelState?) -> Bool {
        guard let panel else { return false }
        return FocusFirstUse.showsLines(
            introduced: settingsPort.homePreferences.focusIntroduced, onReadingStretch: panel.progress.stage == .reading
        )
    }

    /// "Remind me then" stands beside a session's next walk (D-UI-25; `FocusFirstUse.offersReminder`).
    public func offersWalkReminder(_ panel: FocusPanelState?) -> Bool {
        let preferences: HomePreferences = settingsPort.homePreferences
        return FocusFirstUse.offersReminder(
            introduced: preferences.focusIntroduced, nextWalkMinutes: panel?.nextWalkMinutes,
            notificationsRequested: preferences.notificationsRequested
        )
    }

    /// "Remind me then": asks for notifications, once, and has the walks of this session that are still ahead announced. `.refused`: the
    /// system asks no more, so the view opens Longroad's page in the system settings, as Settings does; the offer stays, and the way
    /// back from there tries once more (`returnedToApp`).
    @discardableResult
    public func remindOfWalks() async -> WalkReminder {
        let outcome: WalkReminder = await focusPort.remindOfWalks()
        ledToSystemSettings = outcome == .refused
        return outcome
    }

    /// The app is in front again. After "Remind me then" led to the system settings: if the person has allowed notifications there, the
    /// walks are announced and the offer goes; if not, nothing happens and it stays.
    public func returnedToApp() async {
        guard ledToSystemSettings else { return }
        ledToSystemSettings = false
        await focusPort.remindOfWalks()
    }

    /// The minutes for the focus button; when they cannot be read, the ones it has.
    private func readFocusMinutes() async -> Int? {
        do {
            return try await focusPort.focusMinutes()
        } catch {
            logger.error("Reading the focus button's minutes failed: \(String(describing: error), privacy: .public)")
            return focusMinutes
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

    /// The summary held while another sheet was up, if it is still due; else one for a session that ended elsewhere. While another
    /// sheet is up, `present` holds it again instead.
    private func presentPendingSummaryIfNeeded() {
        let at = clock()
        guard endSheet == nil else { return }
        if !otherSheetPresented, let held = heldSummary {
            heldSummary = nil
            if isStillDue(held, at: at) {
                present(held)
                return
            }
        }
        guard let pending = SessionEndSummary.pending(
                  state: session, at: at, selfRatingEnabled: settingsPort.preferences.selfRatingEnabled,
                  dismissed: focusPort.ratingMemory.dismissedSessionIDs(at: at), language: language
              ),
              !presentedSummaries.contains(pending.sessionID) else { return }
        present(pending)
    }

    private func present(_ summary: SessionEndSummary) {
        guard !otherSheetPresented else {
            heldSummary = summary
            return
        }
        heldSummary = nil
        presentedSummaries.insert(summary.sessionID)
        presentedSummaryID = summary.sessionID
        endSheet = summary
    }

    /// A held summary still belongs on screen while its session is the current one and ended inside the retention window
    /// (the same 15 minutes as the Live Activity), and, if it asks for a rating, nothing rated the session meanwhile (a Live
    /// Activity tap). Otherwise it would open out of context. `session` must be freshly read (`otherSheetDismissed()`, `load()`).
    private func isStillDue(_ summary: SessionEndSummary, at date: Date) -> Bool {
        guard let session, session.id == summary.sessionID, let end = session.end,
              date.timeIntervalSince(end) < FocusConstants.endStateRetention else { return false }
        return !summary.asksForRating || session.selfRating == nil
    }

    /// Another sheet has finished closing (its `onDismiss`, after the animation, when SwiftUI can present the next one): re-read
    /// the session, then open the session-end sheet held meanwhile, or one that became due. The re-read comes first because
    /// nothing tells this screen of a rating given on the Live Activity (`RateFocusIntent` does not bump `sceneRevision`): with
    /// the session as last loaded, up to a minute old (`keepFresh()`), a held summary would ask for a rating already given. A
    /// sheet opened during the re-read holds the summary again (`present`). The focus button's minutes come after it: the sheet may have
    /// been Settings, where the person sets their own.
    public func otherSheetDismissed() async {
        guard !otherSheetPresented else { return }
        await refreshSession()
        presentPendingSummaryIfNeeded()
        let minutes: Int? = await readFocusMinutes()
        if minutes != focusMinutes { focusMinutes = minutes }
    }

    /// 收尾弹层收起（跳过、划掉、「好」，或自评后收起）：记进 App Group，保留期内重开 app 不再补弹这一场。
    /// 自评过的那场本来就不会再弹，记下无害。
    public func endSheetDismissed() {
        guard let id = presentedSummaryID else { return }
        presentedSummaryID = nil
        focusPort.ratingMemory.rememberDismissal(of: id, at: clock())
    }

    // MARK: - 付费墙

    /// 付费墙从 `entryPoint` 打开（锁定卡的主按钮 `.locked`、「What's included」`.lockedIncluded`、锁定时点画 `.sceneTap`、
    /// 试用将尽那一句 `.settings`）。
    public func requestPaywall(from entryPoint: PaywallEntryPoint) {
        paywallEntryPoint = entryPoint
        paywallRequested = true
    }

    // MARK: - 会话（首页的「Start focus」/「End focus」；App Shortcuts 与组件各有自己的入口）

    /// 开始一场专注（按下即开始，类型由会话服务按此刻的识别结果定）。锁定 → 付费墙；未判定 → 空操作；端口不放行（锁定或删除进行中）→
    /// 「没能开始」。The first stretch is as long as the button says under the finger (`focusMinutes`, taken before anything is waited for).
    public func startFocus() async {
        let said: Int? = focusMinutes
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
            session = try await focusPort.startFocus(minutes: said)
        } catch AppCoreError.sessionAlreadyActive {
            await refreshSession()
        } catch {
            logger.error("开始会话失败：\(String(describing: error), privacy: .public)")
            show(.startFailed)
        }
        await load()
    }

    /// 本人结束（锁定时也能结束进行中的会话，R-P6-9）。
    public func endFocus() async {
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

    /// 一次点击的自评（规格 10.5），点完就收起弹层（锁定时也能评，R-P6-9）。`sessionID` = the session of the sheet that was
    /// tapped (`SessionEndSummary.sessionID`, which the view hands back): the rating lands on that session or nowhere, even if
    /// another session started and ended while the sheet was up.
    public func rate(_ rating: SelfRating, sessionID: UUID) async {
        endSheet = nil
        do {
            try await focusPort.rateSession(rating, sessionID: sessionID)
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

    /// 锁定卡「恢复购买」没恢复到：连不上 App Store（`storeUnavailable`），或恢复完仍锁定（`restoreFoundNothing`）。锁定卡在按钮下面
    /// 写一句（样稿「Restore answers in a sentence under its link. No toasts」；与付费墙、设置购买节同一说法，`PaywallFailure`），不弹提示框。
    /// 恢复到了为 nil，锁定卡随权益自己消失；下一次恢复开始时、或 `load()` 读到不再锁定时清掉（锁定卡只挂这一次锁定里的结果）。
    public private(set) var restoreFailure: PaywallFailure?

    /// 锁定卡的恢复购买进行中：卡上写「Checking purchase status」，「Restore purchases」暂不可按。
    public private(set) var isRestoring = false

    /// 锁定卡的「恢复购买」：结果经权益的转换回调到端口的 `entitlement`，锁定卡随之消失；没恢复到记进 `restoreFailure`。进行中再按不再调端口。
    public func restorePurchases() async {
        guard !isRestoring else { return }
        restoreFailure = nil
        isRestoring = true
        defer { isRestoring = false }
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

    /// 有用 / 无关 for `notificationID`, the answered card's own: 先收起（重复点按不再记），再记一次反馈. Only while that notification
    /// is the landing held (8 November 2026, UI review U10): when another notification's landing replaced it within the card's 1.1 s
    /// hold, the late answer is dropped instead of being recorded under the new notification's ID.
    public func landingFeedback(useful: Bool, for notificationID: String) async {
        guard let landing = heldLanding, landing.notificationID == notificationID else { return }
        heldLanding = nil
        await scenePort.recordNotificationFeedback(notificationID: notificationID, useful: useful)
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
