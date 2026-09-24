import ActionEngine
import Foundation
import HealthKitSource
import Ingestion
import ModelEngine
import os
import Storage
import VitalsCore

/// 动作引擎在主 app 进程里的服务（规格第 8 节；阶段 4b Task 16）：决定只在这里做，决定与采纳只落**事件表**，可复盘。
///
/// **结算成功后**（`afterSettlement()`，触发中枢在场景刷新**之前**调，规则 C）按序做三件事：
/// 1. **到期校准**（规格 8.1、裁定 R-A13）：`TriggerCalibrator.isDue` 那次结算读首个已打分周期以来的历史、回放首 60 天，**先落** `actionTriggerCalibration`
///    事件、**再存**状态（App Group `"action.triggerCalibration"`）——被杀在两步之间，下次补跑得出同一结果。当天的决定就用新阈值。
/// 2. **窗口已关的采纳**（`ActionService+Adoption`）：近 14 天的有效决定里窗口已关、还没有采纳事件的，各判一次、落一条
///   `actionAdoption`；E 与没投放的决定没有窗口、不落；W 在送出的 W 周报过 7 天后判，挂最新结算周期。输入暂时取不到时顺延（裁定 R-A19）。
/// 3. **今天的决定**（规则 B，粘性 + 安全降级）：最新结算的周期还没有决定 → 落 `ActionSelector.decideDay` 的结果；已有决定时，重算的
///    显示内容相同 → 不落；不同但不是安全降级 → 保持首条、不落（修正、迟到的 Apple 数据不改已显示的动作，画面不来回跳）；
///    是安全降级（重算时急性激活、而首条是 A / B / C）→ 追加重算结果，`supersedesDecidedAt` = 首条的决定时刻。
///
/// 周报重算时（`weeklyCandidate`，`ActionService+Weekly`）给 W 候选；HealthKit 读失败回退本周缓存。
///
/// **输入**：历史按 `ActionInputsBuilder` 从库里组装（近 `AppCoreConstants.Action.historyLookbackDays` 天的结算与 `engineRun`、
/// 全部周期与 recovery、同窗的睡眠与 Apple 日聚合）；首个打分日、事后改标、跨源一致性、HealthKit 与 WHOOP 锻炼经 `ActionSources`。
/// 时刻只经注入的 `now`，日历由组合根给（app 的日历：字幕时窗与采纳窗口的当地钟点）。
///
/// **串行**：各入口按到达顺序排队（同 `NotificationCoordinator`）：并发的两次结算不会各落一条同周期的决定。
/// 读库或落事件失败只记日志、不向上抛（触发是尽力而为，下一次结算会再来）。
public actor ActionService {

    /// 一次组装好的历史（`loadHistory`）。
    struct History: Sendable {
        /// 有结算的周期，按 `dayIndex` 升序。
        let days: [ActionDay]
        let byIndex: [Int: ActionDay]
        let byCycle: [String: ActionDay]
        /// 读到的 `engineRun` 输出，按记录时刻升序。
        let engineRuns: [DailyEngineOutput]
        /// 库里全部周期（累计打分夜数用）。
        let cycles: [CycleRecord]
        let recoveries: [CycleID: RecoveryRecord]
        let relabels: [Int: ContextLabel]
        let firstScoredDayIndex: Int?

        init(
            days: [ActionDay], engineRuns: [DailyEngineOutput], cycles: [CycleRecord], recoveries: [CycleID: RecoveryRecord],
            relabels: [Int: ContextLabel], firstScoredDayIndex: Int?
        ) {
            self.days = days
            var byIndex: [Int: ActionDay] = [:]
            var byCycle: [String: ActionDay] = [:]
            for day in days {
                byIndex[day.dayIndex] = day
                byCycle[day.cycleID] = day
            }
            self.byIndex = byIndex
            self.byCycle = byCycle
            self.engineRuns = engineRuns
            self.cycles = cycles
            self.recoveries = recoveries
            self.relabels = relabels
            self.firstScoredDayIndex = firstScoredDayIndex
        }

        /// 被 R3 改标 TRANSIENT_IMMUNE 的下标：这些夜的红不算急性激活（R-A16）。
        var revisedTransientDays: Set<Int> {
            Set(relabels.filter { $0.value == .transientImmune }.keys)
        }

        /// 周期的开始时刻。
        func cycleStart(_ cycleID: String) -> Date? {
            cycles.first { $0.cycleID.rawValue == cycleID }?.start
        }
    }

    let store: VitalsStore
    let sources: ActionSources
    let defaults: SharedDefaults
    let profile: UserProfile
    let now: @Sendable () -> Date
    let calendar: Calendar
    let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "action")
    /// `engineRun` 的 detail 是 `EngineService` 的默认日期口径（其中没有日期），用普通解码器。
    static let engineRunDecoder = JSONDecoder()
    /// 串行队列的队尾。
    private var queueTail: Task<Void, Never>?

    /// 生产装配（`ActionWiring.service`）：外部量走 `ActionSources.live`，锻炼经 `MergedWorkoutReader`（WHOOP 读库 + Apple 现查）。
    public init(
        store: VitalsStore, engine: EngineService, health: HealthKitSource, defaults: SharedDefaults,
        profile: UserProfile, now: @escaping @Sendable () -> Date, calendar: Calendar
    ) {
        self.init(
            store: store,
            sources: .live(engine: engine, health: health, workouts: MergedWorkoutReader(store: store, health: health)),
            defaults: defaults, profile: profile, now: now, calendar: calendar
        )
    }

    /// 外部量由调用方给（测试注入假的；见 `ActionSources`）。
    public init(
        store: VitalsStore, sources: ActionSources, defaults: SharedDefaults,
        profile: UserProfile, now: @escaping @Sendable () -> Date, calendar: Calendar
    ) {
        self.store = store
        self.sources = sources
        self.defaults = defaults
        self.profile = profile
        self.now = now
        self.calendar = calendar
    }

    // MARK: - 入口

    /// 结算成功后：到期校准 → 窗口已关的采纳 → 今天的决定（粘性 + 安全降级）。见类型注释。
    public func afterSettlement() async {
        await serially { await self.runAfterSettlement() }
    }

    /// 当前的派生触发校准状态（App Group；没有或解不开为 `initial`）。
    public func calibrationState() -> TriggerCalibrationState {
        guard let data = defaults.data(forKey: AppCoreConstants.Action.calibrationDefaultsKey) else { return .initial }
        do {
            return try CanonicalJSON.decode(TriggerCalibrationState.self, from: data)
        } catch {
            logger.error("校准状态解不开，按未校准：\(String(describing: error), privacy: .public)")
            return .initial
        }
    }

    // MARK: - 结算后

    private func runAfterSettlement() async {
        let at = now()
        let since = at.addingTimeInterval(-TimeInterval(AppCoreConstants.Action.historyLookbackDays) * 86_400)
        let latest: DailySettlementSnapshot
        let history: History
        let decisions: [String: DailyActionDecision]
        var adoptions: [ActionAdoption]
        do {
            guard let settlement = try await store.latestSettlement() else { return }
            latest = settlement
            history = try await loadHistory(since: since)
            decisions = try await ActionEventLog.effectiveDecisions(store: store, since: since)
            adoptions = try await ActionEventLog.adoptions(store: store)
        } catch {
            logger.error("动作输入读库失败，本次不决定：\(String(describing: error), privacy: .public)")
            return
        }
        let today = history.byCycle[latest.cycleID]
        var calibration = calibrationState()
        if let today {
            calibration = await calibrateIfDue(today: today, history: history, state: calibration, at: at)
        }
        adoptions += await judgeAdoptions(
            history: history, decisions: decisions, adoptions: adoptions, latestCycleID: latest.cycleID, at: at
        )
        guard let today else {
            logger.notice("最新结算的周期 \(latest.cycleID, privacy: .public) 对不上引擎行（还没有引擎输出），今天不决定")
            return
        }
        await decide(today: today, history: history, decisions: decisions, adoptions: adoptions, calibration: calibration, at: at)
    }

    /// 到期（`TriggerCalibrator.isDue`）才校准：读最早一个已打分周期以来的历史（首 60 天可能早已出了近期窗，例如升级那天已过第 60 天的
    /// 老用户）→ 回放 → 先落事件、再存状态。失败保持原状态。
    private func calibrateIfDue(
        today: ActionDay, history: History, state: TriggerCalibrationState, at: Date
    ) async -> TriggerCalibrationState {
        guard let first = history.firstScoredDayIndex,
              TriggerCalibrator.isDue(state: state, firstScoredDayIndex: first, todayDayIndex: today.dayIndex) else { return state }
        do {
            // 首 60 天的结算与 `engineRun` 都记在最早一个已打分周期开始之后（引擎的首个打分日就是它的行，冷启动重置后只会更晚）：
            // 从它往前两天读起即覆盖 [first, first + 59]，不整表解码更早的 `engineRun`。
            let firstScoredStart = history.cycles
                .filter { history.recoveries[$0.cycleID]?.scoreState.hasScore ?? false }
                .map(\.start)
                .min()
            let full = try await loadHistory(since: firstScoredStart?.addingTimeInterval(-2 * 86_400) ?? .distantPast)
            let result = TriggerCalibrator.calibrate(
                days: full.days, firstScoredDayIndex: first, ageYears: profile.ageYears, revised: full.revisedTransientDays
            )
            try await store.appendEvent(
                cycleID: today.cycleID, kind: AppCoreConstants.Action.calibrationEventKind,
                detail: try CanonicalJSON.encode(result.run), at: at
            )
            defaults.set(try CanonicalJSON.encode(result.state), forKey: AppCoreConstants.Action.calibrationDefaultsKey)
            logger.notice(
                "派生触发已校准（首个打分日 \(first, privacy: .public)）：θ₂ = \(result.state.thresholds.behaviorAgeYears, privacy: .public)，m₃ = \(result.state.thresholds.microlifeMargin, privacy: .public)"
            )
            return result.state
        } catch {
            logger.error("派生触发校准失败，保持原阈值：\(String(describing: error), privacy: .public)")
            return state
        }
    }

    /// 今天的决定（规则 B）：组装输入 → `decideDay` → 粘性判定 → 需要时落一条 `actionDecision`。
    /// - decisions：近 `historyLookbackDays` 天的有效决定（按周期）；adoptions：全部采纳（含这次刚判的）。
    private func decide(
        today: ActionDay, history: History, decisions: [String: DailyActionDecision], adoptions: [ActionAdoption],
        calibration: TriggerCalibrationState, at: Date
    ) async {
        do {
            let t = today.dayIndex
            let lookback = ActionConstants.decisionLookbackDays
            let window = (t - lookback)..<t

            // 投放记录与昨天的决定按周期号对到**当前**的行下标（引擎行下标会因回填插入更早的周期而整体平移）。
            let issued = decisions.values.compactMap { decision -> IssuedAction? in
                guard let record = decision.issued else { return nil }
                let index = history.byCycle[decision.cycleID]?.dayIndex ?? decision.dayIndex
                guard window.contains(index) else { return nil }
                return IssuedAction(
                    dayIndex: index, action: record.action, variant: record.variant, consolidatedAfter: record.consolidatedAfter
                )
            }.sorted { $0.dayIndex < $1.dayIndex }
            let yesterday = history.byIndex[t - 1].flatMap { decisions[$0.cycleID] }.map { Self.reindexed($0, to: t - 1) }
            let yesterdayAdoption = yesterday.flatMap { decision in
                adoptions.last { $0.cycleID == decision.cycleID }?.outcome
            }
            let first = history.firstScoredDayIndex
            let context = TriggerContext(
                ageYears: profile.ageYears,
                daysSinceFirstScored: first.map { max(0, t - $0) } ?? 0,
                scoredNights: ActionInputsBuilder.scoredNights(
                    cycles: history.cycles, recoveries: history.recoveries, through: history.cycleStart(today.cycleID) ?? at
                ),
                hrvNights: ActionInputsBuilder.hrvNights(engineRuns: history.engineRuns),
                thresholds: calibration.thresholds(forFirstScoredDayIndex: first),
                revisedTransientDays: history.revisedTransientDays
            )
            let decision = ActionSelector.decideDay(DayDecisionInputs(
                today: today,
                history: history.days.filter { window.contains($0.dayIndex) },
                issued: issued,
                yesterdayDecision: yesterday,
                yesterdayAdoption: yesterdayAdoption,
                context: context,
                deviceInconsistent: await sources.deviceInconsistent(),
                decidedAt: at,
                calendar: calendar
            ))
            guard let record = Self.recordable(existing: decisions[today.cycleID], recomputed: decision) else { return }
            try await store.appendEvent(
                cycleID: today.cycleID, kind: AppCoreConstants.Action.decisionEventKind,
                detail: try CanonicalJSON.encode(record), at: at
            )
            logger.info(
                "周期 \(today.cycleID, privacy: .public) 的动作：\(record.action.rawValue, privacy: .public)\(record.supersedesDecidedAt == nil ? "" : "（安全降级）", privacy: .public)"
            )
        } catch {
            logger.error("今天的动作决定失败：\(String(describing: error), privacy: .public)")
        }
    }

    // MARK: - 粘性与安全降级（规则 B）

    /// 要落的那条；nil = 不落。见类型注释第 3 条。
    static func recordable(existing: DailyActionDecision?, recomputed: DailyActionDecision) -> DailyActionDecision? {
        guard let existing else { return recomputed }
        if sameOutcome(existing, recomputed) { return nil }
        guard recomputed.evaluation.acuteActive, downgradableActions.contains(existing.action) else { return nil }
        return superseding(recomputed, firstDecidedAt: existing.decidedAt)
    }

    /// 急性激活时要撤下的动作（规格 8.1 禁忌：急性期只留 {D, E}）。
    static let downgradableActions: Set<ActionID> = [.walk, .bedtime, .extraSleep]

    /// 显示内容相同：同一动作、参数、措辞、巩固对象与文案。时窗随决定时刻而变，不比（首条显示过的那一个为准）。
    static func sameOutcome(_ lhs: DailyActionDecision, _ rhs: DailyActionDecision) -> Bool {
        lhs.action == rhs.action && lhs.parameters == rhs.parameters && lhs.variant == rhs.variant
            && lhs.consolidatedAfter == rhs.consolidatedAfter && lhs.text == rhs.text
    }

    /// 替代决定：同一条，记下被替代的首条的决定时刻。
    static func superseding(_ decision: DailyActionDecision, firstDecidedAt: Date) -> DailyActionDecision {
        copy(decision, dayIndex: decision.dayIndex, supersedesDecidedAt: firstDecidedAt)
    }

    /// 同一条决定挂到当前的行下标（回填插入更早的周期后引擎行整体平移；`DayDecisionInputs.yesterdayDecision` 按下标认昨天）。
    static func reindexed(_ decision: DailyActionDecision, to dayIndex: Int) -> DailyActionDecision {
        guard decision.dayIndex != dayIndex else { return decision }
        return copy(decision, dayIndex: dayIndex, supersedesDecidedAt: decision.supersedesDecidedAt)
    }

    private static func copy(_ decision: DailyActionDecision, dayIndex: Int, supersedesDecidedAt: Date?) -> DailyActionDecision {
        DailyActionDecision(
            cycleID: decision.cycleID, dayIndex: dayIndex, decidedAt: decision.decidedAt, action: decision.action,
            chosenSource: decision.chosenSource, parameters: decision.parameters, variant: decision.variant,
            consolidatedAfter: decision.consolidatedAfter, text: decision.text, morning: decision.morning, evening: decision.evening,
            evaluation: decision.evaluation, blocked: decision.blocked, deviceInconsistent: decision.deviceInconsistent,
            engineVersion: decision.engineVersion, libraryTag: decision.libraryTag, supersedesDecidedAt: supersedesDecidedAt
        )
    }

    // MARK: - 读库

    /// 组装 `since` 以来的历史：结算与 `engineRun`（按结算 / 记录时刻）、全部周期与 recovery、`since` 前两天起的睡眠与 Apple 日聚合
    ///（最早一天的「昨日」步数与主睡眠）、事后改标与首个打分日。`engineRun` 解不开的跳过。
    func loadHistory(since from: Date) async throws -> History {
        let margin: TimeInterval = 2 * 86_400
        let settlements = try await store.settlements(from: from, to: .distantFuture)
        var engineRuns: [DailyEngineOutput] = []
        for event in try await store.events(kind: EngineService.engineRunEventKind, from: from, to: .distantFuture) {
            guard let output = try? Self.engineRunDecoder.decode(DailyEngineOutput.self, from: event.detail) else {
                logger.notice("engineRun 事件解不开，跳过（周期 \(event.cycleID, privacy: .public)）")
                continue
            }
            engineRuns.append(output)
        }
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        let recoveries = try await store.recoveries(forCycles: cycles.map(\.cycleID))
        let sleeps = try await store.sleeps(from: from.addingTimeInterval(-margin), to: .distantFuture)
        let dailies = try await store.appleDailies(from: from.addingTimeInterval(-margin), to: .distantFuture)
        let relabels = await sources.relabels()
        let days = ActionInputsBuilder.days(
            settlements: settlements, engineRuns: engineRuns, cycles: cycles, sleeps: sleeps, recoveries: recoveries,
            appleDailies: dailies, relabels: relabels
        )
        return History(
            days: days, engineRuns: engineRuns, cycles: cycles, recoveries: recoveries, relabels: relabels,
            firstScoredDayIndex: await sources.firstScoredDayIndex()
        )
    }

    // MARK: - 串行

    /// 排在前一个入口之后执行（类型注释「串行」）。
    func serially<Value: Sendable>(_ body: @escaping @Sendable () async -> Value) async -> Value {
        let previous = queueTail
        let task = Task {
            await previous?.value
            return await body()
        }
        queueTail = Task { _ = await task.value }
        return await task.value
    }
}
