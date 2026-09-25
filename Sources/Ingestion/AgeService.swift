import AgeEngine
import Foundation
import ModelEngine
import os
import SceneEngine
import Storage
import VitalsCore

/// `AgeSettling` 的生产实现：把 AgeEngine（Task 3–5）接进结算（规格 6.4–6.6、10.2 体型平滑）。
///
/// 每次结算做三件事：
/// 1. **日更**：昨日行为项（上一周期白天的步数 + 昨夜主睡眠 TST）→ `DailyMicrolifeSettler` 的微生命；`MicrolifeLadderBuilder` 的阶梯。
/// 2. **周更**：`WeekIndex.index(at)` 大于库里 `_ageWeekly` 快照的 `weekIndex` 时算一次——`AgeInputsBuilder` 从近期
///    `engineRun` 事件、60 日 Apple 日聚合、全部 VO2 max 样本、37 日睡眠和打分夜账本建 `AgeInputs` 与校准门计数，
///    `WeeklyAgeUpdater` 推进整数滞后（`_ageLag`；解除过校准中的用户锁存为已解除），`BodyShapeSmoother` 推进体型
///   （`_bodyShape`，生效的校准中不推进），
///    三份状态各存一行、落一条 `ageWeekly` 事件；同一周再结算复用上次估计。引擎失败（`output == nil`）时沿用上次估计，
///    没有上次才现算。周更要的库读与 HealthKit 查询只在这一支里做，复用上次估计的结算只读 `engineRun` 事件（ρ 要它）。
///    `_ageWeekly` 的负载是估计加打分夜账本（`AgeInputsBuilder.ScoredNightsLedger`）：周更只取账本边界之后开始的周期与
///    它们的 recovery，不再整表取；负载过期（版本不等）或解不开时账本从空重建，等于一次整表；库里账本边界之前的周期数与记账时
///    不同（导入 / 回填把更早的历史并进了库，审查第三步 S1 第 5 条）同样从空重建。
/// 3. **状态项**：`StatusItem.evaluate(output:row:intraCorrelation:)`；ρ 由最近 90 天的输出估（≥42 对），否则 0.5。
///    引擎失败或行缺失 → `.unavailable`。
///
/// 状态行的 `updatedAt` 是结算时刻；`engineVersion` 是 `AgeEngine.version`——版本不等时 `_ageWeekly` 视为过期
///（本周重算），`_ageLag` / `_bodyShape` 保留（显示连续性）；本周已推进过的话，重算对两者是空操作（`IntegerLag` 与
/// `BodyShapeSmoother` 对同一 `weekIndex` 只算一次），显示不会因重算提前改。解不开的状态行按空状态处理、记日志，不让结算停摆。
/// 输出的来源是事件表的 `engineRun`（每周期取 `recordedAt` 最新的一条，与 R-17-2「同一 cycleID 多条 engineRun」约定一致），
/// 本次结算的 `output` 覆盖同周期的事件（假引擎不写事件的测试也因此成立）。
public actor AgeService: AgeSettling {
    public static let ageLagFeatureKey = "_ageLag"
    public static let bodyShapeFeatureKey = "_bodyShape"
    public static let weeklyFeatureKey = "_ageWeekly"
    public static let weeklyEventKind = "ageWeekly"
    /// 读 `engineRun` 事件的回看深度（记录时刻）。裁定值，规格未给：ρ 要 90 天的 d_t，重放事件的 `recordedAt` 集中在重放那天，
    /// 多留 30 天余量让最近一次全量重放的事件仍在窗内。（2026-09-19）
    public static let outputEventLookbackDays = 120

    private let store: VitalsStore
    private let profile: UserProfile
    private let settings: ProfileSettings
    private let lifeTable: LifeTable
    private let health: any HealthSummarising
    private let calendar: Calendar
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "age")

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()
    private static let decoder = JSONDecoder()

    /// - `profile`：与 `EngineService` 同一份档案（整年年龄）。
    /// - `settings`：设置页的自述与校准值（RHR 参照、VO2 校准偏置）。
    /// - `lifeTable`：`LifeTableRegion.table(settings:locale:)` 解析好的区域表。
    /// - `health`：VO2 max 样本的来源（生产 `HealthKitSummaryAdapter`）。
    /// - `calendar`：周序号与当地日的日历（R-2-1 同款，周一起）。
    public init(
        store: VitalsStore, profile: UserProfile, settings: ProfileSettings,
        lifeTable: LifeTable, health: any HealthSummarising, calendar: Calendar
    ) {
        self.store = store
        self.profile = profile
        self.settings = settings
        self.lifeTable = lifeTable
        self.health = health
        self.calendar = calendar
    }

    public func settle(
        cycle: CycleRecord,
        mainSleep: SleepRecord,
        output: DailyEngineOutput?,
        row: FeatureRow?,
        previousDaytime: AppleDailyRecord?,
        at timestamp: Date
    ) async throws -> AgeSettlement {
        let weekIndex = WeekIndex.index(of: timestamp, calendar: calendar)
        var lag = try await loadState(DisplayLagState.self, key: Self.ageLagFeatureKey) ?? DisplayLagState()
        var bodyShape = try await loadState(BodyShapeState.self, key: Self.bodyShapeFeatureKey) ?? BodyShapeState()
        let stored = try await loadWeeklyRecord()
        let outputs = try await loadOutputs(at: timestamp, todaysOutput: output)

        // 周更：跨周且引擎在（沿用上次的条件是「有上次」）。
        let weekly: BaselineAgeEstimate
        if let previous = stored?.estimate, previous.weekIndex >= weekIndex || output == nil {
            weekly = previous
        } else {
            let sources = try await loadWeeklySources(at: timestamp, ledger: stored?.scoredNights ?? .empty)
            let (inputs, gate) = AgeInputsBuilder.inputs(
                profile: profile, settings: settings, outputs: outputs,
                scoredNights: sources.scoredNights, firstScoredCycleStart: sources.firstScoredCycleStart,
                appleDailies: sources.appleDailies, vo2MaxSamples: sources.vo2MaxSamples,
                sleeps: sources.sleeps, now: timestamp, calendar: calendar
            )
            let gateIsCalibrating = CalibrationGate.isCalibrating(
                vo2MaxSamples: gate.vo2MaxSamples, vo2MaxSamplesTotal: gate.vo2MaxSamplesTotal,
                scoredNights: gate.scoredNights, sriValidWeeks: gate.sriValidWeeks,
                walkingSpeedWeeks: gate.walkingSpeedWeeks, daysSinceFirstScored: gate.daysSinceFirstScored
            )
            // 已经解除过的用户由 WeeklyAgeUpdater 锁存；体型按生效的校准中推进。
            weekly = WeeklyAgeUpdater.update(&lag, inputs: inputs, gateIsCalibrating: gateIsCalibrating, weekIndex: weekIndex)
            if !weekly.isCalibrating {
                BodyShapeSmoother.update(&bodyShape, posteriorDelta: weekly.delta, weekIndex: weekIndex)
            }
            try await persistWeekly(
                WeeklyRecord(estimate: weekly, scoredNights: sources.ledger),
                lag: lag, bodyShape: bodyShape, gate: gate, cycle: cycle, at: timestamp
            )
            logger.notice(
                "周更 \(weekIndex, privacy: .public)：Δ \(weekly.delta, privacy: .private)，校准中 \(weekly.isCalibrating, privacy: .public)（门 \(gateIsCalibrating, privacy: .public)）"
            )
        }

        let status: StatusAdjustment
        if let output, let row {
            let recent = Array(outputs.suffix(AgeInputsBuilder.correlationWindowDays))
            let rho = AgeInputsBuilder.intraIndividualCorrelation(outputs: recent)
            status = StatusItem.evaluate(output: output, row: row, intraCorrelation: rho)
        } else {
            status = .unavailable
        }

        let totalSleepTime = mainSleep.scoreState.hasScore ? mainSleep.totalSleepTime : nil
        let labels = output?.labels ?? row?.labels ?? []
        let daily = DailyMicrolifeSettler.settle(
            steps: previousDaytime?.steps, totalSleepTime: totalSleepTime,
            labels: labels, profile: profile, lifeTable: lifeTable
        )
        let ladder = MicrolifeLadderBuilder.ladder(profile: profile, lifeTable: lifeTable, totalSleepTime: totalSleepTime)
        let ageLine = AgeLineFormatter.line(
            actualAgeYears: Int(profile.ageYears.rounded(.down)), estimate: weekly, statusAdjustment: status.years
        )
        return AgeSettlement(daily: daily, ladder: ladder, weekly: weekly, status: status, ageLine: ageLine)
    }

    // MARK: - 私有

    /// `_ageWeekly` 状态行的负载：本周估计与推进后的打分夜账本。版本不等或解不开时整行作废（本周重算、账本整表重建）。
    private struct WeeklyRecord: Codable {
        let estimate: BaselineAgeEstimate
        let scoredNights: AgeInputsBuilder.ScoredNightsLedger
    }

    /// 周更要的库读与 HealthKit 查询结果（只在周更那一支里取）。
    private struct WeeklySources {
        let scoredNights: Int
        let firstScoredCycleStart: Date?
        /// 推进后的打分夜账本，随估计一起存回 `_ageWeekly`。
        let ledger: AgeInputsBuilder.ScoredNightsLedger
        let appleDailies: [AppleDailyRecord]
        let vo2MaxSamples: [(date: Date, value: Double)]
        let sleeps: [SleepRecord]
    }

    private func loadWeeklySources(at now: Date, ledger stored: AgeInputsBuilder.ScoredNightsLedger) async throws -> WeeklySources {
        // 打分夜：只取账本边界之后开始的周期（空账本 = 整表）与它们的 recovery。账本先核对定稿假设（历史没有突然变多）。
        let ledger = try await verifiedLedger(stored)
        let cycles = try await store.cycles(from: ledger.settledBefore, to: .distantFuture)
        let recoveries = try await store.recoveries(forCycles: cycles.map(\.cycleID))
        let advanced = AgeInputsBuilder.scoredNights(ledger: ledger, cycles: cycles, recoveries: recoveries, now: now)
        let observed = try await store.observationCount(kind: .cycle, before: advanced.ledger.settledBefore)
        let scored = (
            count: advanced.count, firstScoredCycleStart: advanced.firstScoredCycleStart,
            ledger: advanced.ledger.counting(observedCyclesBefore: observed)
        )
        // 睡眠只要 SRI 的 35 日窗（多留两天，窗末日按当地日切）。
        let sleepStart = now.addingTimeInterval(-TimeInterval(AgeInputsBuilder.sriWindowDays + 2) * 86_400)
        let sleeps = try await store.sleeps(from: sleepStart, to: .distantFuture)
        let sampleStart = now.addingTimeInterval(-TimeInterval(AgeInputsBuilder.vo2MaxWindowDays) * 86_400)
        let appleDailies = try await store.appleDailies(from: sampleStart, to: .distantFuture)
        // VO2 max 取全部历史：观测只用 60 日窗，校准门还要累计合格条数（「窗内 ≥1 且累计 ≥3」）。估计稀疏（≤ 1 条/天），每周一次。
        let vo2 = try await health.vo2MaxSamples(from: .distantPast, to: now)
        return WeeklySources(
            scoredNights: scored.count, firstScoredCycleStart: scored.firstScoredCycleStart, ledger: scored.ledger,
            appleDailies: appleDailies, vo2MaxSamples: vo2, sleeps: sleeps
        )
    }

    /// 打分夜账本的定稿假设核对（审查第三步 S1 第 5 条，`AgeInputsBuilder.ScoredNightsLedger` 的类型注释）：库里开始早于
    /// `settledBefore` 的周期行数与记账时相同才沿用；不同（导入或回填把更早的周期并进了库）、或旧账本没数过，都从空账本整表重建一次。
    /// 空账本本来就是整表，不数。
    private func verifiedLedger(_ ledger: AgeInputsBuilder.ScoredNightsLedger) async throws -> AgeInputsBuilder.ScoredNightsLedger {
        guard ledger.settledBefore > .distantPast else { return ledger }
        let observed = try await store.observationCount(kind: .cycle, before: ledger.settledBefore)
        guard let recorded = ledger.observedCyclesBefore, recorded == observed else {
            logger.notice(
                "打分夜账本边界之前的周期数 \(ledger.observedCyclesBefore.map(String.init) ?? "未记", privacy: .public) → \(observed, privacy: .public)，账本从空重建"
            )
            return .empty
        }
        return ledger
    }

    /// 近 `outputEventLookbackDays` 天的 `engineRun` 事件 → 每周期 `recordedAt` 最新的一份输出，本次的 `output` 覆盖同周期；
    /// 按 (dayIndex, cycleID) 升序。解不开的条目跳过并记日志（旧版本布局）。
    private func loadOutputs(at now: Date, todaysOutput: DailyEngineOutput?) async throws -> [DailyEngineOutput] {
        let since = now.addingTimeInterval(-TimeInterval(Self.outputEventLookbackDays) * 86_400)
        let events = try await store.events(kind: EngineService.engineRunEventKind, from: since, to: .distantFuture)
        var latest: [CycleID: DailyEngineOutput] = [:]
        var undecodable = 0
        for event in events {
            guard let output = try? Self.decoder.decode(DailyEngineOutput.self, from: event.detail) else {
                undecodable += 1
                continue
            }
            latest[output.cycleID] = output
        }
        if undecodable > 0 {
            logger.notice("\(undecodable, privacy: .public) 条 engineRun 事件解不开，年龄输入按缺失处理")
        }
        if let todaysOutput {
            latest[todaysOutput.cycleID] = todaysOutput
        }
        return latest.values.sorted { ($0.dayIndex, $0.cycleID.rawValue) < ($1.dayIndex, $1.cycleID.rawValue) }
    }

    private func loadState<T: Decodable>(_ type: T.Type, key: String) async throws -> T? {
        guard let stored = try await store.loadState(featureKey: key) else { return nil }
        do {
            return try Self.decoder.decode(type, from: stored.data)
        } catch {
            logger.error("状态行 \(key, privacy: .public) 解码失败，按空状态处理：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// 版本不等的周更记录不复用（数值口径变了，本周重算；账本随之整表重建）。
    private func loadWeeklyRecord() async throws -> WeeklyRecord? {
        guard let stored = try await store.loadState(featureKey: Self.weeklyFeatureKey),
              stored.engineVersion == AgeEngine.version else { return nil }
        do {
            return try Self.decoder.decode(WeeklyRecord.self, from: stored.data)
        } catch {
            logger.error("周更估计解码失败，本周重算：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    private func persistWeekly(
        _ record: WeeklyRecord, lag: DisplayLagState, bodyShape: BodyShapeState,
        gate: CalibrationGateInputs, cycle: CycleRecord, at timestamp: Date
    ) async throws {
        let version = AgeEngine.version
        let estimate = record.estimate
        try await store.saveState(featureKey: Self.ageLagFeatureKey, payload: try Self.encoder.encode(lag), engineVersion: version, at: timestamp)
        try await store.saveState(featureKey: Self.bodyShapeFeatureKey, payload: try Self.encoder.encode(bodyShape), engineVersion: version, at: timestamp)
        try await store.saveState(featureKey: Self.weeklyFeatureKey, payload: try Self.encoder.encode(record), engineVersion: version, at: timestamp)
        let event = AgeWeeklyEvent(
            ageEngineVersion: version, weekIndex: estimate.weekIndex, estimate: estimate, gate: gate, bodyShape: bodyShape
        )
        try await store.appendEvent(
            cycleID: cycle.cycleID.rawValue, kind: Self.weeklyEventKind, detail: try Self.encoder.encode(event), at: timestamp
        )
    }
}
