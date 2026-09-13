import Foundation
import os
import Storage
import VitalsCore

/// WHOOP 读取的抽象，便于测试。
public protocol WhoopReading: Sendable {
    /// 最近一个**已闭合**的周期。清晨结算要算的是刚结束的那个周期，
    /// 而不是 WHOOP 今早刚开的那个进行中周期。见 `CycleSelection.latestClosed`。
    func latestClosedCycle() async throws -> CycleRecord?
    func recovery(forCycle cycleID: CycleID) async throws -> RecoveryRecord?
    func sleeps(start: Date, end: Date?) async throws -> [SleepRecord]
}

/// 从 WhoopClient 的错误里只暴露编排器关心的三类。
public enum WhoopReadError: Error, Sendable, Equatable {
    case needsReauthorization
    case rateLimited(resetAfter: TimeInterval)
    case transient
}

/// HealthKit 侧的当日摘要。
public protocol HealthSummarising: Sendable {
    func appleHeartSampleCount(on day: Date) async throws -> Int
    func steps(in window: Range<Date>) async throws -> Double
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

        guard let cycle = try await whoop.latestClosedCycle() else {
            // 与 `.transient` 的 noData 区分开：这里请求是成功的，只是 WHOOP
            // 当前只有进行中的周期（例如刚同步、尚未闭合昨天那个周期）。
            logger.notice("没有已闭合的周期可结算，本次不写入")
            return .noData
        }
        _ = try await store.ingest(cycle: cycle, fetchedAt: timestamp)

        // 拉取覆盖编辑重算与 nap 的窗口：最近已 SCORED 的周期起始往前 48 小时。
        let windowStart = cycle.start.addingTimeInterval(-48 * 3600)
        let sleeps = try await whoop.sleeps(start: windowStart, end: nil)
        for sleepRecord in sleeps {
            _ = try await store.ingest(sleep: sleepRecord, fetchedAt: timestamp)
        }

        guard let window = DayBoundary.behaviorWindow(for: cycle, sleeps: sleeps) else {
            // 该周期还没有主睡眠：用户仍醒着，或数据尚未同步。规格 4.4 不插值。
            logger.notice("周期 \(cycle.cycleID.rawValue, privacy: .public) 还没有主睡眠，本次不写入")
            return .noData
        }
        guard let mainSleep = sleeps
            .filter({ $0.countsTowardNightlyTotal && $0.start >= window.upperBound })
            .min(by: { $0.start < $1.start }) else {
            logger.notice("周期 \(cycle.cycleID.rawValue, privacy: .public) 的主睡眠不可用，本次不写入")
            return .noData
        }

        let recovery = try await whoop.recovery(forCycle: cycle.cycleID)
        if let recovery {
            _ = try await store.ingest(recovery: recovery, fetchedAt: timestamp)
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
                    cycle: cycle, mainSleep: mainSleep, recovery: recovery,
                    window: window, isProvisional: false, at: timestamp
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
                    cycle: cycle, mainSleep: mainSleep, recovery: recovery,
                    window: window, isProvisional: true, at: timestamp
                )
                try await logEvent(cycle: cycle, trigger: trigger, outcome: "provisional", at: timestamp)
                return .provisional(cycle.cycleID)
            }
            return .pending(nextAttempt: RetrySchedule.nextAttempt(
                sleepEnd: mainSleep.end, now: timestamp, calendar: calendar
            ))
        }

        try await writeSettlement(
            cycle: cycle, mainSleep: mainSleep, recovery: recovery,
            window: window, isProvisional: false, at: timestamp
        )
        try await logEvent(cycle: cycle, trigger: trigger, outcome: "settled", at: timestamp)
        return .settled(cycle.cycleID)
    }

    private func writeSettlement(
        cycle: CycleRecord, mainSleep: SleepRecord, recovery: RecoveryRecord?,
        window: Range<Date>, isProvisional: Bool, at timestamp: Date
    ) async throws {
        let heartSamples = (try? await health.appleHeartSampleCount(on: cycle.start)) ?? 0
        // 阶段 1 只判定标签中与拉取相关的两项；完整标签集合在阶段 2 接入统计量后补齐。
        let labels: Set<ContextLabel> = []
        let quality = DataQualityAssessor.assess(
            hasScoredRecovery: recovery?.scoreState.hasScore ?? false,
            hasMainSleep: true,
            appleHeartSampleCount: heartSamples,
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
