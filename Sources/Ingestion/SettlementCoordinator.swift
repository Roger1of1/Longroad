import Foundation
import os
import Storage
import VitalsCore

/// WHOOP 读取的抽象，便于测试。
public protocol WhoopReading: Sendable {
    /// `start` 最大的那个周期，**不看开闭**。清晨结算的对象是**进行中**的周期：
    /// 它的 recovery 是今早这份、主睡眠是昨夜那觉（规格 4.3：WHOOP 周期 = 主睡眠入睡 →
    /// 下次入睡，recovery 属周期首）。见 `CycleSelection.latest`。
    func latestCycle() async throws -> CycleRecord?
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

        guard let cycle = try await whoop.latestCycle() else {
            // 与 `.transient` 的 noData 区分开：这里请求是成功的，只是 WHOOP
            // 一个周期都没有返回（首次授权、账号刚建）。
            logger.notice("WHOOP 没有返回任何周期，本次不写入")
            return .noData
        }
        _ = try await store.ingest(cycle: cycle, fetchedAt: timestamp)

        // 拉取覆盖编辑重算与 nap 的窗口：周期起始（= 主睡眠入睡时刻）往前 48 小时。
        // 周期自己的主睡眠 start == cycle.start，必在窗口里。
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
                    cycle: cycle, mainSleep: mainSleep, recovery: recovery,
                    isProvisional: false, at: timestamp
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
                    isProvisional: true, at: timestamp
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
            isProvisional: false, at: timestamp
        )
        try await logEvent(cycle: cycle, trigger: trigger, outcome: "settled", at: timestamp)
        return .settled(cycle.cycleID)
    }

    private func writeSettlement(
        cycle: CycleRecord, mainSleep: SleepRecord, recovery: RecoveryRecord?,
        isProvisional: Bool, at timestamp: Date
    ) async throws {
        // 阶段 1 现状：按 cycle.start 那天取心率样本数。WHOOP 模型下 cycle.start 是
        // 入睡时刻（前一晚），真正该用的是白天窗口 [mainSleep.end, cycle.end) 的桶计数 ——
        // 阶段 2 Task 16/17 改为 `AppleDailyRecord.heartSampleCount`，这里暂不动。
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
