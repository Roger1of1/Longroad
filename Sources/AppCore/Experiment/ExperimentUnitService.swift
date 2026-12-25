import Experiment
import FocusSession
import Foundation
import HealthKitSource
import Ingestion
import ModelEngine
import os
import SceneEngine
import Storage
import VitalsCore

/// 规格 9.2 个人随机化实验的数据通路（阶段 4 Task 8）：会话开始时按计划把单元写库（规格 13「随机化日志：每个单位恰好一条」），
/// 结束时填有效时长、段心率与前一走动段的步数，自评按归属写进单元，手表心率迟到时 48 小时内补填。
///
/// - **计划**（`plan`）：`ExperimentContextBuilder` 组上下文（设置、会话所属引擎行的最新引擎输出、生命周期给的因子模式、休息日、
///   app 日历的时区偏移）→ `ExperimentPlanner.plan` → 单元入库 → 返回。写不进单元时退回不随机化的节奏（`fallbackRhythm`，无标签），
///   不留一场「随机化了、却没有日志」的会话。会话所属 = 会话开始时刻所在的**引擎行**（`ExperimentAnalysisInputsBuilder.owningRow`，
///   与周分析同一条规则；收口 M1，R4-C-3 起按行对齐）：前台结算时开放周期即使还没打分也已落库，不看「最新结算」——结算前开的会话
///   不会拿昨天的急性候选与标签；昨夜没戴 WHOOP（开放周期从前天夜里一直开着、离它开始已满 36 h）时会话落在引擎一定会插的占位行上，
///   不套用前天夜里的急性候选与标签（无信息：按非急性、无标签）。那一行还没有引擎输出时同样按非急性、无标签。
/// - **结束**（`sessionEnded`）：一次拉 `[会话开始, 结束)` 的日内桶（心率 + 步数，栅格锚在会话开始），每个单元
///   `recordSessionEnd`（有效分钟、整场兜底截断）+ `SegmentHeartRate.outcome`（HR_base 由组合根注入，与成本四量同一个来源；
///   不可得则抬升留空）+ 前一走动段 `[走动起点, min(走动终点, 结束))` 内的步数与采纳（步数 ≥ 80 × 走动分钟）。
///   读段一分钟没读（有效 0）的单元没有心率可补，当即定稿；心率覆盖 ≥ 60% 且抬升可得的当即定稿；其余留给迟到补填。
///   HealthKit 读不到（锁屏等）时心率与步数都留空，同样留给补填。
/// - **提示**（阶段 7 Task 8，裁定 R-P7-9）：计划器在每个后面有走动段的读段上写好提示决定（`PromptDecision`，与臂独立的提示流）；
///   单元入库后另落一条 `segmentPrompt` 事件（detail = 本场的提示决定，同一会话只落一次）。走动通知带不带一键自评由会话服务
///   按本场计划的单元算（`NotificationPlan.promptedReadings`）。
/// - **自评**：会话结束的一次点击按 `RatingAttribution` 归到读段（`.sessionEnd`）；`segmentRated` 接走动段的一键自评
///   （`.segmentPrompt`：走动通知的五个动作、app 内的自评条、Live Activity 的按钮）。都是首击为准，不覆盖已有自评；写下时一并记这一击
///   是不是对提示的窗内应答（`ExperimentUnit.recordRating` → `promptAnswered`）。分段自评落定时另落一条精神预报标签（阶段 4 Task 11，
///   参考时刻 = 该读段结束；会话结束的自评由会话服务落，不在这里）。`sessionRated` 告诉会话服务归到的读段是否已有自评：有就是分段自评
///   已为它落过标签，会话服务不再落第二条（同一读段只一条标签）。
/// - **迟到补填**（`fillLateOutcomes`，TriggerHub 在每次结算成功后调）：近 `lateFillLookbackDays` 天里未定稿的单元，
///   会话结束 ≤ 48 h 的重拉日内桶、按结束时记下的 HR_base 重算，覆盖升到 ≥ 60% 即写入并定稿（中途的改善也写入，不定稿）；
///   结束超过 48 h 的以当时值定稿，此后不再动。会话已收尾落库、单元却还没有有效时长的（收尾落库之后、`sessionEnded` 跑完之前
///   进程被杀）先按库里的会话记录补一次 `recordSessionEnd`，再与结束时一样拉日内桶填结局（HR_base 取当时的）。过了 48 h 的会话
///   只为「从没读到过心率」的单元（`neverRead`：收尾没跑完的、或一直读不到 HealthKit 的）再读一次，读到即定稿，读不到留到下次。
///
/// 所有入口经 `exclusively` 串行：结束要等 HealthKit，期间进来的自评或补填若各自读改写同一个单元会互相覆盖。
/// 任何一步失败只记日志、不抛（实验通路不挡会话本身）。
public actor ExperimentUnitService: ExperimentPlanning {
    private let store: VitalsStore
    private let health: HealthKitSource
    private let seed: UInt64
    private let defaults: SharedDefaults
    private let lifecycle: @Sendable () -> [ExperimentFactor: FactorMode]
    /// Swapped with `timeZone` when the device's time zone changes (`adopt(timeZone:isRestDay:)`).
    private var isRestDay: @Sendable (Date) -> Bool?
    private let heartRateBaseline: @Sendable () async -> Double?
    private let now: @Sendable () -> Date
    /// app 日历的时区：计划时把会话开始时刻的 UTC 偏移记进单元（分析按它归日、归周）。
    private var timeZone: TimeZone
    /// 分段自评的精神预报标签（类型注释「自评」）。
    private let forecastLabels: ForecastLabelRecorder
    private let logger = Logger(subsystem: "com.longroad.app", category: "experiment")
    private static let outputDecoder = JSONDecoder()

    /// 有操作在执行（`exclusively`）。
    private var operationInProgress = false
    /// 排队等前一个操作结束的操作，先来先办。
    private var operationWaiters: [CheckedContinuation<Void, Never>] = []

    /// - `seed`：装机种子（`Ingestion.EngineSeed`），随机化的一部分输入，永不改变。
    /// - `defaults`：App Group defaults，读 `AppPreferences`（实验开关、节奏覆盖）。
    /// - `lifecycle`：各因子本场的处理方式（阶段 4 Task 10 的生命周期给；缺键 = 随机）。
    /// - `isRestDay`：会话开始时刻所在当地日是否休息日（阶段 4 Task 3 的 `HolidayCalendar` 判定；不可得给 nil）。
    /// - `heartRateBaseline`：当前 HR_base（`HeartRateBaselineResolver` 的三级回退；组合根传 `SceneService.heartRateBaseline()`，
    ///   与成本四量同一个来源）；不可得给 nil。
    /// - `timeZone`：app 日历的时区（组合根传 `calendar.timeZone`，与周分析、休息日判定同一个日历）。
    /// - `forecastInputs`：此刻的精神预报输入（阶段 4 Task 11；组合根传 `SceneService.currentForecastInputs()`）。默认恒为 nil：
    ///   分段自评不落精神预报标签。
    public init(
        store: VitalsStore, health: HealthKitSource, seed: UInt64, defaults: SharedDefaults,
        lifecycle: @escaping @Sendable () -> [ExperimentFactor: FactorMode],
        isRestDay: @escaping @Sendable (Date) -> Bool?,
        heartRateBaseline: @escaping @Sendable () async -> Double?,
        now: @escaping @Sendable () -> Date,
        timeZone: TimeZone,
        forecastInputs: @escaping @Sendable () async -> ForecastInputs? = { nil }
    ) {
        self.store = store
        self.health = health
        self.seed = seed
        self.defaults = defaults
        self.lifecycle = lifecycle
        self.isRestDay = isRestDay
        self.heartRateBaseline = heartRateBaseline
        self.now = now
        self.timeZone = timeZone
        self.forecastLabels = ForecastLabelRecorder(store: store, inputs: forecastInputs)
    }

    /// The device's time zone changed (30 October 2026; the composition root calls `ExperimentWiring.adopt`): sessions planned
    /// from now on take their rest day and the zone offset recorded in their units from the new calendar. Units already planned
    /// keep the offset they recorded, which the weekly analysis groups by. A plan reads both in one step (`context`), so a plan
    /// running across the swap uses one zone.
    public func adopt(timeZone: TimeZone, isRestDay: @escaping @Sendable (Date) -> Bool?) {
        self.timeZone = timeZone
        self.isRestDay = isRestDay
    }

    // MARK: - ExperimentPlanning

    public func plan(
        sessionID: UUID, start: Date, kind: FocusKind, tier: StatusTier?, explicitRhythm: Rhythm?, firstReadingMinutes: Int? = nil
    ) async -> SessionPlan {
        await exclusively {
            let context = await context(
                kind: kind, tier: tier, explicitRhythm: explicitRhythm, firstReadingMinutes: firstReadingMinutes, at: start
            )
            let plan = ExperimentPlanner.plan(sessionID: sessionID, start: start, context: context)
            guard !plan.units.isEmpty else { return plan }
            do {
                let at = now()
                try await store.upsertExperimentUnits(try plan.units.map { try Self.snapshot($0, at: at) })
                await recordPrompts(plan.units, sessionID: sessionID, cycleID: context.cycleID, at: at)
                return plan
            } catch {
                logger.error("实验单元写库失败，本场不随机化、用表节奏：\(String(describing: error), privacy: .public)")
                return SessionPlan(
                    rhythms: context.fallbackRhythm.pairs(plan.rhythms.count, firstReadingMinutes: firstReadingMinutes), units: [],
                    experimentTag: nil
                )
            }
        }
    }

    public func sessionEnded(_ state: FocusSessionState) async {
        await exclusively {
            guard state.kind == .reading, let end = state.end else { return }
            let units = await loadUnits(sessionID: state.id)
            guard !units.isEmpty else { return }
            let at = now()
            let buckets = await sessionBuckets(from: state.start, to: end)
            let baseline = await heartRateBaseline()
            let ended = units.map { unit in
                var updated = unit
                updated.recordSessionEnd(state)
                Self.fillOutcomes(&updated, sessionEnd: end, buckets: buckets, baseline: baseline, at: at)
                return updated
            }
            await write(ended, at: at)
        }
    }

    @discardableResult
    public func sessionRated(_ state: FocusSessionState, rating: SelfRating, at: Date) async -> Bool {
        await exclusively {
            guard let attribution = RatingAttribution.readingIndex(session: state) else {
                logger.notice("会话自评归不到读段（读段不足 10 分钟、兜底收尾或运动会话），不进实验")
                return false
            }
            guard var unit = await loadUnits(sessionID: state.id).first(where: { $0.readingIndex == attribution.index }) else { return false }
            // 已有自评（起身时的分段自评先到）：首击为准，不覆盖；告诉会话服务这一读段已落过精神预报标签。
            guard unit.recordRating(rating.rawValue, source: .sessionEnd, at: at, delayMinutes: attribution.delayMinutes) else {
                return true
            }
            await write([unit], at: now())
            return false
        }
    }

    // MARK: - 分段自评与迟到补填

    /// 走动段的一键自评（通知动作、app 内自评条、Live Activity 按钮；阶段 6 裁定 R-P6-11）：写读段 k 的自评（首击为准，不覆盖已有自评）。
    /// 延迟 = 自评时刻 − 读段实际终点（会话已结束按有效分钟算终点，否则按预排终点），不为负。单元不存在（该会话没有实验单元）只记日志。
    /// 被提示的单元同时记下这一击是不是窗内应答（阶段 7 Task 8：走动段开始后 30 分钟内，`SegmentPromptPolicy.isResponse`）。
    /// 写进单元的这一击另落一条精神预报标签，参考时刻 = 读段实际终点（阶段 4 Task 11；早于终点就点的按点的那一刻，不指向未来）。
    public func segmentRated(sessionID: UUID, readingIndex: Int, rating: SelfRating, at: Date) async {
        await exclusively {
            guard var unit = await loadUnits(sessionID: sessionID).first(where: { $0.readingIndex == readingIndex }) else {
                logger.notice("分段自评找不到对应的实验单元，忽略")
                return
            }
            let readingEnd = unit.effectiveMinutes.map { unit.plannedStart.addingTimeInterval($0 * 60) } ?? unit.plannedEnd
            let delay = max(0, at.timeIntervalSince(readingEnd) / 60)
            guard unit.recordRating(rating.rawValue, source: .segmentPrompt, at: at, delayMinutes: delay) else { return }
            await write([unit], at: now())
            await forecastLabels.record(rating: rating, referenceTime: min(readingEnd, at), at: at)
        }
    }

    /// 本场各读段的提示决定（阶段 7 Task 8；读段序号升序；测试核对它与走动通知一一对应）。
    /// 没有提示决定的读段（后面没有发通知的走动段）不列；会话没有单元（运动会话、写库失败退回表节奏）为空。
    public func promptPlan(sessionID: UUID) async -> [PromptDecision] {
        await exclusively {
            await loadUnits(sessionID: sessionID)
                .sorted { $0.readingIndex < $1.readingIndex }
                .compactMap(\.promptDecision)
        }
    }

    /// 结束 ≤ 48 h 且心率未定稿（覆盖 < 60% 或 HR_base 当时不可得）的单元重拉日内桶；覆盖升到 ≥ 60% 即写入并定稿；
    /// 超过 48 h 以当时值定稿（见类型注释）。会话已收尾、单元还没有有效时长的先补 `recordSessionEnd`（见类型注释）。
    /// 同一场会话的单元共用一次查询。
    public func fillLateOutcomes() async {
        await exclusively {
            let at = now()
            let from = at.addingTimeInterval(-Double(AppCoreConstants.ExperimentData.lateFillLookbackDays) * 86_400)
            let pending: [ExperimentUnit]
            let sessions: [FocusSessionSnapshot]
            do {
                pending = try await store.experimentUnits(from: from, to: at.addingTimeInterval(1))
                    .compactMap(decode)
                    .filter { $0.effectiveMinutes == nil || $0.hrFinalizedAt == nil }
                guard !pending.isEmpty else { return }
                sessions = try await store.focusSessions(from: from.addingTimeInterval(-FocusConstants.readingTimeout), to: at.addingTimeInterval(1))
            } catch {
                logger.error("迟到补填读库失败：\(String(describing: error), privacy: .public)")
                return
            }
            // 已收尾的会话（进行中的会话的单元还没有有效时长，是正常的，不动）。
            let ended = Dictionary(
                sessions.filter { $0.end != nil }.map { ($0.sessionID, $0) },
                uniquingKeysWith: { first, _ in first }
            )
            let bySession = Dictionary(grouping: pending, by: \.sessionID)
            var writes: [ExperimentUnit] = []
            // 结束时 HR_base 不可得、或收尾没跑完的单元才现取一次（整次补填共用）；取得到的沿用结束时的值，抬升前后可比。
            var currentBaseline: Double?
            var resolvedCurrentBaseline = false
            for sessionID in bySession.keys.sorted(by: { $0.uuidString < $1.uuidString }) {
                guard let units = bySession[sessionID], let row = ended[sessionID.uuidString], let end = row.end else { continue }
                let stale = at.timeIntervalSince(end) > AppCoreConstants.ExperimentData.lateFillWindow
                // 收尾落库之后、`sessionEnded` 跑完之前进程被杀：单元没有有效时长，按库里的会话记录补一次。收尾恰好正在进行时
                // （会话服务落库之后、调 `sessionEnded` 之前）补的与它随后写的同一口径，后写的覆盖先写的，无害。
                var session: FocusSessionState?
                if units.contains(where: { $0.effectiveMinutes == nil }) {
                    session = FocusSessionRecordMapper.state(row)
                    if session == nil {
                        logger.error("会话 \(row.sessionID, privacy: .public) 的记录解不开，收尾没跑完的实验单元补不了")
                    } else {
                        logger.notice("会话 \(row.sessionID, privacy: .public) 已收尾、实验单元还没有有效时长（收尾被打断或正在进行），补填时补上")
                    }
                }
                // 过了窗口的会话只为「从没读到过心率」的单元读一次（`neverRead`），其余以当时值定稿、不再读 HealthKit。
                let needsRead = !stale || units.contains(where: Self.neverRead)
                let buckets = needsRead ? await sessionBuckets(from: row.start, to: end) : nil
                for unit in units {
                    var updated = unit
                    if stale, !Self.neverRead(unit) {
                        updated.hrFinalizedAt = at
                        writes.append(updated)
                        continue
                    }
                    if updated.effectiveMinutes == nil {
                        guard let session else { continue }
                        updated.recordSessionEnd(session)
                    }
                    if updated.hrFinalizedAt == nil {
                        var baseline = updated.hrBaselineBPM
                        if baseline == nil {
                            if !resolvedCurrentBaseline {
                                currentBaseline = await heartRateBaseline()
                                resolvedCurrentBaseline = true
                            }
                            baseline = currentBaseline
                        }
                        Self.fillOutcomes(&updated, sessionEnd: end, buckets: buckets, baseline: baseline, at: at)
                    }
                    // 过了窗口：读到了就以这一次为准定稿；这次也没读到（锁屏）留到下次补填再读，出了回看范围就保持未定稿。
                    if stale, buckets != nil, updated.hrFinalizedAt == nil {
                        updated.hrFinalizedAt = at
                    }
                    if updated != unit { writes.append(updated) }
                }
            }
            await write(writes, at: at)
        }
    }

    // MARK: - 结局

    /// 还没有一次成功读到日内桶的单元：收尾没跑完（没有有效时长），或读段读过（有效 > 0）却从没算出覆盖率（结束与此后的补填
    /// 都读不到 HealthKit，例如一直锁屏）。过了 48 h 窗口的会话只为它们再读一次——窗口是等手表同步用的，过了窗口数据只会更全；
    /// 读到过（哪怕覆盖不足）的单元以当时值定稿，不再动。
    static func neverRead(_ unit: ExperimentUnit) -> Bool {
        guard let effective = unit.effectiveMinutes else { return true }
        return effective > 0 && unit.hrCoverage == nil
    }

    /// 结束与补填共用：心率结局（读段有效 > 0 时）、定稿判定、前一走动段的步数与采纳。`buckets` 为 nil（读不到）时不动心率与步数。
    static func fillOutcomes(_ unit: inout ExperimentUnit, sessionEnd: Date, buckets: [ActivityBucket]?, baseline: Double?, at: Date) {
        guard let effective = unit.effectiveMinutes else { return }
        if effective <= 0 {
            // 读段没开始：没有心率窗口，也就没有可补的，当即定稿（结局为空）。
            unit.hrElevationBPM = nil
            unit.hrCoverage = nil
            unit.hrBaselineBPM = nil
            unit.hrFinalizedAt = at
        } else if let buckets {
            let segment = Segment(kind: .reading, start: unit.plannedStart, end: unit.plannedEnd)
            let heartRate = buckets.map { HeartRateBucket(start: $0.start, meanHR: $0.heartRate) }
            let outcome = SegmentHeartRate.outcome(segment: segment, sessionEnd: sessionEnd, buckets: heartRate, baseline: baseline ?? .nan)
            unit.hrBaselineBPM = baseline
            unit.hrElevationBPM = outcome.elevationBPM
            unit.hrCoverage = outcome.coverage
            if outcome.elevationBPM != nil, outcome.coverage >= ExperimentConstants.minimumHRCoverage {
                unit.hrFinalizedAt = at
            }
        }
        if let walkMinutes = unit.walkBeforeMinutes, let buckets {
            let walkStart = unit.plannedStart.addingTimeInterval(-Double(walkMinutes) * 60)
            let walkEnd = min(unit.plannedStart, sessionEnd)
            if walkStart < walkEnd {
                let steps = buckets
                    .filter { $0.start >= walkStart && $0.start < walkEnd }
                    .sorted { $0.start < $1.start }
                    .reduce(0) { $0 + ($1.steps.flatMap { $0.isFinite ? $0 : nil } ?? 0) }
                unit.walkBeforeSteps = steps
                unit.walkAdopted = steps >= ExperimentConstants.walkAdoptionStepsPerMinute * Double(walkMinutes)
            }
        }
    }

    // MARK: - 私有

    /// 本场的提示决定落一条 `segmentPrompt` 事件（阶段 7 Task 8；detail = 读段序号升序的 `[PromptDecision]`，`ExperimentCodec` 编码），
    /// 挂在会话所属的周期上。同一会话只落一次：查重与追加在库的一次调用里完成（`appendEvent(…decide:)`），同一会话再计划（同一 id）
    /// 不再写。没有任何提示决定时不落。写失败只记日志（单元里已有同一份决定，事件是审计副本）。
    private func recordPrompts(_ units: [ExperimentUnit], sessionID: UUID, cycleID: String, at: Date) async {
        let decisions = units.sorted { $0.readingIndex < $1.readingIndex }.compactMap(\.promptDecision)
        guard !decisions.isEmpty else { return }
        do {
            let detail = try ExperimentCodec.encode(decisions)
            let prefix = sessionID.uuidString + "#"
            try await store.appendEvent(
                cycleID: cycleID, kind: AppCoreConstants.ExperimentData.segmentPromptEventKind, at: at, sameCycleOnly: true
            ) { existing in
                let logged = existing.contains { event in
                    (try? ExperimentCodec.decode([PromptDecision].self, from: event.detail))?.first?.unitID.hasPrefix(prefix) == true
                }
                return logged ? nil : detail
            }
        } catch {
            logger.error("提示决定事件写库失败（单元里已有同一份决定）：\(String(describing: error), privacy: .public)")
        }
    }

    private func context(
        kind: FocusKind, tier: StatusTier?, explicitRhythm: Rhythm?, firstReadingMinutes: Int?, at start: Date
    ) async -> ExperimentContext {
        let row = await owningRow(at: start)
        return ExperimentContextBuilder.context(
            kind: kind, tier: tier, explicitRhythm: explicitRhythm,
            preferences: AppPreferences.load(from: defaults),
            latestOutput: await latestEngineOutput(of: row),
            cycleID: row?.cycleID.rawValue ?? "", seed: seed, factorModes: lifecycle(), isRestDay: isRestDay(start),
            timezoneOffset: TimeInterval(timeZone.secondsFromGMT(for: start)), firstReadingMinutes: firstReadingMinutes
        )
    }

    /// 会话所属的引擎行：`start` 所在的真实周期或占位行（`ExperimentAnalysisInputsBuilder.owningRow`，与周分析同一条规则；
    /// 类型注释「计划」）；没有或读不到为 nil（记日志）。库里只读到 `start` 为止：之后的周期此刻还不存在，最后一个周期之后
    /// 只认一定会插的占位行（`FeatureRowLocator` 类型注释）。
    private func owningRow(at start: Date) async -> FeatureRowSlot? {
        do {
            let cycles = try await store.cycles(
                from: start.addingTimeInterval(-AppCoreConstants.ExperimentData.analysisContextLookback), to: start.addingTimeInterval(1)
            )
            return ExperimentAnalysisInputsBuilder.owningRow(of: start, in: cycles)
        } catch {
            logger.error("实验上下文读周期失败，按没有周期：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// 该行记录时刻最新的一份 `engineRun` 输出（会话当晨的急性候选与当日标签）；没有行、没有输出或解不开为 nil。
    /// 行的 `engineRun` 都在它开始之后写（结算、重放；占位行在下一个真实周期落库后的运行里写），所以从行的开始往后找。
    /// Only this row's events are fetched: after a full replay every day's event is recorded anew, so "recorded since the row
    /// started" alone was the whole history.
    private func latestEngineOutput(of row: FeatureRowSlot?) async -> DailyEngineOutput? {
        guard let row else { return nil }
        let events: [EventLogSnapshot]
        do {
            events = try await store.events(
                kind: EngineService.engineRunEventKind, cycleIDs: [row.cycleID.rawValue], recordedSince: row.start
            )
        } catch {
            logger.error("实验上下文读引擎输出失败，按没有输出：\(String(describing: error), privacy: .public)")
            return nil
        }
        for event in events.reversed() where event.cycleID == row.cycleID.rawValue {
            if let output = try? Self.outputDecoder.decode(DailyEngineOutput.self, from: event.detail) {
                return output
            }
        }
        return nil
    }

    /// `[from, to)` 的日内桶（心率 + 步数，栅格锚在 `from`）；读不到为 nil（记日志）。
    private func sessionBuckets(from: Date, to: Date) async -> [ActivityBucket]? {
        do {
            return try await health.intradayBuckets(from: from, to: to)
        } catch {
            logger.notice("实验单元的日内桶读不到，心率与步数留给迟到补填：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    private func loadUnits(sessionID: UUID) async -> [ExperimentUnit] {
        do {
            return try await store.experimentUnits(sessionID: sessionID.uuidString).compactMap(decode)
        } catch {
            logger.error("读实验单元失败：\(String(describing: error), privacy: .public)")
            return []
        }
    }

    private func decode(_ row: ExperimentUnitSnapshot) -> ExperimentUnit? {
        do {
            return try ExperimentCodec.decodeUnit(row.payload)
        } catch {
            logger.error("实验单元 \(row.unitID, privacy: .public) 解不开，跳过：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    private func write(_ units: [ExperimentUnit], at: Date) async {
        guard !units.isEmpty else { return }
        do {
            try await store.upsertExperimentUnits(try units.map { try Self.snapshot($0, at: at) })
        } catch {
            logger.error("实验单元写库失败：\(String(describing: error), privacy: .public)")
        }
    }

    /// 单元 → 行：键列取单元同名字段的副本，`payload` 只经 `ExperimentCodec`。
    static func snapshot(_ unit: ExperimentUnit, at: Date) throws -> ExperimentUnitSnapshot {
        ExperimentUnitSnapshot(
            unitID: unit.unitID, sessionID: unit.sessionID.uuidString, readingIndex: unit.readingIndex,
            cycleID: unit.cycleID, plannedStart: unit.plannedStart, payload: try ExperimentCodec.encodeUnit(unit),
            updatedAt: at
        )
    }

    /// 入口互斥（类型注释）：前一个操作完整结束后才执行 `body`，排队先来先办。`body` 里不得再调经这里的公开入口（会自等死锁）。
    private func exclusively<T>(_ body: () async -> T) async -> T {
        if operationInProgress {
            await withCheckedContinuation { operationWaiters.append($0) }
        } else {
            operationInProgress = true
        }
        defer {
            if operationWaiters.isEmpty {
                operationInProgress = false
            } else {
                operationWaiters.removeFirst().resume()
            }
        }
        return await body()
    }
}
