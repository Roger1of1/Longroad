import Foundation
import ModelEngine
import os
import Storage
import VitalsCore

/// WHOOP 读取的抽象，便于测试。
public protocol WhoopReading: Sendable {
    /// `/v2/cycle?limit=2` 那一页，原样返回、顺序不保证。清晨就是今早这个**进行中**的周期
    /// 加刚闭合的上一个周期。挑「要结算的」用 `CycleSelection.latest`（规格 4.3：WHOOP 周期 =
    /// 主睡眠入睡 → 下次入睡，recovery 属周期首）；挑「昨天」用 `CycleSelection.previous`——
    /// 结算进行中周期 N 时，Apple 白天聚合的对象是 N−1 的白天（规格 4.4「昨日行为项」）。
    /// 整页都要落库：刚闭合的 N−1 在这一页里第一次带上 `end` 与最终 strain。
    func recentCycles() async throws -> [CycleRecord]
    func recovery(forCycle cycleID: CycleID) async throws -> RecoveryRecord?
    func sleeps(start: Date, end: Date?) async throws -> [SleepRecord]
}

/// 从 WhoopClient 的错误里只暴露编排器关心的三类。
public enum WhoopReadError: Error, Sendable, Equatable {
    case needsReauthorization
    case rateLimited(resetAfter: TimeInterval)
    case transient
}

/// HealthKit 侧的白天聚合（阶段 2 计划 R-16-4）。生产实现是 `HealthKitSummaryAdapter`。
///
/// 「读不到」（未授权、来源缓存未就绪、查询失败）原样抛出，由编排器落 `degraded` 事件；
/// 实现不得把错误压成 0 或 nil（承接清单第一节第 3 条的失败场景）。
public protocol HealthSummarising: Sendable {
    /// 一个周期白天窗口 [主睡眠 end, cycle.end) 的 Apple 日聚合。`heartSampleCount` 是窗口内
    /// 有 Apple Watch 心率样本的 5 分钟桶数（R-16-1），没有手表来源时为 nil、有来源但没样本时为 0。
    func appleDaily(for cycleID: CycleID, window: Range<Date>) async throws -> AppleDailyRecord
}

/// 把四级触发收敛成一次幂等的结算。
///
/// 结算对象是清晨的**进行中**周期 N（规格 4.3 / R-1-1）：它的 recovery 是今早这份、主睡眠是昨夜那觉。
/// 「昨天的白天」是上一个周期 N−1 的 [主睡眠 end, cycle.end)，Apple 行为项在那里聚合。
///
/// 阶段 2（Task 17）起，每次结算前先让引擎推进到周期 N（R-17-1）；引擎输出的标签写进
/// `DailySettlement.contextLabels`；引擎失败不影响结算。
///
/// # 什么时候 `forceReplay`（承接清单 I1，引擎增量前置条件 iii）
///
/// 引擎只能从头重放或推进一天；**已处理过的行**多了新观测就必须整段重放。编排器收集四处 ingest 的返回值
///（`IngestChanges`）并分成两类：
/// - **历史变了**：这一页里**别的**周期 `.replaced`（上一周期 N−1 闭合，第一次带上 `end` 与最终 strain）、
///   目标主睡眠**之外**的睡眠 `.replaced`（回看窗内的编辑重算）、Apple 日聚合落库结果 ≠ `.unchanged`
///   （N−1 的白天今天才能聚合：首次 `.inserted`；手表晚同步补齐：`.replaced`）→ 每条跑引擎的路径都 `forceReplay`。
///   WHOOP 模型下「正常的一天」因此就是一次全量重放。
/// - **目标自己变了**：目标周期的 cycle / 主睡眠 / recovery `.replaced`。目标行若还没被引擎处理过
///   （正常日更、PENDING → SCORED），它的变化不影响快照，`forceReplay` 只会多一次白重放；若已处理过
///   （临时结算之后打分、回填），目标下标 ≤ `lastDayIndex`，引擎自己判「目标已处理」而重放。
///   只有 `.alreadySettled`（目标一定已处理、结算记录不动）要把它也算进去——这正是 I1 的失败场景。
///
/// 重放信号只在 ingest 那一刻出现一次（下次再拉就是 `.unchanged`）。不跑引擎到目标周期的两条路径
/// （PENDING 等重试、找不到主睡眠）若丢掉它，之后的增量会在已变的历史上推进（前置条件 iii 静默失效），
/// 而且日日重复——所以这两条路径在历史已变时先把引擎重放到**上一周期**，目标周期留给之后的增量。
public actor SettlementCoordinator {
    /// 规格 11.3：每次触发拉 `start` = 周期起始（= 主睡眠入睡时刻）− 48 小时，覆盖编辑重算与 nap。
    public static let lookbackWindow: TimeInterval = 48 * 3600

    private let whoop: any WhoopReading
    private let store: VitalsStore
    private let health: any HealthSummarising
    private let engine: any EngineRunning
    private let now: @Sendable () -> Date
    private let calendar: Calendar
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "settlement")

    public init(
        whoop: any WhoopReading, store: VitalsStore, health: any HealthSummarising,
        engine: any EngineRunning,
        now: @escaping @Sendable () -> Date, calendar: Calendar
    ) {
        self.whoop = whoop
        self.store = store
        self.health = health
        self.engine = engine
        self.now = now
        self.calendar = calendar
    }

    public func settle(trigger: SettlementTrigger) async -> SettlementResult {
        do {
            return try await performSettlement(trigger: trigger)
        } catch let error as WhoopReadError {
            switch error {
            case .needsReauthorization:
                return .needsReauthorization
            case .rateLimited(let resetAfter):
                return .rateLimited(retryAfter: resetAfter)
            case .transient:
                logger.notice("本次拉取失败，等待下一个触发")
                return .noData
            }
        } catch {
            logger.error("结算失败：\(String(describing: error), privacy: .public)")
            return .noData
        }
    }

    // MARK: - 私有

    /// 上一周期白天聚合的结果：桶数（进数据质量）、要落的降级（key + 理由，若有）、是否要求引擎重放。
    private struct DaytimeSummary {
        var heartBuckets: Int?
        var degradation: (key: String, reason: String)?
        var requiresReplay: Bool
    }

    /// 本次触发四处 ingest 的「来源重算」汇总（类型注释「什么时候 forceReplay」）。
    private struct IngestChanges {
        /// 这一页里目标之外的周期 `.replaced`。
        var otherCyclesReplaced = false
        /// 目标周期的 cycle 记录 `.replaced`。
        var targetCycleReplaced = false
        /// 回看窗内 `.replaced` 的睡眠；配到主睡眠后才分得出哪条是目标自己的。
        var replacedSleepIDs: Set<SleepID> = []
        /// 目标周期的 recovery `.replaced`。
        var recoveryReplaced = false
        /// 上一周期的 Apple 日聚合落库结果 ≠ `.unchanged`。
        var appleDailyChanged = false

        /// 已处理过的行（目标之前的历史）是否多了新观测。`mainSleepID` 是目标的主睡眠，它的变化不算历史；
        /// 配不到主睡眠时传 nil，所有睡眠变化都按历史算（保守）。
        func historyChanged(excludingMainSleep mainSleepID: SleepID?) -> Bool {
            let otherSleeps = mainSleepID.map { replacedSleepIDs.subtracting([$0]) } ?? replacedSleepIDs
            return otherCyclesReplaced || !otherSleeps.isEmpty || appleDailyChanged
        }

        /// 目标周期自己的记录是否被来源重算。
        func targetChanged(mainSleepID: SleepID) -> Bool {
            targetCycleReplaced || recoveryReplaced || replacedSleepIDs.contains(mainSleepID)
        }
    }

    private func performSettlement(trigger: SettlementTrigger) async throws -> SettlementResult {
        let timestamp = now()

        let page = try await whoop.recentCycles()
        guard let cycle = CycleSelection.latest(in: page) else {
            // 与 `.transient` 的 noData 区分开：这里请求是成功的，只是 WHOOP
            // 一个周期都没有返回（首次授权、账号刚建）。
            logger.notice("WHOOP 没有返回任何周期，本次不写入")
            return .noData
        }
        // 整页落库，按 start 升序（日志顺序稳定）。刚闭合的上一个周期昨天清晨落库时还是
        // 进行中的（end == nil、strain 未定），这一页里它第一次带上 end 与最终 strain，
        // updated_at 变了会走 .replaced → 已处理过的行多了新观测 → 引擎整段重放（承接清单 I1）。
        var changes = IngestChanges()
        for record in page.sorted(by: { $0.start < $1.start }) {
            let outcome = try await store.ingest(cycle: record, fetchedAt: timestamp)
            if record.cycleID == cycle.cycleID {
                changes.targetCycleReplaced = outcome.requiresReplay
            } else {
                changes.otherCyclesReplaced = changes.otherCyclesReplaced || outcome.requiresReplay
            }
        }
        let previousCycle = CycleSelection.previous(in: page, before: cycle)

        // 拉取覆盖编辑重算与 nap 的窗口：周期起始（= 主睡眠入睡时刻）往前 48 小时。
        // 周期自己的主睡眠 start == cycle.start，必在窗口里；上一个周期的主睡眠
        // （start ≈ cycle.start − 24 h）也在窗口里，它的白天窗口靠这份配对。
        let windowStart = cycle.start.addingTimeInterval(-Self.lookbackWindow)
        let sleeps = try await whoop.sleeps(start: windowStart, end: nil)
        for sleepRecord in sleeps {
            let outcome = try await store.ingest(sleep: sleepRecord, fetchedAt: timestamp)
            if outcome.requiresReplay { changes.replacedSleepIDs.insert(sleepRecord.sleepID) }
        }

        // recovery 先于主睡眠取：`recovery.sleepID` 是配对主睡眠的第一依据（规格 4.3）。
        let recovery = try await whoop.recovery(forCycle: cycle.cycleID)
        if let recovery {
            let outcome = try await store.ingest(recovery: recovery, fetchedAt: timestamp)
            changes.recoveryReplaced = outcome.requiresReplay
        }

        guard let mainSleep = DayBoundary.mainSleep(for: cycle, recovery: recovery, in: sleeps) else {
            // 周期起始那一觉还没同步到，或 recovery 指向的睡眠不在回看窗口里
            // 且没有入睡时刻相符的候选。规格 4.4 不插值。
            logger.notice("周期 \(cycle.cycleID.rawValue, privacy: .public) 找不到主睡眠，本次不写入")
            try await replayHistoryIfRequired(
                changes.historyChanged(excludingMainSleep: nil), previous: previousCycle, settling: cycle, at: timestamp
            )
            return .noData
        }

        // 上一周期的 Apple 白天聚合：查、落库、三分法（Task 16）。每条路径都做——包括 alreadySettled：
        // 手表晚同步补齐的聚合是 I1 的一种，只有落库才知道内容变没变。降级事件只在写结算的路径上落。
        let daytime = try await ingestPreviousDaytime(
            settling: cycle, previous: previousCycle, sleeps: sleeps, at: timestamp
        )
        changes.appleDailyChanged = daytime.requiresReplay
        let historyChanged = changes.historyChanged(excludingMainSleep: mainSleep.sleepID)

        // R-17-5：按周期查，不按最新一行（承接清单 I2：回填时先结算 N 再结算 N−1，最新一行是 N−1）。
        let existing = try await store.settlement(forCycle: cycle.cycleID)

        // 已结算且来源未更新：幂等返回。
        if let existing, !existing.isProvisional {
            let sourceStamp = recovery?.updatedAt ?? existing.sourceUpdatedAt
            if sourceStamp <= existing.sourceUpdatedAt {
                if historyChanged || changes.targetChanged(mainSleepID: mainSleep.sleepID) {
                    // I1：结算记录不动（它的来源戳没变），但引擎的输入变了（这一夜的睡眠被编辑而 recovery 未变、
                    // 上一周期闭合、Apple 聚合补齐）→ 引擎整段重放，让派生状态与原始观测一致。
                    // 目标已结算 = 引擎已处理过它，所以目标自己的变化在这里也算。
                    _ = try await runEngine(cycle: cycle, forceReplay: true, at: timestamp)
                }
                return .alreadySettled(cycle.cycleID)
            }
            // 来源事后重算：只有重算结果已经打分才覆盖。
            // 用户在 WHOOP app 里编辑睡眠会带来一个更新的 updated_at，但 score_state
            // 可能先回退到 PENDING_SCORE（见 docs/field-validation.md 第 3b 节）。
            // 那是个没有分数的中间态，既不能重放派生状态，也不能写成正式结算 ——
            // 落到下面的「尚未打分」分支去等重试或转临时结算。
            if let recovery, recovery.scoreState.hasScore {
                // 不调 invalidateDerivedState：forceReplay 已保证全量重放、快照会被新的覆盖；作废反而删掉快照，
                // 让引擎走 noSnapshot、previousLastDayIndex 为 nil，R-17-2「只为新天写事件」退化成把全部历史天的
                // engineRun / finding / degraded 重写一遍（一次睡眠编辑 → 365 天事件）。风险闸审查裁定（2026-09-18）。
                let labels = try await runEngine(cycle: cycle, forceReplay: true, at: timestamp)
                try await writeSettlement(
                    cycle: cycle, mainSleep: mainSleep, recovery: recovery, labels: labels,
                    heartBuckets: daytime.heartBuckets, isProvisional: false, at: timestamp
                )
                try await recordDaytimeDegradation(daytime, cycle: cycle, at: timestamp)
                try await logEvent(cycle: cycle, trigger: trigger, outcome: "corrected", at: timestamp)
                return .corrected(cycle.cycleID)
            }
            logger.notice(
                "周期 \(cycle.cycleID.rawValue, privacy: .public) 的来源已重算但尚未打分，保留既有结算等待下一次触发"
            )
        }

        // 尚未打分：要么等，要么转临时结算。
        guard let recovery, recovery.scoreState.hasScore else {
            if RetrySchedule.hasPassedCutoff(
                sleepEnd: mainSleep.end, now: timestamp, calendar: calendar
            ) {
                // 临时结算也跑引擎：目标行按未打分处理，标签（TRAVEL / WEEKEND / LATE）仍可得；
                // 之后拿到 SCORED 时目标下标 ≤ lastDayIndex，引擎自会整段重放。
                let labels = try await runEngine(cycle: cycle, forceReplay: historyChanged, at: timestamp)
                try await writeSettlement(
                    cycle: cycle, mainSleep: mainSleep, recovery: recovery, labels: labels,
                    heartBuckets: daytime.heartBuckets, isProvisional: true, at: timestamp
                )
                try await recordDaytimeDegradation(daytime, cycle: cycle, at: timestamp)
                try await logEvent(cycle: cycle, trigger: trigger, outcome: "provisional", at: timestamp)
                return .provisional(cycle.cycleID)
            }
            // 等重试：目标行还没打分，现在推进它只会在打分后再重跑一遍同一天——不推进目标；
            // 但历史若已变，先把引擎重放到上一周期，别让这次 ingest 才出现一次的重放信号丢掉。
            try await replayHistoryIfRequired(historyChanged, previous: previousCycle, settling: cycle, at: timestamp)
            return .pending(nextAttempt: RetrySchedule.nextAttempt(
                sleepEnd: mainSleep.end, now: timestamp, calendar: calendar
            ))
        }

        // R-17-1：引擎先于结算运行，它的标签进结算记录。目标自己的 recovery 刚从 PENDING 变 SCORED（`.replaced`）
        // 不算历史变化：目标行没处理过就是增量，处理过（临时结算之后）引擎自己判「目标已处理」。
        let labels = try await runEngine(cycle: cycle, forceReplay: historyChanged, at: timestamp)
        try await writeSettlement(
            cycle: cycle, mainSleep: mainSleep, recovery: recovery, labels: labels,
            heartBuckets: daytime.heartBuckets, isProvisional: false, at: timestamp
        )
        try await recordDaytimeDegradation(daytime, cycle: cycle, at: timestamp)
        try await logEvent(cycle: cycle, trigger: trigger, outcome: "settled", at: timestamp)
        return .settled(cycle.cycleID)
    }

    /// 上一周期 N−1 的白天窗口 [主睡眠 end, cycle.end)：查 Apple 日聚合、落库、按三分法给出桶数与降级。
    ///
    /// 四种情况——前三种数据质量都判 `partial`，且各给一条 `degraded`、key 不同
    /// （承接清单第二节隐患 1：缺失与故障不能同形，复盘时按 key 分组）：
    /// - **没有「昨天」**：这一页里没有上一周期（账号刚建）→ `previousCycle.missing`，不查 Apple。
    /// - **算不出白天窗**：上一周期配不到主睡眠、或没有白天窗口 → `previousDaytime.unavailable`，不查 Apple。
    /// - **读不到**：`appleDaily` 抛错（未授权、来源缓存未就绪、查询失败），或读到了记录但
    ///   `heartSampleCount == nil`（没有 Apple Watch 心率来源）→ `heartSampleCount.unavailable`。
    /// - **读到了**：`ingest(appleDaily:)` 落库（每周期一行，内容没变就 `.unchanged`），返回桶数。
    ///   多少桶是数据，佩戴不足（< 120）由 `DataQualityAssessor` 判，不落事件。
    /// 落库结果 ≠ `.unchanged`（首次 `.inserted`，或手表晚同步补齐 `.replaced`）→ 要求引擎重放：
    /// N−1 的行已被引擎处理过，现在它多了白天的观测。
    /// N−1 的主睡眠按入睡时刻配（不多拉它的 recovery，规格 11.3 每日请求预算；48 小时回看窗覆盖它）。
    ///
    /// 阶段 1 这里是 `(try? …) ?? 0`，把四者全压成「佩戴不足」，每一天都判「部分」且日志
    /// 分不出「真的佩戴不足」与「根本读不到」（承接清单第一节第 3 条）。
    private func ingestPreviousDaytime(
        settling cycle: CycleRecord, previous: CycleRecord?, sleeps: [SleepRecord], at timestamp: Date
    ) async throws -> DaytimeSummary {
        guard let previous else {
            return DaytimeSummary(
                heartBuckets: nil,
                degradation: (
                    key: SettlementDegradation.previousCycleMissing,
                    reason: "结算周期 \(cycle.cycleID.rawValue) 时 /v2/cycle 这一页里没有上一个周期，算不出「昨天的白天」；心率桶数不可用，数据质量按 partial 处理"
                ),
                requiresReplay: false
            )
        }
        guard let previousMainSleep = DayBoundary.mainSleep(for: previous, recovery: nil, in: sleeps),
              let window = DayBoundary.daytimeWindow(for: previous, mainSleep: previousMainSleep) else {
            return DaytimeSummary(
                heartBuckets: nil,
                degradation: (
                    key: SettlementDegradation.previousDaytimeUnavailable,
                    reason: "上一个周期 \(previous.cycleID.rawValue) 在回看窗口里配不到主睡眠、或没有白天窗口 [主睡眠 end, cycle.end)；心率桶数不可用，数据质量按 partial 处理"
                ),
                requiresReplay: false
            )
        }

        let record: AppleDailyRecord
        do {
            record = try await health.appleDaily(for: previous.cycleID, window: window)
        } catch {
            logger.error(
                "周期 \(previous.cycleID.rawValue, privacy: .public) 的 Apple 白天聚合读取失败：\(String(describing: error), privacy: .public)"
            )
            return DaytimeSummary(
                heartBuckets: nil,
                degradation: (
                    key: SettlementDegradation.heartSampleCountUnavailable,
                    reason: "读取周期 \(previous.cycleID.rawValue) 白天窗口 [\(window.lowerBound.formatted(.iso8601)), \(window.upperBound.formatted(.iso8601))) 的 Apple 日聚合失败：\(String(describing: error))；心率桶数不可用，数据质量按 partial 处理"
                ),
                requiresReplay: false
            )
        }
        // 读到了就落库：内容没变是 .unchanged，首次是 .inserted，手表晚同步补齐了才 .replaced。
        let outcome = try await store.ingest(appleDaily: record, fetchedAt: timestamp)
        let requiresReplay = outcome != .unchanged

        guard let buckets = record.heartSampleCount else {
            return DaytimeSummary(
                heartBuckets: nil,
                degradation: (
                    key: SettlementDegradation.heartSampleCountUnavailable,
                    reason: "周期 \(previous.cycleID.rawValue) 的 Apple 日聚合已读到，但没有 Apple Watch 心率来源（桶数 nil）；数据质量按 partial 处理"
                ),
                requiresReplay: requiresReplay
            )
        }
        return DaytimeSummary(heartBuckets: buckets, degradation: nil, requiresReplay: requiresReplay)
    }

    /// R-17-1：引擎失败不改变结算结果——吞错、记日志、落一条 `engine.failed`，返回空标签。
    private func runEngine(cycle: CycleRecord, forceReplay: Bool, at timestamp: Date) async throws -> Set<ContextLabel> {
        do {
            let output = try await engine.run(upTo: cycle.cycleID, forceReplay: forceReplay)
            if output == nil {
                logger.notice("引擎没有为周期 \(cycle.cycleID.rawValue, privacy: .public) 产出输出，标签为空")
            }
            return output?.labels ?? []
        } catch {
            logger.error(
                "周期 \(cycle.cycleID.rawValue, privacy: .public) 的引擎运行失败：\(String(describing: error), privacy: .public)"
            )
            try await store.recordDegradation(
                cycleID: cycle.cycleID, key: SettlementDegradation.engineFailed,
                reason: "引擎运行失败：\(String(describing: error))；结算照写，上下文标签为空",
                at: timestamp
            )
            return []
        }
    }

    /// 不跑到目标周期的路径（PENDING、找不到主睡眠）上，历史已变时把引擎重放到上一周期 N−1：
    /// N−1 的行是完整的（已闭合、白天聚合已落库），重放之后快照停在 N−1，之后 N 打分那次走增量。
    /// 没有上一周期（首日）就没有已处理过的历史，不调。引擎失败同 `runEngine`：吞错、落 `engine.failed`。
    private func replayHistoryIfRequired(
        _ historyChanged: Bool, previous: CycleRecord?, settling cycle: CycleRecord, at timestamp: Date
    ) async throws {
        guard historyChanged, let previous else { return }
        logger.notice(
            "周期 \(cycle.cycleID.rawValue, privacy: .public) 本次不结算但历史已变，引擎先重放到上一周期 \(previous.cycleID.rawValue, privacy: .public)"
        )
        _ = try await runEngine(cycle: previous, forceReplay: true, at: timestamp)
    }

    /// 落一条上一周期白天聚合的 `degraded` 事件并记日志。记在**被降级的那次结算**（进行中周期）名下，
    /// 理由文本里带上被查的上一周期号，复盘时才分得出成因。只在写结算的三条路径上调用。
    private func recordDaytimeDegradation(_ summary: DaytimeSummary, cycle: CycleRecord, at timestamp: Date) async throws {
        guard let degradation = summary.degradation else { return }
        try await store.recordDegradation(
            cycleID: cycle.cycleID, key: degradation.key, reason: degradation.reason, at: timestamp
        )
        logger.notice("[\(degradation.key, privacy: .public)] \(degradation.reason, privacy: .public)")
    }

    private func writeSettlement(
        cycle: CycleRecord, mainSleep: SleepRecord, recovery: RecoveryRecord?,
        labels: Set<ContextLabel>, heartBuckets: Int?, isProvisional: Bool, at timestamp: Date
    ) async throws {
        // 规格 4.4 / 12：状态项来自本周期的 recovery，行为项来自「昨天」= 上一周期的白天。
        // 临时结算也照常取昨日行为项（规格 12「最近一次 SCORED 的状态项 + 昨日行为项」）。
        let quality = DataQualityAssessor.assess(
            hasScoredRecovery: recovery?.scoreState.hasScore ?? false,
            hasMainSleep: true,
            appleHeartBuckets: heartBuckets,
            labels: labels
        )

        // 阶段 2 不计算年龄与微生命 —— 那是阶段 3 的 AgeEngine。
        // 这里把结算骨架、数据质量与引擎给出的完整标签落盘，让组件能显示"校准中"。
        try await store.upsertSettlement(DailySettlementSnapshot(
            cycleID: cycle.cycleID.rawValue,
            sleepID: mainSleep.sleepID.rawValue,
            sourceUpdatedAt: recovery?.updatedAt ?? cycle.updatedAt,
            settledAt: timestamp,
            microlives: 0, microlivesLower: 0, microlivesUpper: 0,
            baselineAgeLower: 0, baselineAgeUpper: 0,
            statusTier: 0, contextLabels: labels.map(\.rawValue).sorted(),
            headline: "校准中", advice: "",
            dataQuality: isProvisional ? .partial : quality,
            isProvisional: isProvisional
        ))
    }

    private func logEvent(
        cycle: CycleRecord, trigger: SettlementTrigger, outcome: String, at timestamp: Date
    ) async throws {
        let detail = try JSONSerialization.data(withJSONObject: [
            "trigger": trigger.rawValue,
            "outcome": outcome,
        ])
        try await store.appendEvent(
            cycleID: cycle.cycleID.rawValue, kind: "settlement",
            detail: detail, at: timestamp
        )
    }
}
