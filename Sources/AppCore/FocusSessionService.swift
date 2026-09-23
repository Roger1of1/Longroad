import FocusSession
import Foundation
import HealthKitSource
import os
import SceneEngine
import Storage
import VitalsCore

/// 专注会话服务（规格 10.5）：执行 Task 9 状态机 `FocusSessionMachine.reduce` 产出的 effects——落库、Live Activity、本地通知、
/// reload、成本四量。状态机是真相，服务只做副作用；事件（`focusSession` / `selfRating`）是真相，记录列是副本。
///
/// Live Activity 的 ActivityKit 约束（Task 9 传下）：`end` 之后不能再 `update`，而成本句要等心率桶——所以收尾时先 `update`
/// 已结束、无句的内容，`computeCost` 拉桶（失败也回喂空桶）后 `reduce(.costComputed)`，再用带句的内容真 `end`，
/// `retention` = 到 `dismissLiveActivity(after:)` 的剩余时长（结束 + 15 分钟）。自评在那之后只改记录与事件，Live Activity 不再动。
public actor FocusSessionService {
    private let store: VitalsStore
    private let scene: SceneService
    private let health: HealthKitSource
    private let activity: any LiveActivityPresenting
    private let notifications: any NotificationScheduling
    private let now: @Sendable () -> Date
    private let idGenerator: @Sendable () -> UUID
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "focus")

    /// 当前会话（进行中或刚结束、还在收尾保留期内可自评）；首次用到时从库里载入。
    private var current: FocusSessionState?
    private var loaded = false
    /// Live Activity 是否已 `end`（之后的 `presentLiveActivity` 效果不再执行）。
    private var activityEnded = false
    /// 收尾内容的撤下时刻（`FocusEffect.dismissLiveActivity(after:)`）。
    private var pendingDismissal: Date?
    /// 最近一次交给 presenter 的内容；`tick` 刷新按 `==` 去重。
    private var lastPresented: LiveActivityContent?

    public init(
        store: VitalsStore, scene: SceneService, health: HealthKitSource,
        activity: any LiveActivityPresenting, notifications: any NotificationScheduling,
        now: @escaping @Sendable () -> Date, idGenerator: @escaping @Sendable () -> UUID
    ) {
        self.store = store
        self.scene = scene
        self.health = health
        self.activity = activity
        self.notifications = notifications
        self.now = now
        self.idGenerator = idGenerator
    }

    // MARK: - 公开入口

    /// 开始一场会话。`kind == nil` → 当前识别为运动则运动会话，否则读书（规格 10.5 组件按钮）；`rhythm == nil` → 按今晨坡度的默认表。
    /// 已有会话进行中抛 `AppCoreError.sessionAlreadyActive`。
    public func start(kind: FocusKind?, rhythm: Rhythm? = nil) async throws -> FocusSessionState {
        try await loadIfNeeded()
        let at = now()
        if let current, !FocusSessionMachine.phase(of: current, at: at).isEnded {
            throw AppCoreError.sessionAlreadyActive
        }
        let resolvedKind: FocusKind
        if let kind {
            resolvedKind = kind
        } else {
            resolvedKind = await scene.recognitionState().current == .exercising ? .exercise : .reading
        }
        let tier = try await statusTierThisMorning()
        let transition = FocusSessionMachine.reduce(
            current, event: .start(kind: resolvedKind, at: at, statusTier: tier, rhythm: rhythm ?? Rhythm.standard(for: tier), id: idGenerator())
        )
        activityEnded = false
        pendingDismissal = nil
        lastPresented = nil
        try await apply(transition, at: at, isStart: true)
        guard let started = current else { throw AppCoreError.noSession }
        return started
    }

    /// 结束当前会话。`.user` → 本人点结束；`.auto` → 运动收尾；`.timeout` → 时钟检查（只在已到兜底时刻才真结束）。
    /// 返回结束后的状态与成本；没有进行中的会话返回 nil。
    public func end(reason: EndReason) async throws -> (state: FocusSessionState, cost: FocusCost)? {
        try await loadIfNeeded()
        let at = now()
        guard let current, !current.isEnded else { return nil }
        let event: FocusEvent = switch reason {
        case .user: .userEnd(at: at)
        case .auto: .exerciseEnded(at: at)
        case .timeout: .tick(at: at)
        }
        try await apply(FocusSessionMachine.reduce(current, event: event), at: at, isStart: false)
        guard let ended = self.current, ended.isEnded, let cost = ended.cost else { return nil }
        return (ended, cost)
    }

    /// 一次点击自评：事件 `selfRating` 是真相，记录列是副本。没有可评的会话抛 `AppCoreError.noSession`。
    public func rate(_ rating: SelfRating) async throws {
        try await loadIfNeeded()
        guard let current, current.isEnded else { throw AppCoreError.noSession }
        try await apply(FocusSessionMachine.reduce(current, event: .rate(rating, at: now())), at: now(), isStart: false)
    }

    /// 前台与后台任务的时钟检查：运动会话看识别是否已判运动结束；到兜底时刻则收尾；否则刷新 Live Activity 内容（按 `==` 去重）。
    public func checkTimeout() async throws {
        try await loadIfNeeded()
        guard let current, !current.isEnded else { return }
        let at = now()
        if current.kind == .exercise,
           let recognizedEnd = await scene.recognitionState().lastExerciseEnd,
           recognizedEnd > current.start {
            try await apply(FocusSessionMachine.reduce(current, event: .exerciseEnded(at: recognizedEnd)), at: at, isStart: false)
            return
        }
        try await apply(FocusSessionMachine.reduce(current, event: .tick(at: at)), at: at, isStart: false)
    }

    /// 活动识别或 HealthKit 锻炼交付判定运动结束：只对运动会话生效（读书会话的状态机忽略）。
    public func exerciseEnded(at end: Date) async {
        do {
            try await loadIfNeeded()
            guard let current, !current.isEnded, current.kind == .exercise else { return }
            try await apply(FocusSessionMachine.reduce(current, event: .exerciseEnded(at: end)), at: now(), isStart: false)
        } catch {
            logger.error("运动会话自动收尾失败：\(String(describing: error), privacy: .public)")
        }
    }

    /// 当前会话（进行中或保留期内）；没有为 nil。
    public func currentSession() async throws -> FocusSessionState? {
        try await loadIfNeeded()
        return current
    }

    // MARK: - effects

    private func apply(_ transition: FocusTransition, at: Date, isStart: Bool) async throws {
        guard transition.state != current || !transition.effects.isEmpty else { return }
        current = transition.state
        if let state = current {
            try await store.upsertFocusSession(try FocusSessionRecordMapper.snapshot(state))
        }
        // 会话开始 / 结束改变姿态覆盖与姿态时刻表：先把快照写好，再让 reload 效果把它送到组件。
        // 事件与 reload 挂的周期号在一次转换里只取一次：快照合成时取到的就用它。
        var cycleID: String?
        if transition.effects.contains(where: { if case .reloadWidget = $0 { return true } else { return false } }) {
            do {
                cycleID = try await scene.refreshForSession(current)
            } catch {
                logger.error("会话场景快照写入失败：\(String(describing: error), privacy: .public)")
            }
        }

        var costUntil: Date?
        for effect in transition.effects {
            switch effect {
            case .recordEvent(let entry):
                try await record(entry, cycleID: await resolveCycleID(&cycleID))
            case .scheduleWalkNotifications:
                if let state = current {
                    await notifications.schedule(NotificationPlan.requests(for: state))
                }
            case .cancelWalkNotifications:
                if let state = current {
                    await notifications.cancel(ids: NotificationPlan.ids(for: state))
                }
            case .presentLiveActivity(let content):
                await present(content, isStart: isStart)
            case .dismissLiveActivity(let after):
                pendingDismissal = after
            case .computeCost(let until):
                costUntil = until
            case .reloadWidget(let reason):
                await scene.reload(reason == .sessionStart ? .sessionStart : .sessionEnd, cycleID: await resolveCycleID(&cycleID))
            }
        }
        // 成本放到最后：状态机要求先呈现「已结束、无句」，再回喂成本句（Task 9 传下）。
        if let until = costUntil {
            try await computeCost(until: until, at: at)
        }
    }

    private func present(_ content: LiveActivityContent, isStart: Bool) async {
        guard let state = current else { return }
        if isStart {
            do {
                try await activity.start(sessionID: state.id, content: content)
                lastPresented = content
            } catch {
                logger.error("Live Activity 请求失败（用户关闭或系统拒绝），会话照常：\(String(describing: error), privacy: .public)")
            }
            return
        }
        guard !activityEnded else {
            logger.debug("Live Activity 已结束，不再更新")
            return
        }
        guard content != lastPresented else { return }
        await activity.update(sessionID: state.id, content: content)
        lastPresented = content
    }

    /// 拉 `[start, until)` 的心率桶算成本四量；拉桶失败回喂空桶（覆盖 0，只说坐了多久）；HR_base 不可得同样按空桶。
    /// 回喂 `.costComputed` 后用带句的内容真 `end` Live Activity。
    private func computeCost(until: Date, at: Date) async throws {
        guard let state = current else { return }
        var buckets: [HeartRateBucket] = []
        var baseline = 0.0
        if let resolved = await scene.heartRateBaseline() {
            baseline = resolved
            do {
                buckets = try await health.intradayBuckets(from: state.start, to: until).map {
                    HeartRateBucket(start: $0.start, meanHR: $0.heartRate)
                }
            } catch {
                logger.error("成本四量拉桶失败，按空桶回喂：\(String(describing: error), privacy: .public)")
            }
        } else {
            logger.notice("HR_base 不可得，成本四量只说坐了多久")
        }
        let cost = FocusCostCalculator.cost(session: state, buckets: buckets, baseline: baseline, until: until)
        let transition = FocusSessionMachine.reduce(state, event: .costComputed(cost, at: at))
        current = transition.state
        if let updated = current {
            try await store.upsertFocusSession(try FocusSessionRecordMapper.snapshot(updated))
        }
        for effect in transition.effects {
            if case .presentLiveActivity(let content) = effect {
                await endActivity(with: content, at: at)
            }
        }
    }

    /// 成本句到达后才真 `end`（Task 9 传下：ActivityKit `end` 后不能 update）。
    private func endActivity(with content: LiveActivityContent, at: Date) async {
        guard let state = current, !activityEnded else { return }
        let retention = max(0, (pendingDismissal ?? at.addingTimeInterval(FocusConstants.endStateRetention)).timeIntervalSince(at))
        await activity.end(sessionID: state.id, content: content, retention: retention)
        activityEnded = true
        lastPresented = content
    }

    private func record(_ entry: FocusLogEntry, cycleID: String) async throws {
        try await store.appendEvent(cycleID: cycleID, kind: entry.kind, detail: try JSONEncoder().encode(entry), at: entry.at)
    }

    /// 本次转换挂事件用的周期号：已有（快照合成时取到的）就用，否则取一次最新结算（库里没有为 ""）。
    private func resolveCycleID(_ cached: inout String?) async -> String {
        if let cached { return cached }
        let id = (try? await store.latestSettlement()?.cycleID) ?? ""
        cached = id
        return id
    }

    // MARK: - 载入

    /// 进行中的会话，或最近 5 小时内开始、已结束的那场（重启后仍能在保留期内自评）。
    private func loadIfNeeded() async throws {
        guard !loaded else { return }
        loaded = true
        let at = now()
        if let active = try await store.activeFocusSession() {
            guard let state = FocusSessionRecordMapper.state(active) else {
                logger.error("进行中的会话记录解不开，按无会话处理")
                return
            }
            current = state
            return
        }
        let recent = try await store.focusSessions(from: at.addingTimeInterval(-(FocusConstants.exerciseTimeout + FocusConstants.endStateRetention)), to: at.addingTimeInterval(1))
        if let last = recent.last, let state = FocusSessionRecordMapper.state(last) {
            current = state
            activityEnded = true
        }
    }

    /// 今晨坡度：最新结算非临时且非 TRAVEL 时的状态档；否则 nil（节奏按 Steady）。
    private func statusTierThisMorning() async throws -> StatusTier? {
        guard let settlement = try await store.latestSettlement() else { return nil }
        let facts = SceneInputsBuilder.facts(settlement: settlement, freshness: .current)
        guard facts.isScored, !facts.isTravel else { return nil }
        return facts.statusTier
    }
}
