import Experiment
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
/// Live Activity 的 ActivityKit 约束（Task 9 传下）：`end` 之后不能再 `update`，而结束句要等心率桶——所以收尾时先 `update`
/// 已结束、无句的内容，`computeCost` 拉桶（失败也回喂空桶）后 `reduce(.costComputed)`，再用带句的内容真 `end`，
/// `retention` = 到 `dismissLiveActivity(after:)` 的剩余时长（结束 + 15 分钟）。自评在那之后只改记录与事件，Live Activity 不再动。
/// Live Activity 内容携带未来 3 h 的天气转换（`upcomingWeather`），取自最新场景快照的天气时刻表。
/// When the service loads its session (first use in a process, or after Delete All Data), it ends every card that session does not
/// account for and a leftover card of an ended session (`reconcileLiveActivities(at:)`, WG-1, 1 November 2026).
///
/// **会话操作串行执行**（跨组核验第 6 条）：开始、结束、自评、兜底检查、运动自动收尾各自在 guard 之后、归约之前都有挂起点
///（天气取快照、识别状态、载入），收尾的 effects 与成本回喂里还有更多；actor 可重入，两次操作交错时后到的那次会拿挂起前捕获的
/// 旧状态归约——已收尾的会话被兜底检查的 tick 写回进行中、同一次运动结束收尾两遍、自评与成本回喂互相覆盖。所以每个会改状态的
/// 入口都经 `exclusively` 排队，前一个完整结束（含成本回喂）后下一个才开始。TriggerHub 的每次场景刷新都带一次兜底检查，且不与
/// 运动结束路径合并，这种并发在生产里真实存在。只读的 `currentSession()` 不排队。
///
/// **实验数据通路**（阶段 4 Task 8，规格 9.2）：注入了 `planner` 时，开始前先要计划——每对节奏与实验标签喂给
/// `FocusEvent.start`，单元在计划返回前已写库；会话收尾（本人结束、兜底、运动收尾任一路径）后调 `sessionEnded`，
/// 自评落定后调 `sessionRated`。`planner == nil` 时单一节奏（`rhythm ?? rhythmForTier(tier)`）、无实验标签。
///
/// **精神预报标签**（阶段 4 Task 11，规格 10.3「校准」）：本人结束的读书会话，自评首击落定后落一条 `forecastLabel`
///（参考时刻 = 会话结束，预报输入取场景服务此刻的；`ForecastLabelRecorder`）。自评归到的读段已有分段自评时不落（那一击已为
/// 这一读段落过，`ExperimentPlanning.sessionRated` 的返回值）。写失败只记日志，不挡自评。
/// Since SceneEngine 3.7.0 (research handoff LP2) these are `.sessionRating` labels: kept and identifiable, but they no longer
/// calibrate or score the energy forecast (only declared energy answers do).
public actor FocusSessionService {
    private let store: VitalsStore
    private let scene: SceneService
    private let health: HealthKitSource
    private let activity: any LiveActivityPresenting
    private let notifications: any NotificationScheduling
    private let now: @Sendable () -> Date
    private let idGenerator: @Sendable () -> UUID
    /// 走动通知与 Live Activity 结束句的语言（阶段 5 copy-en）。
    private let language: CopyLanguage
    /// 今晨状态档 → 节奏（`start(kind:rhythm:)` 没给 `rhythm`、也没有 `planner` 时用；`focusMinutes()` too）。默认规格表；组合根传设置页覆盖后的表
    ///（`ExperimentWiring.rhythmForTier(defaults:)`）。
    private let rhythmForTier: @Sendable (StatusTier?) -> Rhythm
    /// 实验数据通路（见类型注释）；nil = 不做实验。
    private let planner: (any ExperimentPlanning)?
    /// 精神预报标签（见类型注释）。
    private let forecastLabels: ForecastLabelRecorder
    private let logger = Logger(subsystem: "com.longroad.app", category: "focus")

    /// 当前会话（进行中或刚结束、还在收尾保留期内可自评）；首次用到时从库里载入。
    private var current: FocusSessionState?
    /// 已从库里载入过（成功才置位；失败下次再试）。
    private var loaded = false
    /// 本场计划里提示决定抽中的读段序号（阶段 7 Task 8）：开会话时从计划的单元取，走动通知据它带一键自评类别。Used where the walks are
    /// scheduled: at the start, and again by `remindOfWalks()` (in a relaunched process it is empty, and those carry no rating).
    private var promptedReadings: Set<Int> = []
    /// 在飞的载入：并发进来的调用等它，不各自读库、也不在载入完成前看到空的 `current`。
    private var loading: Task<Void, any Error>?
    /// Live Activity 是否已 `end`（之后的 `presentLiveActivity` 效果不再执行）。
    private var activityEnded = false
    /// 收尾内容的撤下时刻（`FocusEffect.dismissLiveActivity(after:)`）。
    private var pendingDismissal: Date?
    /// 最近一次交给 presenter 的内容；`tick` 刷新按 `==` 去重。
    private var lastPresented: LiveActivityContent?
    /// 有会话操作在执行（`exclusively`）。
    private var operationInProgress = false
    /// 排队等前一个操作结束的会话操作，先来先办。
    private var operationWaiters: [CheckedContinuation<Void, Never>] = []

    /// `language`：走动通知与 Live Activity 结束句的语言（阶段 5 copy-en；没有缺省值，漏传是编译错误）。
    public init(
        store: VitalsStore, scene: SceneService, health: HealthKitSource,
        activity: any LiveActivityPresenting, notifications: any NotificationScheduling,
        now: @escaping @Sendable () -> Date, idGenerator: @escaping @Sendable () -> UUID,
        rhythmForTier: @escaping @Sendable (StatusTier?) -> Rhythm = { Rhythm.standard(for: $0) },
        planner: (any ExperimentPlanning)? = nil,
        language: CopyLanguage
    ) {
        self.rhythmForTier = rhythmForTier
        self.planner = planner
        self.forecastLabels = ForecastLabelRecorder(store: store, inputs: { await scene.currentForecastInputs() })
        self.store = store
        self.scene = scene
        self.health = health
        self.activity = activity
        self.notifications = notifications
        self.now = now
        self.idGenerator = idGenerator
        self.language = language
    }

    // MARK: - 公开入口

    /// 开始一场会话。`kind == nil` → 当前识别为运动则运动会话，否则读书（规格 10.5 组件按钮）；`rhythm == nil` → 按今晨坡度查
    /// `rhythmForTier`（默认规格表，设置页改过的格用改过的值）。注入了 `planner` 时节奏由实验计划给（显式 `rhythm` 与设置页覆盖
    /// 在计划里优先、那场不随机化，见 `ExperimentPlanner.skipReason(for:)`）。
    /// 已有会话进行中抛 `AppCoreError.sessionAlreadyActive`。`route`：会话开始的组件 reload 是否计预算（组件按钮不计，规格 10.6）。
    ///
    /// 开始前先做一次时钟检查：已到兜底（或识别已判运动结束）却还没收尾的旧会话走正常收尾路径——ended 事件、成本、Live Activity
    /// 收尾都不丢，库里不留 `end == nil` 的孤儿（状态机的 `.start` 不覆盖未收尾的会话）。
    public func start(kind: FocusKind?, rhythm: Rhythm? = nil, route: WidgetReloadRoute = .budgeted) async throws -> FocusSessionState {
        try await exclusively { try await performStart(kind: kind, rhythm: rhythm, route: route) }
    }

    /// Home's focus button ("Focus 40 min", D-UI-25), pressed: a session as `start(kind: nil)` begins one, its first stretch
    /// `saidMinutes` long, which is what the button said. It read them from `focusMinutes()` a moment ago, and the morning's settlement
    /// can have turned the hill since: the later stretches are the new hill's, the first is the one the person was told. nil: the
    /// button named none. A workout has no stretches, so there they count for nothing.
    public func start(saidMinutes: Int?) async throws -> FocusSessionState {
        try await exclusively { try await performStart(kind: nil, rhythm: nil, saidMinutes: saidMinutes, route: .budgeted) }
    }

    private func performStart(
        kind: FocusKind?, rhythm: Rhythm?, saidMinutes: Int? = nil, route: WidgetReloadRoute
    ) async throws -> FocusSessionState {
        try await performCheckTimeout()
        if let current, !current.isEnded {
            throw AppCoreError.sessionAlreadyActive
        }
        let at = now()
        let resolvedKind: FocusKind
        if let kind {
            resolvedKind = kind
        } else {
            resolvedKind = await kindNow()
        }
        let firstReadingMinutes: Int? = resolvedKind == .reading ? saidMinutes : nil
        let tier = try await statusTierThisMorning()
        let upcoming = await upcomingWeather(at: at)
        let id = idGenerator()
        let rhythms: [Rhythm]
        let experimentTag: String?
        if let planner {
            // 计划返回前单元已入库（规格 13「随机化日志：每个单位恰好一条」），再归约 `.start`。
            let plan = await planner.plan(
                sessionID: id, start: at, kind: resolvedKind, tier: tier, explicitRhythm: rhythm, firstReadingMinutes: firstReadingMinutes
            )
            let own: Rhythm = rhythm ?? rhythmForTier(tier)
            rhythms = plan.rhythms.isEmpty ? own.pairs(2, firstReadingMinutes: firstReadingMinutes) : plan.rhythms
            experimentTag = plan.experimentTag
            promptedReadings = NotificationPlan.promptedReadings(plan.units)
        } else {
            rhythms = (rhythm ?? rhythmForTier(tier)).pairs(2, firstReadingMinutes: firstReadingMinutes)
            experimentTag = nil
            promptedReadings = []
        }
        let transition = FocusSessionMachine.reduce(
            current,
            event: .start(kind: resolvedKind, at: at, statusTier: tier, rhythms: rhythms, id: id, experimentTag: experimentTag),
            upcomingWeather: upcoming,
            language: language
        )
        activityEnded = false
        pendingDismissal = nil
        lastPresented = nil
        try await apply(transition, at: at, isStart: true, upcoming: upcoming, route: route)
        guard let started = current, !started.isEnded else { throw AppCoreError.noSession }
        return started
    }

    /// 结束当前会话。`.user` → 本人点结束；`.auto` → 运动收尾；`.timeout` → 时钟检查（只在已到兜底时刻才真结束）。
    /// 返回结束后的状态与成本；没有进行中的会话返回 nil。`route` 同 `start`。
    public func end(reason: EndReason, route: WidgetReloadRoute = .budgeted) async throws -> (state: FocusSessionState, cost: FocusCost)? {
        try await exclusively { try await performEnd(reason: reason, route: route) }
    }

    private func performEnd(reason: EndReason, route: WidgetReloadRoute) async throws -> (state: FocusSessionState, cost: FocusCost)? {
        try await loadIfNeeded()
        let at = now()
        guard let current, !current.isEnded else { return nil }
        let event: FocusEvent = switch reason {
        case .user: .userEnd(at: at)
        case .auto: .exerciseEnded(at: at)
        case .timeout: .tick(at: at)
        }
        let upcoming = await upcomingWeather(at: at)
        try await apply(
            FocusSessionMachine.reduce(current, event: event, upcomingWeather: upcoming, language: language), at: at, isStart: false, upcoming: upcoming, route: route
        )
        guard let ended = self.current, ended.isEnded, let cost = ended.cost else { return nil }
        return (ended, cost)
    }

    /// 一次点击自评：事件 `selfRating` 是真相，记录列是副本。`sessionID`: the session the rating is for; the app's end sheet
    /// and a Live Activity button each name their own. When it is not the current session, or that session has not ended, the
    /// call throws `AppCoreError.noSession` rather than landing on another session.
    public func rate(_ rating: SelfRating, sessionID: UUID) async throws {
        try await exclusively { try await performRate(rating, sessionID: sessionID) }
    }

    private func performRate(_ rating: SelfRating, sessionID: UUID) async throws {
        try await loadIfNeeded()
        guard let current, current.isEnded, current.id == sessionID else { throw AppCoreError.noSession }
        let at = now()
        let upcoming = await upcomingWeather(at: at)
        try await apply(FocusSessionMachine.reduce(current, event: .rate(rating, at: at), upcomingWeather: upcoming, language: language), at: at, isStart: false, upcoming: upcoming)
        // 首击落定（状态机对已评的会话忽略第二次点击）才进实验单元与精神预报标签。归到的读段已有分段自评时，那一击已落过
        // 这一读段的标签，这里不再落（同一读段只一条）。
        if current.selfRating == nil, let rated = self.current, rated.selfRating == rating {
            let segmentAlreadyRated = await planner?.sessionRated(rated, rating: rating, at: at) ?? false
            if !segmentAlreadyRated, let reference = ForecastLabelRecorder.referenceTime(forSession: rated) {
                await forecastLabels.record(rating: rating, referenceTime: reference, at: at)
            }
        }
    }

    /// 前台与后台任务的时钟检查：运动会话看识别是否已判运动结束；到兜底时刻则收尾；否则刷新 Live Activity 内容（按 `==` 去重）。
    ///
    /// 设备锁定时**不收尾**（跨组核验第 7 条）：收尾的成本四量要读心率桶，锁屏读不到会按空桶定稿（覆盖 0、只说坐了多久），
    /// 成本只在收尾时算一次，解锁后再没有路径重算。推迟不改变结果——状态机把兜底收尾的结束时刻钳在兜底时刻，运动收尾用识别
    /// 记下的结束时刻，解锁后的触发（触发 3 的场景刷新带着这次检查）照样收尾。未到收尾的检查照常刷新 Live Activity 内容。
    public func checkTimeout() async throws {
        try await exclusively { try await performCheckTimeout(deferEndingWhileLocked: true) }
    }

    /// - `deferEndingWhileLocked`：这次检查若要收尾而设备锁定，就不执行（见 `checkTimeout`）。`start` 前的检查传 false：
    ///   本人开新会话时旧会话必须先收尾，否则开不了。
    private func performCheckTimeout(deferEndingWhileLocked: Bool = false) async throws {
        try await loadIfNeeded()
        guard let current, !current.isEnded else { return }
        let at = now()
        let upcoming = await upcomingWeather(at: at)
        let transition: FocusTransition
        if current.kind == .exercise,
           let recognizedEnd = await scene.recognitionState().lastExerciseEnd,
           recognizedEnd > current.start {
            transition = FocusSessionMachine.reduce(
                current, event: .exerciseEnded(at: recognizedEnd), upcomingWeather: upcoming, language: language
            )
        } else {
            transition = FocusSessionMachine.reduce(current, event: .tick(at: at), upcomingWeather: upcoming, language: language)
        }
        if deferEndingWhileLocked, transition.state?.isEnded == true, await !scene.isProtectedDataAvailable() {
            logger.notice("设备锁定，会话收尾推迟到解锁后（成本要读心率桶；结束时刻由状态机钳定，推迟不改变它）")
            return
        }
        try await apply(transition, at: at, isStart: false, upcoming: upcoming)
    }

    /// 活动识别或 HealthKit 锻炼交付判定运动结束：只对运动会话生效（读书会话的状态机忽略），且结束时刻必须晚于会话开始——
    /// 开始之前就结束的锻炼（刚跑完步再开运动专注、交付晚到）不是这场会话的结束，否则会被钳到开始时刻、零时长收尾。
    /// 与 `checkTimeout` 的识别路径同一个条件。
    public func exerciseEnded(at end: Date) async {
        do {
            try await exclusively { try await performExerciseEnded(at: end) }
        } catch {
            logger.error("运动会话自动收尾失败：\(String(describing: error), privacy: .public)")
        }
    }

    private func performExerciseEnded(at end: Date) async throws {
        try await loadIfNeeded()
        guard let current, !current.isEnded, current.kind == .exercise, end > current.start else { return }
        let at = now()
        let upcoming = await upcomingWeather(at: at)
        try await apply(FocusSessionMachine.reduce(current, event: .exerciseEnded(at: end), upcomingWeather: upcoming, language: language), at: at, isStart: false, upcoming: upcoming)
    }

    /// 组件按钮上的字已落后于真实状态、这次按下什么都不改（`FocusToggle.Action.none`）：按真实会话重写一次场景快照
    ///（会话开始时快照可能没写成，这里补上姿态时刻表），再不计预算地 reload，让组件换到真实状态。写快照失败（锁屏）只 reload。
    public func refreshWidgetForButton() async {
        await exclusively {
            var state: FocusSessionState?
            do {
                try await loadIfNeeded()
                state = current
            } catch {
                logger.error("组件按钮刷新时载入会话失败，按没有会话重写快照：\(String(describing: error), privacy: .public)")
            }
            var cycleID: String?
            do {
                cycleID = try await scene.refreshForSession(state)
            } catch AppCoreError.erasureFenced {
                logger.notice("数据删除开始过，组件按钮的会话快照不写（写入栅栏），只 reload")
            } catch {
                logger.error("组件按钮刷新时场景快照写入失败，只 reload：\(String(describing: error), privacy: .public)")
            }
            let active = state.map { !$0.isEnded } ?? false
            await scene.reloadForWidgetButton(active ? .sessionStart : .sessionEnd, cycleID: await resolveCycleID(&cycleID))
        }
    }

    /// Schedules the running session's walks that are still ahead once more ("Remind me then", D-UI-25, 25 December 2026): they are
    /// scheduled at the start of every session, and what is scheduled before the person has allowed notifications is not kept. The
    /// same ids, so an announcement that was kept is replaced and never doubled. No session, or none ahead: nothing.
    public func remindOfWalks() async throws {
        try await exclusively {
            try await loadIfNeeded()
            guard let current, !current.isEnded else { return }
            let at: Date = now()
            let ahead: [NotificationRequestSpec] = NotificationPlan.requests(
                for: current, language: language, promptedReadings: promptedReadings
            ).filter { $0.at > at }
            guard !ahead.isEmpty else { return }
            await notifications.schedule(ahead)
        }
    }

    /// The minutes Home's focus button names before it is pressed ("Focus 40 min", D-UI-25): the first stretch of the session that
    /// `start(kind: nil)` would begin now, the day's own length. With a `planner` as well: a session's first stretch is not drawn
    /// (`rhythm-2x2-v2`, `docs/plans/2026-12-25-focus-first-stretch.md`). The press hands them back (`start(saidMinutes:)`). nil while a
    /// workout is recognised, whose session has no stretches. Reads only, so it does not queue with the session's operations.
    public func focusMinutes() async throws -> Int? {
        guard await kindNow() == .reading else { return nil }
        return rhythmForTier(try await statusTierThisMorning()).readingMinutes
    }

    /// The kind a start that names none gets (spec 10.5): a workout recognised now makes it an exercise session, anything else reading.
    private func kindNow() async -> FocusKind {
        await scene.recognitionState().current == .exercising ? .exercise : .reading
    }

    /// 当前会话（进行中或保留期内）；没有为 nil。
    public func currentSession() async throws -> FocusSessionState? {
        try await loadIfNeeded()
        return current
    }

    /// 删除全部数据（阶段 5 B 线 R-P5-B11）：忘掉内存里的会话与 Live Activity 的呈现状态，下次用到时从（已清空的）库重新载入。
    /// 排在在飞的会话操作之后执行：它们写完之后库才被清，之后不会再有写回删掉的会话行的操作。Live Activity 本身由系统清理一步结束。
    public func forgetAfterErasure() async {
        await exclusively {
            current = nil
            loaded = false
            loading = nil
            activityEnded = false
            pendingDismissal = nil
            lastPresented = nil
        }
    }

    // MARK: - 串行

    /// 会话操作的互斥（类型注释「会话操作串行执行」）：前一个操作完整结束（含成本回喂）后才执行 `body`，排队先来先办。
    /// `body` 里不得再调经这里的公开入口（会自等死锁）——内部复用走 `perform…`。
    private func exclusively<T>(_ body: () async throws -> T) async rethrows -> T {
        if operationInProgress {
            await withCheckedContinuation { operationWaiters.append($0) }
        } else {
            operationInProgress = true
        }
        defer {
            // 有人排队就把执行权直接交给队首（`operationInProgress` 保持 true），否则放开。
            if operationWaiters.isEmpty {
                operationInProgress = false
            } else {
                operationWaiters.removeFirst().resume()
            }
        }
        return try await body()
    }

    // MARK: - effects

    /// - `route`：`.reloadWidget` 效果走哪条路（组件按钮不计预算）；时钟检查、自评、运动收尾都是 `.budgeted`。
    private func apply(
        _ transition: FocusTransition, at: Date, isStart: Bool, upcoming: [UpcomingWeather], route: WidgetReloadRoute = .budgeted
    ) async throws {
        let changed = transition.state != current
        guard changed || !transition.effects.isEmpty else { return }
        // 这次转换是否把进行中的会话收尾（任一结束路径：本人结束、兜底 tick、运动收尾、开始前的兜底检查）。
        let endsSession = current.map { !$0.isEnded } == true && transition.state?.isEnded == true
        current = transition.state
        // 状态没变（进行中的 tick 只刷新 Live Activity 内容）就不再落库：记录是状态的投影，同一状态重写是一次空事务。
        if changed, let state = current {
            try await store.upsertFocusSession(try FocusSessionRecordMapper.snapshot(state))
        }
        // 会话开始 / 结束改变姿态覆盖与姿态时刻表：先把快照写好，再让 reload 效果把它送到组件。
        // 事件与 reload 挂的周期号在一次转换里只取一次：快照合成时取到的就用它。
        var cycleID: String?
        if transition.effects.contains(where: { if case .reloadWidget = $0 { return true } else { return false } }) {
            do {
                cycleID = try await scene.refreshForSession(current)
            } catch AppCoreError.erasureFenced {
                // 会话读到的是删除之前的结算：快照不写（R-P5-B16）。删除之后的库没有结算时，app 屏与组件照「还没有结算」画线稿 + 会话姿态。
                logger.notice("数据删除开始过，会话快照不写（写入栅栏）")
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
                    await notifications.schedule(
                        NotificationPlan.requests(for: state, language: language, promptedReadings: promptedReadings)
                    )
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
                let budgetReason: ReloadBudget.Reason = reason == .sessionStart ? .sessionStart : .sessionEnd
                let reloadCycleID = await resolveCycleID(&cycleID)
                switch route {
                case .budgeted:
                    await scene.reload(budgetReason, cycleID: reloadCycleID)
                case .widgetButton:
                    await scene.reloadForWidgetButton(budgetReason, cycleID: reloadCycleID)
                }
            }
        }
        // 成本放到最后：状态机要求先呈现「已结束、无句」，再回喂结束句（Task 9 传下）。
        if let until = costUntil {
            try await computeCost(until: until, at: at, upcoming: upcoming)
        }
        // 实验单元的结束字段与段结局（阶段 4 Task 8）：放在成本与 Live Activity 收尾之后，不拖慢收尾的呈现。
        if endsSession, let ended = current, ended.isEnded {
            await planner?.sessionEnded(ended)
        }
    }

    private func present(_ content: LiveActivityContent, isStart: Bool) async {
        guard let state = current else { return }
        let content = Self.redrawingAtWeatherChange(content)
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

    /// An exercise session is one segment up to its timeout, so nothing redraws its Live Activity while the app sleeps, and a
    /// weather change that has passed would keep reading as upcoming. Its `staleDate` (the timeout) moves to the first change
    /// ahead when that is earlier: the system redraws the activity then, and `WidgetCore.FocusActivityPresentation` names no
    /// change on a stale content (going stale happens once, so a second change it named could pass unseen). Each clock check
    /// while the app runs rebuilds the content with the changes still ahead (`upcomingWeather(at:)`), so `staleDate` moves on to
    /// the next one and the change is named again until then. Reading and walking content keep `staleDate` at the segment's end,
    /// where the view switches to the next segment (`isStale`), which a content goes through only once.
    static func redrawingAtWeatherChange(_ content: LiveActivityContent) -> LiveActivityContent {
        guard !content.isEnded, content.current?.kind == .exercising,
              let change = content.upcomingWeather.map(\.at).min(),
              change < (content.staleDate ?? .distantFuture) else { return content }
        return LiveActivityContent(
            current: content.current, next: content.next, staleDate: change, posture: content.posture, isEnded: content.isEnded,
            costSentence: content.costSentence, awaitingRating: content.awaitingRating, upcomingWeather: content.upcomingWeather
        )
    }

    /// 拉 `[start, until)` 的心率桶（只查心率一列，栅格锚在会话开始）算成本四量；拉桶失败回喂空桶（覆盖 0，弹层只有结束句、没有数字）；
    /// HR_base 不可得同样按空桶。
    /// 回喂 `.costComputed` 后用带句的内容真 `end` Live Activity。
    private func computeCost(until: Date, at: Date, upcoming: [UpcomingWeather]) async throws {
        guard let state = current else { return }
        var buckets: [HeartRateBucket] = []
        var baseline = 0.0
        if let resolved = await scene.heartRateBaseline() {
            baseline = resolved
            do {
                buckets = try await health.heartRateBuckets(from: state.start, to: until)
            } catch {
                logger.error("成本四量拉桶失败，按空桶回喂：\(String(describing: error), privacy: .public)")
            }
        } else {
            logger.notice("HR_base 不可得，成本四量没有心率")
        }
        let cost = FocusCostCalculator.cost(session: state, buckets: buckets, baseline: baseline, until: until)
        let transition = FocusSessionMachine.reduce(
            state, event: .costComputed(cost, at: at), upcomingWeather: upcoming, language: language
        )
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

    /// 结束句到达后才真 `end`（Task 9 传下：ActivityKit `end` 后不能 update）。
    private func endActivity(with content: LiveActivityContent, at: Date) async {
        guard let state = current, !activityEnded else { return }
        let retention = max(0, (pendingDismissal ?? at.addingTimeInterval(FocusConstants.endStateRetention)).timeIntervalSince(at))
        await activity.end(sessionID: state.id, content: content, retention: retention)
        activityEnded = true
        lastPresented = content
    }

    private func record(_ entry: FocusLogEntry, cycleID: String) async throws {
        try await store.appendEvent(cycleID: cycleID, kind: entry.kind, detail: try FocusSessionCodec.encodeLogEntry(entry), at: entry.at)
    }

    /// 本次转换挂事件用的周期号：已有（快照合成时取到的）就用，否则取一次最新结算（库里没有为 ""）。
    private func resolveCycleID(_ cached: inout String?) async -> String {
        if let cached { return cached }
        let id = (try? await store.latestSettlement()?.cycleID) ?? ""
        cached = id
        return id
    }

    /// Live Activity 携带的未来天气转换（规格 10.3「预报窗 3 h」，计划附录 B 第 5 条）：最新场景快照天气时刻表里
    /// `(at, at + forecastWindow]` 内的转换。天空空白（睡眠记录缺失等）时时刻表不生效，给空；读不到快照也给空，会话照常。
    private func upcomingWeather(at: Date) async -> [UpcomingWeather] {
        guard let row = try? await store.latestSceneSnapshot(),
              let snapshot = try? SceneSnapshotCodec.decode(row.payload),
              !snapshot.base.sketch.contains(.emptySky) else { return [] }
        // 预报窗 3 h 是固定值（规格 10.3 参数表），不随个人参数校准；时刻表本身已按个人参数算进快照。
        let horizon = at.addingTimeInterval(SceneConstants.Forecast.forecastWindow)
        return snapshot.weatherTimeline
            .filter { $0.at > at && $0.at <= horizon }
            .map { UpcomingWeather(at: $0.at, weather: $0.weather.rawValue) }
    }

    // MARK: - 载入

    /// 首次用到时从库里载入；成功才记为已载入（读库失败下次再试，不把库里进行中的会话当作不存在）。
    /// 载入期间进来的调用等同一个载入任务，不会在 `current` 还是空的时候就往下走（例如再开一场）。
    private func loadIfNeeded() async throws {
        if loaded { return }
        if let loading {
            return try await loading.value
        }
        let task = Task { try await self.loadFromStore() }
        loading = task
        do {
            try await task.value
            loaded = true
            loading = nil
        } catch {
            loading = nil
            throw error
        }
    }

    /// 进行中的会话，或最近 5 小时内开始、已结束的那场（重启后仍能在保留期内自评）。Then the Live Activities are brought in line
    /// with what was loaded (`reconcileLiveActivities(at:)`).
    private func loadFromStore() async throws {
        let at = now()
        if let active = try await store.activeFocusSession() {
            if let state = FocusSessionRecordMapper.state(active) {
                current = state
            } else {
                logger.error("进行中的会话记录解不开，按无会话处理")
            }
        } else {
            let recent = try await store.focusSessions(from: at.addingTimeInterval(-(FocusConstants.exerciseTimeout + FocusConstants.endStateRetention)), to: at.addingTimeInterval(1))
            if let last = recent.last, let state = FocusSessionRecordMapper.state(last) {
                current = state
                activityEnded = true
            }
        }
        await reconcileLiveActivities(at: at)
    }

    /// WG-1 (1 November 2026): after a load, no Live Activity is left showing a session the store does not hold as current, or a
    /// session as running after it has ended. ActivityKit keeps a card it is never told to end for eight hours, then up to four
    /// more on the Lock Screen, and only this process ends cards. So every card but the loaded session's ends at once
    /// (`endAll(except:)`; every card when none was loaded, as for a session that ended before the load window). When the loaded
    /// session has ended, its own card is ended with the session's end state for what is left of its retention (at once when that
    /// has passed): the process can die between writing the end and ending the card, which waits for the cost's heart-rate read,
    /// and nothing else would end it; a card that had been ended already keeps its content (`LiveActivityPresenting.end`). A
    /// running session's card stays, and the next clock check redraws it (`lastPresented` is nil after a load).
    private func reconcileLiveActivities(at: Date) async {
        await activity.endAll(except: current?.id)
        guard let ended = current, ended.isEnded, let end = ended.end else { return }
        let drawnAt = max(at, end)
        let content = LiveActivityContentBuilder.content(
            for: ended, at: drawnAt, cost: ended.cost, upcomingWeather: await upcomingWeather(at: drawnAt), language: language
        )
        let dismissal = end.addingTimeInterval(FocusConstants.endStateRetention)
        await activity.end(sessionID: ended.id, content: content, retention: max(0, dismissal.timeIntervalSince(at)))
    }

    /// 今晨坡度：此刻的结算事实（新鲜度已改写）已 SCORED、非临时、非 TRAVEL 时的状态档；否则 nil（节奏按 Steady）。
    /// 与组件画坡度用同一个判断：结算陈旧（WHOOP 断连）或今晨待打分时，不按几天前 / 昨天的档排节奏（规格 10.6）。
    private func statusTierThisMorning() async throws -> StatusTier? {
        guard let facts = try await scene.currentFacts(), facts.isScored, !facts.isProvisional, !facts.isTravel else { return nil }
        return facts.statusTier
    }
}
