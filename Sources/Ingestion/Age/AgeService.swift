import AgeEngine
import Foundation
import HealthKitSource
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
///    While the stored estimate has no number (`BaselineAgeEstimate.missing`), every settlement works it out again, so that the first
///    number comes on the day there is enough for it (AgeEngine 3.7.1, `WeeklyAgeRhythm`). `_ageLag` and `_bodyShape` are written only
///    by a week that moved them: a week without a number leaves the rows, and the engine version they carry, as they are.
///    `_ageWeekly` 的负载是估计加打分夜账本（`AgeInputsBuilder.ScoredNightsLedger`）：周更只取账本边界之后开始的周期与
///    它们的 recovery，不再整表取；负载过期（版本不等）或解不开时账本从空重建，等于一次整表；库里账本边界之前的周期数与记账时
///    不同（导入 / 回填把更早的历史并进了库，审查第三步 S1 第 5 条）同样从空重建。
/// 3. **状态项**：`StatusItem.evaluate(output:row:intraCorrelation:)`；ρ 由最近 90 天的输出估（≥42 对），否则 0.5。
///    引擎失败或行缺失 → `.unavailable`。
///
/// 阶段 7 Task 7（AgeEngine 3.5.0，裁定 R-P7-33、R-P7-34）：
/// - 日更的步数项读「活动步数」（`ActivityEquivalents`）：上一周期白天窗里折当量的 Apple 锻炼（骑行、游泳、划船、椭圆机、滑雪、手摇车、轮椅）
///   按 MET 折步当量，扣去锻炼窗内已计的步（轮椅使用者扣推动、底数是推动次数）。锻炼经 `activity`（`DaytimeActivityReading`）现查；
///   没有这个依赖、或读不到时不折（= 只看步数，与 3.4.0 相同），记日志不让结算失败。与只看步数不同时落一条 `activityEquivalents` 事件，
///   动作引擎的触发 2 读同一个数。
/// - 周更的 VO2 max：近 180 天的 Apple 锻炼进 `AgeInputsBuilder`（高温剔除与个体 SD），证据随 `ageWeekly` 事件留痕。读不到按没有锻炼。
/// - Blood pressure is not read (AgeEngine 3.7.0, Roger, 2 November 2026): neither cuff readings (read here 2026-10-08 to 3.6.0)
///   nor Apple Watch's hypertension notifications enter body age.
/// - A locked device is not "unreadable" here (research HK-1, 1 November 2026): when one of these reads (the workouts, the counts
///   inside them, the heat-window workouts) throws `HealthSourceError.protectedDataUnavailable`, `settle`
///   throws it before the day's activity event or the week's estimate is stored, so the settlement writes nothing and the next
///   trigger after the unlock settles with every input (`SettlementCoordinator`, "设备锁定"). Other failures keep the tolerance
///   above.
///
/// 状态行的 `updatedAt` 是结算时刻；`engineVersion` 是 `AgeEngine.version`——版本不等时 `_ageWeekly` 视为过期
///（本周重算），`_ageLag` / `_bodyShape` 保留（显示连续性）；本周已推进过的话，重算对两者是空操作（`IntegerLag` 与
/// `BodyShapeSmoother` 对同一 `weekIndex` 只算一次），显示不会因重算提前改。解不开的状态行按空状态处理、记日志，不让结算停摆。
///
/// **When the formula itself changed** (AgeEngine 3.8.0): a `_ageLag` row whose version does not use the current formula
/// (`AgeEngine.usesCurrentFormula`) holds the old formula's number. The first settlement that releases a number then shows the new one at
/// once, past the lag and within a week already counted, and stores the row with its own version, so it happens one time. Without it a
/// changed formula would show nothing for up to two weeks.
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
    private let activity: (any DaytimeActivityReading)?
    private let usesWheelchair: Bool
    private let calendar: Calendar
    private let logger = Logger(subsystem: "com.longroad.app", category: "age")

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
    /// - `activity`：Apple 锻炼与锻炼窗内的步数 / 推动（阶段 7 Task 7；生产 `HealthKitSummaryAdapter`）。nil = 没有锻炼可读（不折当量、不剔除）。
    /// - `usesWheelchair`：HealthKit `wheelchairUse`（`UserProfileBuilder.usesWheelchair` 解读后；阶段 7 Task 4 读进 `HealthProfileFacts`）。
    public init(
        store: VitalsStore, profile: UserProfile, settings: ProfileSettings,
        lifeTable: LifeTable, health: any HealthSummarising, calendar: Calendar,
        activity: (any DaytimeActivityReading)? = nil, usesWheelchair: Bool = false
    ) {
        self.store = store
        self.profile = profile
        self.settings = settings
        self.lifeTable = lifeTable
        self.health = health
        self.activity = activity
        self.usesWheelchair = usesWheelchair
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
        let storedLag = try await loadState(DisplayLagState.self, key: Self.ageLagFeatureKey)
        var lag = storedLag?.state ?? DisplayLagState()
        let lagIsFromOlderFormula = storedLag.map { !AgeEngine.usesCurrentFormula($0.engineVersion) } ?? false
        var bodyShape = try await loadState(BodyShapeState.self, key: Self.bodyShapeFeatureKey)?.state ?? BodyShapeState()
        let stored = try await loadWeeklyRecord()
        let outputs = try await loadOutputs(at: timestamp, todaysOutput: output)

        // 周更：跨周且引擎在（沿用上次的条件是「有上次」）。
        let weekly: BaselineAgeEstimate
        if let previous = stored?.estimate, WeeklyAgeRhythm.reuses(previous, weekIndex: weekIndex, hasOutput: output != nil) {
            weekly = previous
        } else {
            let sources = try await loadWeeklySources(at: timestamp, ledger: stored?.scoredNights ?? .empty, outputs: outputs)
            let (inputs, gate) = AgeInputsBuilder.inputs(
                profile: profile, settings: settings, outputs: outputs, nights: sources.nights,
                scoredNights: sources.scoredNights, firstScoredCycleStart: sources.firstScoredCycleStart,
                appleDailies: sources.appleDailies, vo2MaxSamples: sources.vo2MaxSamples,
                sleeps: sources.sleeps, workouts: sources.workouts,
                now: timestamp, calendar: calendar
            )
            let vo2 = AgeInputsBuilder.vo2Evidence(samples: sources.vo2MaxSamples, workouts: sources.workouts, now: timestamp)
            let gateIsCalibrating = CalibrationGate.isCalibrating(
                ageYears: profile.ageYears, vo2MaxSamples: gate.vo2MaxSamples, vo2MaxSamplesTotal: gate.vo2MaxSamplesTotal,
                scoredNights: gate.scoredNights, sriValidWeeks: gate.sriValidWeeks,
                walkingSpeedWeeks: gate.walkingSpeedWeeks, daysSinceFirstScored: gate.daysSinceFirstScored
            )
            // 已经解除过的用户由 WeeklyAgeUpdater 锁存；体型按生效的校准中推进。
            weekly = WeeklyAgeUpdater.update(
                &lag, inputs: inputs, scoredNights: gate.scoredNights, gateIsCalibrating: gateIsCalibrating, weekIndex: weekIndex,
                lagIsFromOlderFormula: lagIsFromOlderFormula
            )
            if !weekly.isCalibrating {
                BodyShapeSmoother.update(&bodyShape, posteriorDelta: weekly.delta, weekIndex: weekIndex)
            }
            try await persistWeekly(
                WeeklyRecord(estimate: weekly, scoredNights: sources.ledger), after: stored?.estimate,
                lag: lag, bodyShape: bodyShape, gate: gate, vo2: vo2, cycle: cycle, at: timestamp
            )
            logger.notice(
                "周更 \(weekIndex, privacy: .public)：Δ \(weekly.delta, privacy: .private)，校准中 \(weekly.isCalibrating, privacy: .public)（门 \(gateIsCalibrating, privacy: .public)，缺 \(weekly.missing?.rawValue ?? "无", privacy: .public)）"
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
        let activityDay = try await activityEquivalents(previousDaytime)
        let daily = DailyMicrolifeSettler.settle(
            activity: activityDay?.equivalents, totalSleepTime: totalSleepTime,
            labels: labels, profile: profile, lifeTable: lifeTable
        )
        if let activityDay, let previousDaytime, activityDay.equivalents != .stepsOnly(previousDaytime.steps) {
            let event = ActivityEquivalentsEvent(
                ageEngineVersion: AgeEngine.version, daytimeCycleID: previousDaytime.cycleID,
                windowStart: previousDaytime.windowStart, windowEnd: previousDaytime.windowEnd,
                equivalents: activityDay.equivalents, creditedWorkouts: activityDay.creditedWorkouts
            )
            try await store.appendEvent(
                cycleID: cycle.cycleID.rawValue, kind: ActivityEquivalentsEvent.kind, detail: try Self.encoder.encode(event), at: timestamp
            )
        }
        let ladder = MicrolifeLadderBuilder.ladder(profile: profile, lifeTable: lifeTable, totalSleepTime: totalSleepTime)
        let ageLine = AgeLineFormatter.line(
            actualAgeYears: Int(profile.ageYears.rounded(.down)), estimate: weekly, statusAdjustment: status.years
        )
        return AgeSettlement(daily: daily, ladder: ladder, weekly: weekly, status: status, ageLine: ageLine)
    }

    // MARK: - 活动步数（阶段 7 Task 7）

    /// 上一周期白天的活动步数与折了当量的锻炼条数；没有白天聚合为 nil（步数项缺失）。锻炼或窗内计数读不到 → 不折（只看步数 / 推动），
    /// 记日志：扣不掉窗内已计的步就可能重复计，宁可少折。A locked device throws instead (type doc): the day is settled after the
    /// unlock with its workouts, not stored without them.
    private func activityEquivalents(
        _ daytime: AppleDailyRecord?
    ) async throws -> (equivalents: ActivityEquivalents, creditedWorkouts: Int)? {
        guard let daytime else { return nil }
        let plain = ActivityEquivalents.compute(
            steps: daytime.steps, stepsDuringWorkouts: 0, workouts: [], pushCount: daytime.pushCount, usesWheelchair: usesWheelchair
        )
        guard let activity, daytime.windowEnd > daytime.windowStart else { return (plain, 0) }
        let window = daytime.windowStart..<daytime.windowEnd
        do {
            let credited = ActivityEquivalents.credited(
                try await activity.appleWorkouts(from: window.lowerBound, to: window.upperBound), within: window
            )
            guard !credited.isEmpty else { return (plain, 0) }
            let quantity: CountedActivityQuantity = usesWheelchair ? .pushes : .steps
            var counted = 0.0
            for workout in credited {
                counted += try await activity.countedTotal(quantity, from: workout.start, to: workout.end) ?? 0
            }
            let equivalents = ActivityEquivalents.compute(
                steps: daytime.steps, stepsDuringWorkouts: counted, workouts: credited,
                pushCount: daytime.pushCount, usesWheelchair: usesWheelchair
            )
            return (equivalents, credited.count)
        } catch HealthSourceError.protectedDataUnavailable {
            throw HealthSourceError.protectedDataUnavailable
        } catch {
            logger.notice("锻炼或锻炼窗内的步数读不到，活动步数按只看步数：\(String(describing: error), privacy: .public)")
            return (plain, 0)
        }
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
        /// The cycles that start after the ledger's boundary, as rows, for their nights' heart rates (`AgeInputsBuilder.nights`).
        let nights: [FeatureRow]
        let appleDailies: [AppleDailyRecord]
        let vo2MaxSamples: [(date: Date, value: Double)]
        let sleeps: [SleepRecord]
        /// 近 180 天的 Apple 锻炼（VO2 max 高温剔除；阶段 7 Task 7）。读不到为空。
        let workouts: [WorkoutRecord]
    }

    private func loadWeeklySources(
        at now: Date, ledger stored: AgeInputsBuilder.ScoredNightsLedger, outputs: [DailyEngineOutput]
    ) async throws -> WeeklySources {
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
        // VO2 max 取全部历史：观测只用近 60 日（没有时近 90 日的最后一条），校准门还要累计合格条数（「窗内 ≥1 且累计 ≥3」）。估计稀疏（≤ 1 条/天）；
        // once a week, once a day while there is no number.
        let vo2 = try await health.vo2MaxSamples(from: .distantPast, to: now)
        let workouts = try await heatWindowWorkouts(now: now)
        return WeeklySources(
            scoredNights: scored.count, firstScoredCycleStart: scored.firstScoredCycleStart, ledger: scored.ledger,
            nights: AgeInputsBuilder.nights(cycles: cycles, recoveries: recoveries, outputs: outputs),
            appleDailies: appleDailies, vo2MaxSamples: vo2, sleeps: sleeps, workouts: workouts
        )
    }

    /// VO2 max 个体 SD 窗（180 天，多留 1 天给窗首样本前结束的锻炼）里的 Apple 锻炼；没有依赖或读不到为空（不剔除，记日志）。
    /// A locked device throws instead (type doc).
    private func heatWindowWorkouts(now: Date) async throws -> [WorkoutRecord] {
        guard let activity else { return [] }
        let from = now.addingTimeInterval(-TimeInterval(AgeInputsBuilder.vo2SampleSDWindowDays + 1) * 86_400)
        do {
            return try await activity.appleWorkouts(from: from, to: now)
        } catch HealthSourceError.protectedDataUnavailable {
            throw HealthSourceError.protectedDataUnavailable
        } catch {
            logger.notice("锻炼读不到，本周 VO2 max 不做高温剔除：\(String(describing: error), privacy: .public)")
            return []
        }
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
    /// Rows that start before the window are left out (`EngineRunWindow`), so the settlements after a full replay do not
    /// decode the whole history.
    private func loadOutputs(at now: Date, todaysOutput: DailyEngineOutput?) async throws -> [DailyEngineOutput] {
        let since = now.addingTimeInterval(-TimeInterval(Self.outputEventLookbackDays) * 86_400)
        let events = try await EngineRunWindow.events(in: store, since: since)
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

    /// A state row with the engine version it was stored with; nil when there is none or it cannot be decoded.
    private func loadState<T: Decodable>(_ type: T.Type, key: String) async throws -> (state: T, engineVersion: String)? {
        guard let stored = try await store.loadState(featureKey: key) else { return nil }
        do {
            return (try Self.decoder.decode(type, from: stored.data), stored.engineVersion)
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
        _ record: WeeklyRecord, after previous: BaselineAgeEstimate?, lag: DisplayLagState, bodyShape: BodyShapeState,
        gate: CalibrationGateInputs, vo2: AgeInputsBuilder.VO2Evidence, cycle: CycleRecord, at timestamp: Date
    ) async throws {
        let version = AgeEngine.version
        let estimate = record.estimate
        // Only a week with a released number moves these two (`WeeklyAgeUpdater`).
        if !estimate.isCalibrating {
            try await store.saveState(featureKey: Self.ageLagFeatureKey, payload: try Self.encoder.encode(lag), engineVersion: version, at: timestamp)
            try await store.saveState(featureKey: Self.bodyShapeFeatureKey, payload: try Self.encoder.encode(bodyShape), engineVersion: version, at: timestamp)
        }
        try await store.saveState(featureKey: Self.weeklyFeatureKey, payload: try Self.encoder.encode(record), engineVersion: version, at: timestamp)
        guard WeeklyAgeRhythm.isNews(estimate, after: previous) else { return }
        let event = AgeWeeklyEvent(
            ageEngineVersion: version, weekIndex: estimate.weekIndex, estimate: estimate, gate: gate, bodyShape: bodyShape, vo2: vo2
        )
        try await store.appendEvent(
            cycleID: cycle.cycleID.rawValue, kind: Self.weeklyEventKind, detail: try Self.encoder.encode(event), at: timestamp
        )
    }
}
