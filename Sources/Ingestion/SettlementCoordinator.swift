import Foundation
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
public actor SettlementCoordinator {
    private let whoop: any WhoopReading
    private let store: VitalsStore
    private let health: any HealthSummarising
    private let now: @Sendable () -> Date
    private let calendar: Calendar
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "settlement")

    public init(
        whoop: any WhoopReading, store: VitalsStore, health: any HealthSummarising,
        now: @escaping @Sendable () -> Date, calendar: Calendar
    ) {
        self.whoop = whoop
        self.store = store
        self.health = health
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
        // updated_at 变了会走 .replaced。requiresReplay 由 Task 17 消费，这里仍丢弃。
        for record in page.sorted(by: { $0.start < $1.start }) {
            _ = try await store.ingest(cycle: record, fetchedAt: timestamp)
        }
        let previousCycle = CycleSelection.previous(in: page, before: cycle)

        // 拉取覆盖编辑重算与 nap 的窗口：周期起始（= 主睡眠入睡时刻）往前 48 小时。
        // 周期自己的主睡眠 start == cycle.start，必在窗口里；上一个周期的主睡眠
        // （start ≈ cycle.start − 24 h）也在窗口里，它的白天窗口靠这份配对。
        let windowStart = cycle.start.addingTimeInterval(-48 * 3600)
        let sleeps = try await whoop.sleeps(start: windowStart, end: nil)
        for sleepRecord in sleeps {
            _ = try await store.ingest(sleep: sleepRecord, fetchedAt: timestamp)
        }

        // recovery 先于主睡眠取：`recovery.sleepID` 是配对主睡眠的第一依据（规格 4.3）。
        let recovery = try await whoop.recovery(forCycle: cycle.cycleID)
        if let recovery {
            _ = try await store.ingest(recovery: recovery, fetchedAt: timestamp)
        }

        guard let mainSleep = DayBoundary.mainSleep(for: cycle, recovery: recovery, in: sleeps) else {
            // 周期起始那一觉还没同步到，或 recovery 指向的睡眠不在回看窗口里
            // 且没有入睡时刻相符的候选。规格 4.4 不插值。
            logger.notice("周期 \(cycle.cycleID.rawValue, privacy: .public) 找不到主睡眠，本次不写入")
            return .noData
        }

        let existing = try await store.latestSettlement()
        let isSameCycle = existing?.cycleID == cycle.cycleID.rawValue

        // 已结算且来源未更新：幂等返回。
        if let existing, isSameCycle, !existing.isProvisional {
            let sourceStamp = recovery?.updatedAt ?? existing.sourceUpdatedAt
            if sourceStamp <= existing.sourceUpdatedAt {
                return .alreadySettled(cycle.cycleID)
            }
            // 来源事后重算：只有重算结果已经打分才覆盖。
            // 用户在 WHOOP app 里编辑睡眠会带来一个更新的 updated_at，但 score_state
            // 可能先回退到 PENDING_SCORE（见 docs/field-validation.md 第 3b 节）。
            // 那是个没有分数的中间态，既不能作废派生状态，也不能写成正式结算 ——
            // 落到下面的「尚未打分」分支去等重试或转临时结算。
            if let recovery, recovery.scoreState.hasScore {
                try await store.invalidateDerivedState(fromCycleStart: cycle.start)
                try await writeSettlement(
                    cycle: cycle, previousCycle: previousCycle, mainSleep: mainSleep,
                    recovery: recovery, sleeps: sleeps, isProvisional: false, at: timestamp
                )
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
                try await writeSettlement(
                    cycle: cycle, previousCycle: previousCycle, mainSleep: mainSleep,
                    recovery: recovery, sleeps: sleeps, isProvisional: true, at: timestamp
                )
                try await logEvent(cycle: cycle, trigger: trigger, outcome: "provisional", at: timestamp)
                return .provisional(cycle.cycleID)
            }
            return .pending(nextAttempt: RetrySchedule.nextAttempt(
                sleepEnd: mainSleep.end, now: timestamp, calendar: calendar
            ))
        }

        try await writeSettlement(
            cycle: cycle, previousCycle: previousCycle, mainSleep: mainSleep,
            recovery: recovery, sleeps: sleeps, isProvisional: false, at: timestamp
        )
        try await logEvent(cycle: cycle, trigger: trigger, outcome: "settled", at: timestamp)
        return .settled(cycle.cycleID)
    }

    private func writeSettlement(
        cycle: CycleRecord, previousCycle: CycleRecord?, mainSleep: SleepRecord,
        recovery: RecoveryRecord?, sleeps: [SleepRecord],
        isProvisional: Bool, at timestamp: Date
    ) async throws {
        // 规格 4.4 / 12：状态项来自本周期的 recovery，行为项来自「昨天」= 上一周期的白天。
        // 临时结算也照常取昨日行为项（规格 12「最近一次 SCORED 的状态项 + 昨日行为项」）。
        let heartBuckets = try await previousDaytimeHeartBuckets(
            settling: cycle, previous: previousCycle, sleeps: sleeps, at: timestamp
        )
        // 阶段 1 只判定标签中与拉取相关的两项；完整标签集合在 Task 17 接入引擎后补齐。
        let labels: Set<ContextLabel> = []
        let quality = DataQualityAssessor.assess(
            hasScoredRecovery: recovery?.scoreState.hasScore ?? false,
            hasMainSleep: true,
            appleHeartBuckets: heartBuckets,
            labels: labels
        )

        // 阶段 1 不计算年龄与微生命 —— 那是阶段 3 的 AgeEngine。
        // 这里只把结算骨架与数据质量落盘，让组件能显示"校准中"。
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

    /// 上一周期白天窗口的 Apple 日聚合：落库，并返回其中的 Apple Watch 心率桶数。
    ///
    /// 四种情况——前三种数据质量都判 `partial`，且各落一条 `degraded` 事件、key 不同
    /// （承接清单第二节隐患 1：缺失与故障不能同形，复盘时按 key 分组）：
    /// - **没有「昨天」**：这一页里没有上一周期（账号刚建）→ `previousCycle.missing`，不查 Apple。
    /// - **算不出白天窗**：上一周期配不到主睡眠、或没有白天窗口 → `previousDaytime.unavailable`，不查 Apple。
    /// - **读不到**：`appleDaily` 抛错（未授权、来源缓存未就绪、查询失败），或读到了记录但
    ///   `heartSampleCount == nil`（没有 Apple Watch 心率来源）→ `heartSampleCount.unavailable`。
    /// - **读到了**：`ingest(appleDaily:)` 落库（每周期一行，内容没变就 `.unchanged`；
    ///   `requiresReplay` 由 Task 17 消费），返回桶数。多少桶是数据，佩戴不足（< 120）
    ///   由 `DataQualityAssessor` 判，不落事件。
    ///
    /// 阶段 1 这里是 `(try? …) ?? 0`，把四者全压成「佩戴不足」，每一天都判「部分」且日志
    /// 分不出「真的佩戴不足」与「根本读不到」（承接清单第一节第 3 条）。
    private func previousDaytimeHeartBuckets(
        settling cycle: CycleRecord, previous: CycleRecord?, sleeps: [SleepRecord], at timestamp: Date
    ) async throws -> Int? {
        guard let previous else {
            try await degrade(
                cycle: cycle, key: SettlementDegradation.previousCycleMissing,
                reason: "结算周期 \(cycle.cycleID.rawValue) 时 /v2/cycle 这一页里没有上一个周期，算不出「昨天的白天」；心率桶数不可用，数据质量按 partial 处理",
                at: timestamp
            )
            return nil
        }
        // 不多拉上一周期的 recovery（规格 11.3 每日请求预算），按入睡时刻配对；48 小时回看窗口覆盖它。
        guard let previousMainSleep = DayBoundary.mainSleep(for: previous, recovery: nil, in: sleeps),
              let window = DayBoundary.daytimeWindow(for: previous, mainSleep: previousMainSleep) else {
            try await degrade(
                cycle: cycle, key: SettlementDegradation.previousDaytimeUnavailable,
                reason: "上一个周期 \(previous.cycleID.rawValue) 在回看窗口里配不到主睡眠、或没有白天窗口 [主睡眠 end, cycle.end)；心率桶数不可用，数据质量按 partial 处理",
                at: timestamp
            )
            return nil
        }

        let record: AppleDailyRecord
        do {
            record = try await health.appleDaily(for: previous.cycleID, window: window)
        } catch {
            try await degrade(
                cycle: cycle, key: SettlementDegradation.heartSampleCountUnavailable,
                reason: "读取周期 \(previous.cycleID.rawValue) 白天窗口 [\(window.lowerBound.formatted(.iso8601)), \(window.upperBound.formatted(.iso8601))) 的 Apple 日聚合失败：\(String(describing: error))；心率桶数不可用，数据质量按 partial 处理",
                at: timestamp
            )
            return nil
        }
        // 读到了就落库：内容没变是 .unchanged，手表晚同步补齐了才 .replaced。
        _ = try await store.ingest(appleDaily: record, fetchedAt: timestamp)

        guard let buckets = record.heartSampleCount else {
            try await degrade(
                cycle: cycle, key: SettlementDegradation.heartSampleCountUnavailable,
                reason: "周期 \(previous.cycleID.rawValue) 的 Apple 日聚合已读到，但没有 Apple Watch 心率来源（桶数 nil）；数据质量按 partial 处理",
                at: timestamp
            )
            return nil
        }
        return buckets
    }

    /// 落一条 `degraded` 事件并记日志。记在**被降级的那次结算**（进行中周期）名下，
    /// 理由文本里带上被查的上一周期号，复盘时才分得出成因。
    private func degrade(cycle: CycleRecord, key: String, reason: String, at timestamp: Date) async throws {
        try await store.recordDegradation(cycleID: cycle.cycleID, key: key, reason: reason, at: timestamp)
        logger.notice("[\(key, privacy: .public)] \(reason, privacy: .public)")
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
