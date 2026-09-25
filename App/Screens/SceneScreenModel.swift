import AppCore
import FocusSession
import Foundation
import Observation
import os
import SceneEngine
import SceneRendering
import SwiftUI

/// app 满屏的状态（规格 10.5、10.6 app 屏；阶段 3 计划 Task 15）。
///
/// 画面同源：只读最新一行 `SceneSnapshot`，逐帧经 `SceneScreenFrame` 取时刻 t 的参数（与组件的时间线展开同一函数），
/// 自己不做任何语义计算。手势经 `GestureArbiter` 定成动作；动作只调会话服务的公开入口（开始 / 结束 / 自评）。
@Observable @MainActor
final class SceneScreenModel {
    /// 最新场景快照；nil = 库里还没有（首次启动、还没结算过）。
    private(set) var snapshot: SceneSnapshot?
    /// 当前会话（进行中，或刚结束、仍在收尾保留期内）。
    private(set) var session: FocusSessionState?
    /// 点小人后年龄行显示到何时（3 秒，`SceneConstants.Scene.ageLineDuration`）。
    private(set) var ageLineVisibleUntil: Date?
    /// 单击场景后「待开始读书」的那一下点击时刻：1.5 秒取消窗（规格 10.5）。
    private(set) var pendingStartAt: Date?
    /// 会话结束的成本句 + 自评弹层。
    var endSheet: SessionEndSummary?
    /// 一句临时提示（开始失败之类）；几秒后自动清掉。
    private(set) var notice: String?

    @ObservationIgnored private let environment: AppEnvironment
    @ObservationIgnored private var pendingStartTask: Task<Void, Never>?
    @ObservationIgnored private var ageLineTask: Task<Void, Never>?
    @ObservationIgnored private var noticeTask: Task<Void, Never>?
    /// 本进程里已经弹过（或关掉）的收尾弹层：同一场不反复补弹。
    @ObservationIgnored private var presentedSummaries: Set<UUID> = []
    /// 关掉（跳过自评）的弹层跨重启的记忆（App Group）：保留期内重开 app 不再补弹。
    @ObservationIgnored private let ratingMemory: RatingPromptMemory
    /// 此刻弹着的那一场（弹层关掉时记进 `ratingMemory`）。
    @ObservationIgnored private var presentedSummaryID: UUID?
    @ObservationIgnored private let logger = Logger(subsystem: "com.longroad.app", category: "scene-screen")

    init(environment: AppEnvironment) {
        self.environment = environment
        ratingMemory = RatingPromptMemory(defaults: environment.defaults)
    }

    // MARK: - 读

    /// 重读最新快照与当前会话；在别处结束、还没自评的会话在保留期内补弹一次。
    func load() async {
        do {
            if let row = try await environment.store.latestSceneSnapshot() {
                snapshot = try SceneSnapshotCodec.decode(row.payload)
            }
        } catch {
            logger.error("读取场景快照失败：\(String(describing: error), privacy: .public)")
        }
        await refreshSession()
        let now = environment.now()
        if endSheet == nil,
           let pending = SessionEndSummary.pending(
               state: session, at: now, selfRatingEnabled: environment.preferences.selfRatingEnabled,
               dismissed: ratingMemory.dismissedSessionIDs(at: now), language: AppLanguage.current
           ),
           !presentedSummaries.contains(pending.sessionID) {
            present(pending)
        }
    }

    private func present(_ summary: SessionEndSummary) {
        presentedSummaries.insert(summary.sessionID)
        presentedSummaryID = summary.sessionID
        endSheet = summary
    }

    /// 收尾弹层收起（跳过、划掉、「好」，或自评后收起）：记进 App Group，保留期内重开 app 不再补弹这一场。
    /// 自评过的那场本来就不会再弹，记下无害。
    func endSheetDismissed() {
        guard let id = presentedSummaryID else { return }
        presentedSummaryID = nil
        ratingMemory.rememberDismissal(of: id, at: environment.now())
    }

    private func refreshSession() async {
        do {
            session = try await environment.focus.currentSession()
        } catch {
            logger.error("读取当前会话失败：\(String(describing: error), privacy: .public)")
        }
    }

    var isSessionActive: Bool {
        session.map { !$0.isEnded } ?? false
    }

    // MARK: - 逐帧

    /// 时刻 `date` 的画面参数。
    func frame(at date: Date, animatesLimbs: Bool) -> SceneParameters {
        guard let snapshot else {
            // 还没结算过：线稿，但小人跟着进行中的会话坐下读书 / 起跑 / 走动段走。
            return SceneScreenFrame.noDataParameters(
                at: date, animatesLimbs: animatesLimbs, session: session, pendingReadingStart: pendingStartAt != nil
            )
        }
        return SceneScreenFrame.parameters(
            snapshot: snapshot, at: date, animatesLimbs: animatesLimbs, pendingReadingStart: pendingStartAt != nil
        )
    }

    /// 权益锁定时的画面（阶段 6 R-P6-31 过渡接线）：线稿，绝不画上次的场景（R-P5-B6）；小人不跟会话。
    func lockedFrame(at date: Date, animatesLimbs: Bool) -> SceneParameters {
        SceneScreenFrame.noDataParameters(at: date, animatesLimbs: animatesLimbs, session: nil, pendingReadingStart: false)
    }

    /// 锁定叠层的「恢复购买」（阶段 6 R-P6-31 过渡接线）：结果经权益的转换回调到 `AppEnvironment.entitlement`，叠层随之消失。
    func restorePurchases() async {
        do {
            try await environment.restorePurchases()
        } catch {
            logger.error("恢复购买失败：\(String(describing: error), privacy: .public)")
        }
    }

    /// 专注中此刻所在段的计时（渲染器画坡上的细线与走动段的连续位移）。
    func focusTimer(at date: Date) -> SceneFocusTimer? {
        snapshot.flatMap { SceneFocusTimer.current(in: $0, at: date) }
    }

    /// 专注中的那一条（面板里的计时与段名）。
    func progress(at date: Date) -> SessionProgress? {
        session.flatMap { SessionProgress.current(of: $0, at: date) }
    }

    var ageLineText: String {
        snapshot?.base.ageLine ?? ""
    }

    var subtitle: String {
        snapshot?.base.subtitle ?? ""
    }

    func showsAgeLine(at date: Date) -> Bool {
        SceneScreenFrame.showsAgeLine(
            visibleUntil: ageLineVisibleUntil, at: date, hidden: environment.preferences.effectivelyHidesAgeLine, text: ageLineText
        )
    }

    // MARK: - 手势

    /// 一次已定的点击（单击要等双击窗过了才到这里，SwiftUI 的仲裁）。
    func tap(_ kind: TapKind, onFigure: Bool) async {
        let action = GestureArbiter.action(
            tap: kind, onFigure: onFigure, sessionActive: isSessionActive, pendingStartAt: pendingStartAt, now: environment.now()
        )
        await handle(action)
    }

    func handle(_ action: GestureArbiter.Action) async {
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

    /// 小人的「显示年龄」无障碍动作：与点小人同一个显示（设置里隐藏、没有文案时不显示），再用无障碍公告读出年龄行——
    /// 读屏用户不必在 3 秒里摸到叠层。隐藏或还没有年龄行时公告如实说（`AgeLineSpeech.announcement`）。
    func showAgeLineForAccessibility() {
        showAgeLine()
        let text = AgeLineSpeech.announcement(
            ageLine: ageLineText, hidden: environment.preferences.effectivelyHidesAgeLine, language: AppLanguage.current
        )
        AccessibilityNotification.Announcement(text).post()
    }

    private func showAgeLine() {
        guard !environment.preferences.effectivelyHidesAgeLine, !ageLineText.isEmpty else { return }
        ageLineVisibleUntil = environment.now().addingTimeInterval(SceneConstants.Scene.ageLineDuration)
        ageLineTask?.cancel()
        ageLineTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(SceneConstants.Scene.ageLineDuration))
            guard !Task.isCancelled else { return }
            self?.ageLineVisibleUntil = nil
        }
    }

    /// 单击场景：小人起身走向岩台，1.5 秒后真开始读书；其间再点一下即取消（规格 10.5）。
    private func beginPendingReadingStart() {
        let tappedAt = environment.now()
        pendingStartAt = tappedAt
        pendingStartTask?.cancel()
        pendingStartTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(FocusConstants.sitDownCancelWindow))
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
        guard pendingStartAt == tappedAt,
              GestureArbiter.shouldCommitPendingStart(pendingStartAt: tappedAt, now: environment.now()) else { return }
        pendingStartAt = nil
        pendingStartTask = nil
        await start(.reading)
    }

    // MARK: - 会话（也是 App Shortcuts 与设置外的唯一入口）

    func start(_ kind: FocusKind) async {
        do {
            session = try await environment.focus.start(kind: kind)
        } catch AppCoreError.sessionAlreadyActive {
            await refreshSession()
        } catch {
            logger.error("开始会话失败：\(String(describing: error), privacy: .public)")
            show(notice: "没能开始，稍后再试")
        }
        await load()
    }

    func endSession() async {
        do {
            if let ended = try await environment.focus.end(reason: .user) {
                session = ended.state
                present(SessionEndSummary.make(
                    state: ended.state, cost: ended.cost, selfRatingEnabled: environment.preferences.selfRatingEnabled,
                    language: AppLanguage.current
                ))
            }
        } catch {
            logger.error("结束会话失败：\(String(describing: error), privacy: .public)")
            show(notice: "没能结束，稍后再试")
        }
        await load()
    }

    /// 一次点击的自评（规格 10.5），点完就收起弹层。
    func rate(_ rating: SelfRating) async {
        endSheet = nil
        do {
            try await environment.focus.rate(rating)
        } catch {
            logger.error("自评写入失败：\(String(describing: error), privacy: .public)")
            show(notice: "自评没记上")
        }
        await refreshSession()
    }

    private func show(notice text: String) {
        notice = text
        noticeTask?.cancel()
        noticeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            self?.notice = nil
        }
    }
}
