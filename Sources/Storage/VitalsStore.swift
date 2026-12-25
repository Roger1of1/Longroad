import Foundation
import os
import SwiftData
import VitalsCore

/// 唯一的写入者。app 侧只有这一个 actor 能写，widget 只读。
@ModelActor
public actor VitalsStore {
    private var logger: Logger {
        Logger(subsystem: "com.longroad.app", category: "store")
    }

    private static let encoder = JSONEncoder()
    private static let decoder = JSONDecoder()

    /// `latestDegradationReason(key:)` 的结果记忆，按 key；值 nil 表示「从没有过这个 key」（常态，也要记住）。
    /// 本 actor 是 app 进程里唯一的写入者（`AppEnvironment` 只建一个），所以失效点就是它自己改事件表的地方：
    /// 写入带 `degraded` 条目时（`appendEvents` / `insertEvents`）、`importEnvelope` 结束时（成败都清）、两种删除。
    /// 漏掉任何一处写入路径都会读到过期标志——新增写事件表的方法必须同样调 `forgetDegradationReasons()`。
    private var degradationReasonMemo: [String: String?] = [:]
    /// `nightSourceTimeline()` 的记忆（nil = 还没读过）。失效点与上面同理：写事件表时有 `nightSourceSwitch` 条目、导入、两种删除
    ///（`forgetNightSourceTimeline()`）。
    var nightSourceTimelineMemo: NightSourceTimeline?
    /// Moves on every write that can change what `cycles`, `sleeps`, `recoveries(forCycles:)` or `appleDailies` return
    /// (30 October 2026), so a reader that keeps decoded observations between calls compares it instead of reading the tables
    /// again (`EngineService`'s inputs). It moves when a raw observation is written (`upsertObservation`: inserted or replaced) or
    /// removed (`removeAppleNights`), and in `forgetNightSourceTimeline()`, which every other such path goes through: a
    /// night-source switch (the timeline filters cycles and sleeps), the import and both deletions. A new write path for raw
    /// observations must move it too. Counted in memory, per instance: the app has one writer (this actor, type doc), and a new
    /// instance starts again at 0.
    public private(set) var observationRevision: UInt64 = 0

    /// Moves `observationRevision`.
    func noteObservationsChanged() {
        observationRevision &+= 1
    }

    // MARK: - Ingest

    public func ingest(cycle: CycleRecord, fetchedAt: Date) throws -> IngestOutcome {
        try upsertObservation(
            kind: .cycle, externalID: cycle.cycleID.rawValue,
            record: cycle, observedAt: cycle.start,
            sourceUpdatedAt: cycle.updatedAt, fetchedAt: fetchedAt
        )
    }

    public func ingest(sleep: SleepRecord, fetchedAt: Date) throws -> IngestOutcome {
        try upsertObservation(
            kind: .sleep, externalID: sleep.sleepID.rawValue,
            record: sleep, observedAt: sleep.start,
            sourceUpdatedAt: sleep.updatedAt, fetchedAt: fetchedAt
        )
    }

    public func ingest(recovery: RecoveryRecord, fetchedAt: Date) throws -> IngestOutcome {
        try upsertObservation(
            kind: .recovery, externalID: recovery.cycleID.rawValue,
            record: recovery, observedAt: recovery.updatedAt,
            sourceUpdatedAt: recovery.updatedAt, fetchedAt: fetchedAt
        )
    }

    /// WHOOP 锻炼（阶段 4 收口）：`externalID` = WHOOP 的 workout id，按 `updated_at` 幂等——同一版本 `.unchanged`、更新的版本覆盖
    ///（`.replaced`）、乱序拿到的更旧版本不写。锻炼不进引擎：调用方不必据 `.replaced` 重放。
    public func ingest(whoopWorkout: WhoopWorkoutRecord, fetchedAt: Date) throws -> IngestOutcome {
        try upsertObservation(
            kind: .whoopWorkout, externalID: whoopWorkout.workoutID.rawValue,
            record: whoopWorkout, observedAt: whoopWorkout.start,
            sourceUpdatedAt: whoopWorkout.updatedAt, fetchedAt: fetchedAt
        )
    }

    /// Apple 白天聚合。`externalID` = 周期号，每周期一行。
    ///
    /// HealthKit 的聚合没有来源版本戳，能当版本戳的只有 `appleDaily.fetchedAt`。但每次
    /// 触发都会重拉一遍（一天四次），若只比 `fetchedAt`，每次重拉都会判成「来源更新」
    /// 而 `.replaced`，下游就会白白重放一次引擎。所以先比**内容**：除 `fetchedAt` 外全部
    /// 字段相同就 `.unchanged`，内容变了（手表晚同步、步数补齐）才用本次 `fetchedAt`
    /// 当版本戳覆盖并返回 `.replaced`。
    ///
    /// - `appleDaily.fetchedAt`：内容的版本戳，写进 `sourceUpdatedAt`。
    /// - `fetchedAt` 参数：我们把它落库的时刻，写进 `RawObservation.fetchedAt`，与其它四类一致。
    public func ingest(appleDaily: AppleDailyRecord, fetchedAt: Date) throws -> IngestOutcome {
        let externalID = appleDaily.cycleID.rawValue
        // 查一次，内容比较与随后的写入共用这一行（中间只解码、不改库）。
        let existing = try findObservation(kind: .appleDaily, externalID: externalID)
        if let existing {
            do {
                let stored = try Self.decoder.decode(AppleDailyRecord.self, from: existing.payload)
                if stored.hasSameMeasurements(as: appleDaily) { return .unchanged }
            } catch {
                // 既有载荷坏了：记日志、按新内容覆盖，而不是永远卡住这一周期（R-16-3 的同款处理）。
                logger.error(
                    "appleDaily \(externalID, privacy: .private(mask: .hash)) 的既有载荷无法解码，按新内容覆盖：\(String(describing: error), privacy: .public)"
                )
            }
        }
        return try upsertObservation(
            kind: .appleDaily, externalID: externalID,
            record: appleDaily, observedAt: appleDaily.windowStart,
            sourceUpdatedAt: appleDaily.fetchedAt, fetchedAt: fetchedAt,
            existing: existing
        )
    }

    /// Apple Watch 的一夜（阶段 7 车道 I）。与 `ingest(appleDaily:fetchedAt:)` 同一套幂等：先比内容（除 `fetchedAt` 外全部字段），
    /// 没变 `.unchanged`；变了（手表晚同步、样本补齐）才用本次的 `appleNight.fetchedAt` 当版本戳覆盖并返回 `.replaced`。
    ///
    /// The night's quality (HK-4, 1 November 2026) is not content in that sense (`AppleNightRecord.hasSameMeasurements`).
    /// When a read differs from the stored night only there (every night stored before HK-4 has none), the stored payload
    /// takes the read's quality in place: the version stamps (`sourceUpdatedAt`, the payload's `fetchedAt`) stay, so the
    /// assembled cycle, sleep and recovery come out bit for bit as before and nothing replays, and the outcome is
    /// `.unchanged`. A read without quality (a record built without HealthKit) leaves the stored one.
    public func ingest(appleNight: AppleNightRecord, fetchedAt: Date) throws -> IngestOutcome {
        let externalID = appleNight.cycleID.rawValue
        let existing = try findObservation(kind: .appleNight, externalID: externalID)
        if let existing {
            let stored: AppleNightRecord?
            do {
                stored = try Self.decoder.decode(AppleNightRecord.self, from: existing.payload)
            } catch {
                stored = nil
                logger.error(
                    "appleNight \(externalID, privacy: .private(mask: .hash)) 的既有载荷无法解码，按新内容覆盖：\(String(describing: error), privacy: .public)"
                )
            }
            if let stored, stored.hasSameMeasurements(as: appleNight) {
                if let quality = appleNight.quality, quality != stored.quality {
                    existing.payload = try Self.encoder.encode(stored.with(quality: quality))
                    // A raw observation was written (`observationRevision`'s rule), though no engine input changed.
                    noteObservationsChanged()
                    try modelContext.save()
                }
                return .unchanged
            }
        }
        return try upsertObservation(
            kind: .appleNight, externalID: externalID,
            record: appleNight, observedAt: appleNight.main.start,
            sourceUpdatedAt: appleNight.fetchedAt, fetchedAt: fetchedAt,
            existing: existing
        )
    }

    // MARK: - 读取

    /// 开始时刻落在 `[from, to)` 的周期，按开始升序。换过夜间来源时（`nightSourceTimeline()` 非空）只留当时生效来源的周期、
    /// 段与段之间接上（`NightSourceTimeline.apply`；要整表解码才找得到接缝，只有换过来源的库付这份代价）；没换过逐位照旧。
    public func cycles(from: Date, to: Date) throws -> [CycleRecord] {
        let timeline = try nightSourceTimeline()
        guard timeline.isEmpty else {
            return try cycles(through: timeline).filter { $0.start >= from && $0.start < to }
        }
        return decode(CycleRecord.self, from: try observations(kind: .cycle, from: from, to: to))
            .sorted { $0.start < $1.start }
    }

    /// 开始早于 `date` 的最后一个周期（按开始时刻；只取一行、不整段解码）；没有为 nil。解不开的那一行记日志、按没有
    ///（与 `cycles` 同一 R-16-3 口径）。换过夜间来源时与 `cycles` 同一口径（生效来源、接上的 `end`）。
    public func latestCycle(before date: Date) throws -> CycleRecord? {
        let timeline = try nightSourceTimeline()
        guard timeline.isEmpty else {
            return try cycles(through: timeline).last { $0.start < date }
        }
        let kindValue = ObservationKind.cycle.rawValue
        var descriptor = FetchDescriptor<RawObservation>(
            predicate: #Predicate { $0.kind == kindValue && $0.observedAt < date },
            sortBy: [SortDescriptor(\.observedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return decode(CycleRecord.self, from: try modelContext.fetch(descriptor)).first
    }

    /// 开始时刻落在 `[from, to)` 的睡眠，按开始升序；换过夜间来源时只留当时生效来源的（`NightSourceTimeline.admits`）。
    public func sleeps(from: Date, to: Date) throws -> [SleepRecord] {
        try nightSourceTimeline().apply(
            decode(SleepRecord.self, from: try observations(kind: .sleep, from: from, to: to)).sorted { $0.start < $1.start }
        )
    }

    /// 开始时刻落在 `[from, to)` 的 WHOOP 锻炼（与 `cycles` / `sleeps` 同一口径：按开始时刻取），按 (开始, id) 升序。
    /// 要「与某段时间重叠」的调用方自己把 `from` 往前放宽（锻炼可以在 `from` 之前开始）。解不开的行记日志跳过（R-16-3）。
    public func whoopWorkouts(from: Date, to: Date) throws -> [WhoopWorkoutRecord] {
        decode(WhoopWorkoutRecord.self, from: try observations(kind: .whoopWorkout, from: from, to: to))
            .sorted { ($0.start, $0.workoutID.rawValue) < ($1.start, $1.workoutID.rawValue) }
    }

    public func recovery(forCycle cycleID: CycleID) throws -> RecoveryRecord? {
        guard let stored = try findObservation(kind: .recovery, externalID: cycleID.rawValue) else {
            return nil
        }
        return try Self.decoder.decode(RecoveryRecord.self, from: stored.payload)
    }

    /// 某一种观测里 `observedAt < before` 的行数（周期的 `observedAt` 是 `start`）。只数不解码：
    /// 追赶计划只取近期窗口的周期，窗内没有旧的已闭合周期时靠它分辨「离开 app 超过窗长」与「首次运行」。
    public func observationCount(kind: ObservationKind, before: Date) throws -> Int {
        let kindValue = kind.rawValue
        let descriptor = FetchDescriptor<RawObservation>(
            predicate: #Predicate { $0.kind == kindValue && $0.observedAt < before }
        )
        return try modelContext.fetchCount(descriptor)
    }

    /// `[from, to)` 内窗口起点落在其中的 Apple 白天聚合，按窗口起点升序。
    /// Task 17 的 `FeatureRowBuilder` 按 `cycleID` 建字典消费。
    public func appleDailies(from: Date, to: Date) throws -> [AppleDailyRecord] {
        decode(AppleDailyRecord.self, from: try observations(kind: .appleDaily, from: from, to: to))
            .sorted { $0.windowStart < $1.windowStart }
    }

    /// `[from, to)` 内主睡眠入睡落在其中的 Apple 夜，按入睡时刻升序（阶段 7 车道 I；`AppleNightAssembler` 消费）。
    public func appleNights(from: Date, to: Date) throws -> [AppleNightRecord] {
        decode(AppleNightRecord.self, from: try observations(kind: .appleNight, from: from, to: to))
            .sorted { ($0.main.start, $0.cycleID.rawValue) < ($1.main.start, $1.cycleID.rawValue) }
    }

    /// 一批周期的 recovery，按 cycleID 键控，**一次** fetch；没有记录的周期不在字典里。
    ///
    /// `EngineService`（Task 17）每次运行都要库里全部周期的 recovery：逐个 `recovery(forCycle:)` 是 N 次
    /// actor 往返 + N 次 fetch；按时间范围取又不可行——recovery 的 `observedAt` 是 `updatedAt`，不是周期时刻
    /// （承接清单第四节第 2 条）。解不开的行按 R-16-3 记日志跳过。
    /// `IN (…)` 的参数上限是 SQLite 的 32 766（3.32 起），按一天一条要 89 年才撞到。
    /// 测试覆盖：按 cycleID 过滤、覆盖后取新版本、空请求。`kind` 过滤没有独立测试守着——别的种类的载荷
    /// 解不成 `RecoveryRecord` 会被 `decode` 跳过，删掉 `kind` 条件只会多几次无谓的解码失败日志。
    public func recoveries(forCycles cycleIDs: [CycleID]) throws -> [CycleID: RecoveryRecord] {
        guard !cycleIDs.isEmpty else { return [:] }
        let kindValue = ObservationKind.recovery.rawValue
        let ids = cycleIDs.map(\.rawValue)
        let descriptor = FetchDescriptor<RawObservation>(
            predicate: #Predicate { $0.kind == kindValue && ids.contains($0.externalID) }
        )
        let records = decode(RecoveryRecord.self, from: try modelContext.fetch(descriptor))
        return Dictionary(
            records.map { ($0.cycleID, $0) },
            uniquingKeysWith: { lhs, rhs in lhs.updatedAt >= rhs.updatedAt ? lhs : rhs }
        )
    }

    // MARK: - 引擎快照（V2）

    /// 写入引擎快照。同一次 `save()` 里先查后写：`featureKey == "_snapshot"` 的行
    /// 永远只有一条（幂等靠先查后写，不靠唯一约束——计划 Global Constraints 禁止 `@Attribute(.unique)`）。
    /// R-15-2：只写这一行；`mean` / `covariance` / `degreesOfFreedom` / `scale` 是遗留列，不碰。
    ///
    /// - `data`：`EngineSnapshot` 的 JSON，对 Storage 是不透明字节（Storage 不 import ModelEngine）。
    /// - `engineVersion`：产出这份快照的 `ModelEngine.version`。调用方下次读到不等的版本就整段重放。
    /// - `at`：**最后处理的周期开始时刻**，写进 `updatedAt`。不是写入时刻——写入时刻对重放没有意义。
    public func saveEngineSnapshot(_ data: Data, engineVersion: String, at: Date) throws {
        let target = try findSnapshotRow() ?? {
            let fresh = EngineStateRecord(featureKey: EngineStateRecord.snapshotFeatureKey)
            modelContext.insert(fresh)
            return fresh
        }()
        target.payload = data
        target.engineVersion = engineVersion
        target.updatedAt = at
        try modelContext.save()
    }

    /// Reads the engine snapshot back; `nil` when there is no snapshot row (first run, or after the data was deleted).
    public func loadEngineSnapshot() throws -> (data: Data, engineVersion: String)? {
        guard let row = try findSnapshotRow() else { return nil }
        return (data: row.payload, engineVersion: row.engineVersion)
    }

    /// 快照行。按 `updatedAt` 降序取第一条只是防御：先查后写已保证至多一条。
    private func findSnapshotRow() throws -> EngineStateRecord? {
        try findStateRow(featureKey: EngineStateRecord.snapshotFeatureKey)
    }

    // MARK: - 其它派生状态行（阶段 3 Task 11）

    /// 按 `featureKey` 写一行派生状态（`"_ageLag"` 的 `DisplayLagState`、`"_bodyShape"` 的 `BodyShapeState`、
    /// `"_ageWeekly"` 的 `BaselineAgeEstimate`，阶段 3 计划「命名与版本」表）。与 `saveEngineSnapshot` 同一模式：
    /// 同一 key 永远只有一行，先查后写；`payload` 对 Storage 是不透明 JSON；`engineVersion` 记产出它的引擎版本
    /// （年龄行是 `AgeEngine.version`）；`at` 写进 `updatedAt`。`featureKey` 必须以下划线开头（不与 `FeatureKey.rawValue` 撞名）。
    public func saveState(featureKey: String, payload: Data, engineVersion: String, at: Date) throws {
        precondition(featureKey.hasPrefix("_"), "派生状态行的 featureKey 必须以下划线开头")
        let target = try findStateRow(featureKey: featureKey) ?? {
            let fresh = EngineStateRecord(featureKey: featureKey)
            modelContext.insert(fresh)
            return fresh
        }()
        target.payload = payload
        target.engineVersion = engineVersion
        target.updatedAt = at
        try modelContext.save()
    }

    /// 读回某 key 的派生状态行；没有时 nil。
    public func loadState(featureKey: String) throws -> (data: Data, engineVersion: String)? {
        guard let row = try findStateRow(featureKey: featureKey) else { return nil }
        return (data: row.payload, engineVersion: row.engineVersion)
    }

    /// 删掉某 key 的派生状态行（同 key 多行一并删）；没有这一行是空操作。返回删掉的行数。
    /// 首次启动回填完成时作废本周的周更估计（`"_ageWeekly"`），让下一次结算用回填后的整表账本重算本周。
    @discardableResult
    public func deleteState(featureKey key: String) throws -> Int {
        precondition(key.hasPrefix("_"), "派生状态行的 featureKey 必须以下划线开头")
        let descriptor = FetchDescriptor<EngineStateRecord>(predicate: #Predicate { $0.featureKey == key })
        let rows = try modelContext.fetch(descriptor)
        guard !rows.isEmpty else { return 0 }
        for row in rows { modelContext.delete(row) }
        try modelContext.save()
        return rows.count
    }

    private func findStateRow(featureKey key: String) throws -> EngineStateRecord? {
        var descriptor = FetchDescriptor<EngineStateRecord>(
            predicate: #Predicate { $0.featureKey == key },
            sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }

    // MARK: - 按前缀成组的派生状态行（审查第三步 S1：引擎检查点）

    /// `featureKey` 以 `prefix` 开头的全部状态行，按 `featureKey` 升序。`EngineService` 的检查点
    /// （`"_checkpoint.<下标>"`）一组若干行，靠它一次取回。`prefix` 必须以下划线开头。
    public func loadStates(
        featureKeyPrefix prefix: String
    ) throws -> [(featureKey: String, data: Data, engineVersion: String, updatedAt: Date)] {
        precondition(prefix.hasPrefix("_"), "派生状态行的 featureKey 前缀必须以下划线开头")
        let descriptor = FetchDescriptor<EngineStateRecord>(
            predicate: #Predicate { $0.featureKey.starts(with: prefix) },
            sortBy: [SortDescriptor(\.featureKey)]
        )
        return try modelContext.fetch(descriptor).map {
            (featureKey: $0.featureKey, data: $0.payload, engineVersion: $0.engineVersion, updatedAt: $0.updatedAt)
        }
    }

    /// 整组替换 `featureKey` 以 `prefix` 开头的状态行：键在 `keeping` 里的行原样不动，`rows` 里的先查后写
    /// （同一 key 永远只有一行，与 `saveState` 同一约定），组里其余的行删掉；全部改动一次 `save()`。
    /// `keeping` 里库中没有的键无所谓（不会凭空建行）。每个键都必须以 `prefix` 开头；`at` 写进 `updatedAt`（检查点行 =
    /// 它最后处理的周期开始时刻）。
    public func replaceStates(
        featureKeyPrefix prefix: String,
        keeping: Set<String>,
        upserting rows: [(featureKey: String, payload: Data, engineVersion: String, at: Date)]
    ) throws {
        precondition(prefix.hasPrefix("_"), "派生状态行的 featureKey 前缀必须以下划线开头")
        precondition(rows.allSatisfy { $0.featureKey.hasPrefix(prefix) }, "整组替换的每一行都必须带这一组的前缀")
        let descriptor = FetchDescriptor<EngineStateRecord>(
            predicate: #Predicate { $0.featureKey.starts(with: prefix) }
        )
        var existing: [String: EngineStateRecord] = [:]
        for row in try modelContext.fetch(descriptor) {
            // 同 key 多行（不该有）只留第一行，其余删掉：与「同一 key 永远只有一行」的约定对齐。
            if existing[row.featureKey] == nil {
                existing[row.featureKey] = row
            } else {
                modelContext.delete(row)
            }
        }
        let wanted = Set(rows.map(\.featureKey)).union(keeping)
        for (key, row) in existing where !wanted.contains(key) {
            modelContext.delete(row)
        }
        for row in rows {
            let target = existing[row.featureKey] ?? {
                let fresh = EngineStateRecord(featureKey: row.featureKey)
                modelContext.insert(fresh)
                return fresh
            }()
            target.payload = row.payload
            target.engineVersion = row.engineVersion
            target.updatedAt = row.at
        }
        try modelContext.save()
    }

    // MARK: - 「WHOOP 需要重新授权」标志（审查第三步 S1 第 4 条）

    /// 当前是否需要重新授权：读 `EngineStateRecord.whoopReauthFeatureKey` 那一行（fetchLimit 1），O(1)。
    /// 没有这一行（旧库、或刚被事件写入失效）时回退一次事件扫描（`latestDegradationReason(key:)`，与旧行为同一约定：
    /// 最近一条同 key 事件的 `reason` 不是「已解除」就是需要；从没有过这个 key 为 false），并把结果写成这一行（迁移式自愈）。
    /// 行里的负载解不开同样按「没有这一行」处理。
    public func whoopReauthorizationNeeded() throws -> Bool {
        if let row = try findStateRow(featureKey: EngineStateRecord.whoopReauthFeatureKey),
           let stored = try? Self.decoder.decode(Bool.self, from: row.payload) {
            return stored
        }
        let needed = try latestDegradationReason(key: EventLogEntry.whoopReauthKey)
            .map { $0 != EventLogEntry.whoopReauthResolvedReason } ?? false
        try setWhoopReauthorizationNeeded(needed)
        return needed
    }

    /// 写标志行（编排器在翻转时、紧跟在那条 degraded 事件之后调）。`updatedAt = .distantPast`：不是周期状态。
    public func setWhoopReauthorizationNeeded(_ needed: Bool) throws {
        try saveState(
            featureKey: EngineStateRecord.whoopReauthFeatureKey, payload: try Self.encoder.encode(needed),
            engineVersion: "", at: .distantPast
        )
    }

    /// 这一条事件是不是「需要重新授权」标志的 degraded 事件（`appendEvents` / `importEnvelope` 据此让标志行失效）。
    /// 解不开的 `detail` 不算（与 `EventLogEntry.latestDegradationReason(key:in:)` 的扫描同一口径：解不开就跳过）。
    static func isWhoopReauthEvent(kind: String, detail: Data) -> Bool {
        guard kind == EventLogEntry.degradedKind,
              let decoded = try? decoder.decode(DegradationDetail.self, from: detail) else { return false }
        return decoded.key == EventLogEntry.whoopReauthKey
    }

    /// 删掉标志行，**不 `save()`**（调用方与事件插入同一次 save）。下一次读回退扫描、重新写回。
    /// `context`：实时路径是本 actor 的 `modelContext`，导入路径是导入专用的上下文（见 `importEnvelope`）。
    func forgetWhoopReauthorizationState(in context: ModelContext) throws {
        let key = EngineStateRecord.whoopReauthFeatureKey
        let descriptor = FetchDescriptor<EngineStateRecord>(predicate: #Predicate { $0.featureKey == key })
        for row in try context.fetch(descriptor) {
            context.delete(row)
        }
    }

    // MARK: - 结算

    public func upsertSettlement(_ snapshot: DailySettlementSnapshot) throws {
        _ = try applySettlement(snapshot)
        try modelContext.save()
    }

    /// 结算写入的核心：按 cycleID 先查后写，**不 `save()`**。`upsertSettlement`（结算路径）
    /// 每条写完就存，`importEnvelope`（导入路径）整份载荷只存一次、按预取的字典查（`applySettlement(_:existing:)`）。
    ///
    /// 28 字段全等（经 `snapshot(of:)` 镜像比较）就一个字段都不碰、返回 `.unchanged`；否则以传入的
    /// 为准覆盖（结算没有版本戳，`settledAt` 只是结算时刻）。IEEE 754 下微生命若是 NaN 永远不等、
    /// 会一直计 `.updated`——备份里有 NaN 本身就该被看见，不在这里特判。
    func applySettlement(_ incoming: DailySettlementSnapshot) throws -> MergeWrite {
        let cycleID = incoming.cycleID
        let descriptor = FetchDescriptor<DailySettlement>(
            predicate: #Predicate { $0.cycleID == cycleID }
        )
        return applySettlement(incoming, existing: try modelContext.fetch(descriptor).first, in: modelContext).write
    }

    /// 同上，同 cycleID 的既有行由调用方查好。返回写入结果与写入后的那一行（新插入时是新对象）。
    /// 新行插进 `context`（实时路径 `modelContext`，导入路径是导入专用的上下文），`existing` 必须属于同一个上下文。
    func applySettlement(
        _ incoming: DailySettlementSnapshot, existing: DailySettlement?, in context: ModelContext
    ) -> (write: MergeWrite, row: DailySettlement) {
        guard let existing else {
            let fresh = DailySettlement()
            context.insert(fresh)
            assign(incoming, to: fresh)
            return (.inserted, fresh)
        }
        if snapshot(of: existing) == incoming { return (.unchanged, existing) }
        assign(incoming, to: existing)
        return (.updated, existing)
    }

    /// 值类型 → `DailySettlement`。28 个字段的赋值只写这一处，与 `snapshot(of:)` 互为镜像。
    private func assign(_ snapshot: DailySettlementSnapshot, to target: DailySettlement) {
        target.cycleID = snapshot.cycleID
        target.sleepID = snapshot.sleepID
        target.sourceUpdatedAt = snapshot.sourceUpdatedAt
        target.settledAt = snapshot.settledAt
        target.microlives = snapshot.microlives
        target.microlivesLower = snapshot.microlivesLower
        target.microlivesUpper = snapshot.microlivesUpper
        target.baselineAgeLower = snapshot.baselineAgeLower
        target.baselineAgeUpper = snapshot.baselineAgeUpper
        target.statusTier = snapshot.statusTier
        target.contextLabels = snapshot.contextLabels
        target.headline = snapshot.headline
        target.advice = snapshot.advice
        target.dataQuality = snapshot.dataQuality.rawValue
        target.isProvisional = snapshot.isProvisional
        target.ageDelta = snapshot.ageDelta
        target.ageDisplayDelta = snapshot.ageDisplayDelta
        target.ageIsCalibrating = snapshot.ageIsCalibrating
        target.ageLine = snapshot.ageLine
        target.ageWeekIndex = snapshot.ageWeekIndex
        target.statusAdjustmentYears = snapshot.statusAdjustmentYears
        target.microlivesSleepComponent = snapshot.microlivesSleepComponent
        target.microlivesStepsComponent = snapshot.microlivesStepsComponent
        target.microlivesIsEvaluable = snapshot.microlivesIsEvaluable
        target.ladderPayload = snapshot.ladderPayload
        target.hasSleepRecord = snapshot.hasSleepRecord
        target.watchWornYesterday = snapshot.watchWornYesterday
        target.ageEngineVersion = snapshot.ageEngineVersion
    }

    /// 按周期号取结算。承接清单 I2：编排器需要的是「本周期的结算」，不是「最新的结算」
    /// ——回填 90 天时先结算 N 再结算 N−1，`latestSettlement()` 会拿到 N−1。
    /// `upsertSettlement` 已保证每周期一行，`fetchLimit = 1` 与排序只是防御。
    public func settlement(forCycle cycleID: CycleID) throws -> DailySettlementSnapshot? {
        let rawValue = cycleID.rawValue
        var descriptor = FetchDescriptor<DailySettlement>(
            predicate: #Predicate { $0.cycleID == rawValue },
            sortBy: [SortDescriptor(\.settledAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        guard let model = try modelContext.fetch(descriptor).first else { return nil }
        return snapshot(of: model)
    }

    /// 最新结算的那一行（按结算时刻，不按周期号）。
    public func latestSettlement() throws -> DailySettlementSnapshot? {
        var descriptor = FetchDescriptor<DailySettlement>(
            sortBy: [SortDescriptor(\.settledAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        guard let model = try modelContext.fetch(descriptor).first else { return nil }
        return snapshot(of: model)
    }

    /// How many cycles are settled (one row each); counted, nothing decoded.
    public func settlementCount() throws -> Int {
        try modelContext.fetchCount(FetchDescriptor<DailySettlement>())
    }

    /// `DailySettlement` → 值类型镜像。`latestSettlement()` 与 `settlement(forCycle:)` 共用，
    /// 28 个字段的映射只写一次；`SettlementLookupTests.roundTripIsFieldExact`（15 个原有字段）
    /// 与 `SettlementLookupTests.roundTripsAllTwentyEightFields`（28 字段全量）逐字守着它。
    /// Internal, not private: the backup reads a row's 13 age columns through it (`exportEnvelope()`, and `importEnvelope` when
    /// it keeps a local row's columns).
    func snapshot(of model: DailySettlement) -> DailySettlementSnapshot {
        DailySettlementSnapshot(
            cycleID: model.cycleID, sleepID: model.sleepID,
            sourceUpdatedAt: model.sourceUpdatedAt, settledAt: model.settledAt,
            microlives: model.microlives, microlivesLower: model.microlivesLower,
            microlivesUpper: model.microlivesUpper,
            baselineAgeLower: model.baselineAgeLower, baselineAgeUpper: model.baselineAgeUpper,
            statusTier: model.statusTier, contextLabels: model.contextLabels,
            headline: model.headline, advice: model.advice,
            dataQuality: DataQuality(rawValue: model.dataQuality) ?? .partial,
            isProvisional: model.isProvisional,
            ageDelta: model.ageDelta,
            ageDisplayDelta: model.ageDisplayDelta,
            ageIsCalibrating: model.ageIsCalibrating,
            ageLine: model.ageLine,
            ageWeekIndex: model.ageWeekIndex,
            statusAdjustmentYears: model.statusAdjustmentYears,
            microlivesSleepComponent: model.microlivesSleepComponent,
            microlivesStepsComponent: model.microlivesStepsComponent,
            microlivesIsEvaluable: model.microlivesIsEvaluable,
            ladderPayload: model.ladderPayload,
            hasSleepRecord: model.hasSleepRecord,
            watchWornYesterday: model.watchWornYesterday,
            ageEngineVersion: model.ageEngineVersion
        )
    }

    /// 结算区间查询：`[from, to)` 内按 `settledAt` 升序（追赶计划、按库重建报告与序列、动作引擎的输入、lr-inspect 都读它）。
    /// 与 `settlement(forCycle:)`/`latestSettlement()` 共用同一个 `snapshot(of:)`。
    public func settlements(from: Date, to: Date) throws -> [DailySettlementSnapshot] {
        let descriptor = FetchDescriptor<DailySettlement>(
            predicate: #Predicate { $0.settledAt >= from && $0.settledAt < to },
            sortBy: [SortDescriptor(\.settledAt)]
        )
        return try modelContext.fetch(descriptor).map(snapshot(of:))
    }

    // MARK: - 事件日志

    /// 批量追加事件，**单次 `save()`**（R-15-4）。重放一次可能产生几十条 `engineRun` /
    /// `finding` 事件外加一条 `engineReplay` 摘要（R-17-2），逐条 save 会把一次重放
    /// 拆成几十次磁盘事务；这里全部插入后只 save 一次，要么全落、要么全不落。
    /// 空数组直接 save（无变更的 save 是空操作），不抛。
    public func appendEvents(_ entries: [(cycleID: String, kind: String, detail: Data, at: Date)]) throws {
        try insertEvents(entries)
        try modelContext.save()
    }

    /// 单条追加 = 长度为 1 的批。签名与阶段 1 相同。
    public func appendEvent(cycleID: String, kind: String, detail: Data, at: Date) throws {
        try appendEvents([(cycleID: cycleID, kind: kind, detail: detail, at: at)])
    }

    /// 原子的「读已有 → 决定写不写 → 写」（阶段 4b 收口闸：档案重建后新旧两个服务实例并发，各自读到「还没有」、各落一条）。
    ///
    /// 在本 actor 的**一次**调用里：读 `kind` 的已有事件（`sameCycleOnly` 时只读 `cycleID` 这一周期的），按记录时刻升序交给 `decide`，
    /// 它返回要追加的 detail（nil = 不写），要写就走 `appendEvent` 同一路径（同一次 save、同样处理 `degraded`）。中间没有挂起点：
    /// 本 actor 是 app 进程里唯一的写入者，并发的调用方因此不可能基于同一份旧读数各写一条——查重与追加之间不会插进别人的写。
    /// `decide` 在本 actor 上同步执行，只做解码与比较（不读时钟、不做 I/O）。返回写下的 detail；没写为 nil。
    @discardableResult
    public func appendEvent(
        cycleID: String, kind: String, at: Date, sameCycleOnly: Bool,
        decide: @Sendable (_ existing: [EventLogSnapshot]) throws -> Data?
    ) throws -> Data? {
        let descriptor = sameCycleOnly
            ? FetchDescriptor<EventLogEntry>(
                predicate: #Predicate { $0.kind == kind && $0.cycleID == cycleID }, sortBy: [SortDescriptor(\.recordedAt)]
            )
            : FetchDescriptor<EventLogEntry>(predicate: #Predicate { $0.kind == kind }, sortBy: [SortDescriptor(\.recordedAt)])
        let existing = try modelContext.fetch(descriptor).map { EventLogSnapshot($0) }
        guard let detail = try decide(existing) else { return nil }
        try appendEvent(cycleID: cycleID, kind: kind, detail: detail, at: at)
        return detail
    }

    public func eventCount() throws -> Int {
        try modelContext.fetchCount(FetchDescriptor<EventLogEntry>())
    }

    /// 每种事件各有多少条（阶段 5 C 线：脱敏诊断报告）。只取 `kind` 一列：`engineRun` 的 `detail` 约 10 KB，这里用不到。空表为空字典。
    public func eventCountsByKind() throws -> [String: Int] {
        var descriptor = FetchDescriptor<EventLogEntry>()
        descriptor.propertiesToFetch = [\.kind]
        return try modelContext.fetch(descriptor).reduce(into: [:]) { counts, entry in counts[entry.kind, default: 0] += 1 }
    }

    /// 记录一次静默降级（承接清单第二节隐患 1）。
    ///
    /// 写一条 `kind == "degraded"` 的事件，`detail` 是 `DegradationDetail(key:reason:)` 的 JSON。
    /// 调用方在每一处「读不到 / 解不开 / 对不上」而系统仍继续往下走的地方调它，
    /// 让「今天没数据」与「今天读坏了」在事件表里分得开。
    public func recordDegradation(cycleID: CycleID, key: String, reason: String, at: Date) throws {
        let detail = try Self.encoder.encode(DegradationDetail(key: key, reason: reason))
        try appendEvent(
            cycleID: cycleID.rawValue, kind: EventLogEntry.degradedKind,
            detail: detail, at: at
        )
    }

    /// 某一种事件，按记录时刻升序。
    public func events(kind: String) throws -> [EventLogSnapshot] {
        let descriptor = FetchDescriptor<EventLogEntry>(
            predicate: #Predicate { $0.kind == kind },
            sortBy: [SortDescriptor(\.recordedAt)]
        )
        return try modelContext.fetch(descriptor).map { EventLogSnapshot($0) }
    }

    /// 某一种事件里 `recordedAt` 落在 `[from, to)` 的那些，按记录时刻升序（Task 11 的年龄输入：
    /// 只取近期的 `engineRun` 事件解码，不整表读）。
    public func events(kind: String, from: Date, to: Date) throws -> [EventLogSnapshot] {
        let descriptor = FetchDescriptor<EventLogEntry>(
            predicate: #Predicate { $0.kind == kind && $0.recordedAt >= from && $0.recordedAt < to },
            sortBy: [SortDescriptor(\.recordedAt)]
        )
        return try modelContext.fetch(descriptor).map { EventLogSnapshot($0) }
    }

    /// 某一种事件里周期号在 `cycleIDs` 之内的那些，按记录时刻升序（阶段 4b 收口尾项：`EngineService` 落每日降级前查这次要写的几个周期
    /// 已记过哪些 key，日常只有两三个周期）。空集合不查库。More cycles than one query takes (a full replay without a snapshot, the
    /// body-age page's 209 cycles): one query per batch of `eventCycleFilterLimit` (D6, 8 November 2026; it used to read the
    /// whole kind and filter), merged in recording order (`mergedInRecordingOrder`). Each cycle's events come from one query, in
    /// the order they always had.
    public func events(kind: String, cycleIDs: Set<String>) throws -> [EventLogSnapshot] {
        guard !cycleIDs.isEmpty else { return [] }
        var batches: [[EventLogSnapshot]] = []
        for ids in Self.cycleBatches(cycleIDs) {
            let descriptor = FetchDescriptor<EventLogEntry>(
                predicate: #Predicate { $0.kind == kind && ids.contains($0.cycleID) },
                sortBy: [SortDescriptor(\.recordedAt)]
            )
            batches.append(try modelContext.fetch(descriptor).map { EventLogSnapshot($0) })
        }
        return Self.mergedInRecordingOrder(batches)
    }

    /// `events(kind:cycleIDs:)` limited to the events recorded at or after `since`, in recording order (29 October 2026).
    /// A reader that wants "the events of a window" asks by the window's cycles: a full replay stamps every day's `engineRun`
    /// with its own time, so a filter on the recording time alone returns the whole history for months afterwards. More
    /// cycles than one query takes: one query per batch, as above (D6; it used to read every event recorded since `since`).
    public func events(kind: String, cycleIDs: Set<String>, recordedSince since: Date) throws -> [EventLogSnapshot] {
        guard !cycleIDs.isEmpty else { return [] }
        var batches: [[EventLogSnapshot]] = []
        for ids in Self.cycleBatches(cycleIDs) {
            let descriptor = FetchDescriptor<EventLogEntry>(
                predicate: #Predicate { $0.kind == kind && ids.contains($0.cycleID) && $0.recordedAt >= since },
                sortBy: [SortDescriptor(\.recordedAt)]
            )
            batches.append(try modelContext.fetch(descriptor).map { EventLogSnapshot($0) })
        }
        return Self.mergedInRecordingOrder(batches)
    }

    /// `events(kind:cycleIDs:)` 把周期号列进查询条件的上限（不让一条查询带上千个参数）；更多时分批查（D6）。
    static let eventCycleFilterLimit = 200

    /// `cycleIDs` sorted and cut into batches of at most `eventCycleFilterLimit` (one batch, the common case, when they fit).
    static func cycleBatches(_ cycleIDs: Set<String>) -> [[String]] {
        let sorted = cycleIDs.sorted()
        return stride(from: 0, to: sorted.count, by: eventCycleFilterLimit).map {
            Array(sorted[$0..<min($0 + eventCycleFilterLimit, sorted.count)])
        }
    }

    /// Batches that are each in recording order, merged into one list in recording order. One batch is returned as it is; with
    /// several, the merge is stable (equal recording times keep their batch's order, then the batches' order), so every cycle's
    /// events, which all come from one batch, keep the order its query gave them.
    static func mergedInRecordingOrder(_ batches: [[EventLogSnapshot]]) -> [EventLogSnapshot] {
        guard batches.count > 1 else { return batches.first ?? [] }
        let flattened = Array(batches.joined())
        let order = flattened.indices.sorted { lhs, rhs in
            let left = flattened[lhs].recordedAt
            let right = flattened[rhs].recordedAt
            return left != right ? left < right : lhs < rhs
        }
        return order.map { flattened[$0] }
    }

    /// 最近 `limit` 条事件（不分种类），按记录时刻**降序**（最新在前）。阶段 3 Task 15 调试页用（实机验证第 0 项）：
    /// 只取前 `limit` 行，不整表读。`limit ≤ 0` 返回空数组。
    public func recentEvents(limit: Int) throws -> [EventLogSnapshot] {
        guard limit > 0 else { return [] }
        var descriptor = FetchDescriptor<EventLogEntry>(sortBy: [SortDescriptor(\.recordedAt, order: .reverse)])
        descriptor.fetchLimit = limit
        return try modelContext.fetch(descriptor).map { EventLogSnapshot($0) }
    }

    /// 最近一条 `degraded` 事件里 `key` 相同的那条的 `reason`；从没有过这个 key → nil（扫描在
    /// `EventLogEntry.latestDegradationReason(key:in:)`）。审查第三步 S1 起编排器与场景合成改读 O(1) 的
    /// `whoopReauthorizationNeeded()`；这里给它的回退扫描（旧库没有标志行时一次）与 `EngineService` 落假日覆盖、
    /// 补登换设备两种降级前的去重用。
    ///
    /// 结果按 key 记忆（`degradationReasonMemo`）：degraded 事件一年几千条、常查的 key 在正常账号下从没出现过，
    /// 不记忆的话每次都整表取出、逐条解码到底。记忆只在本 actor 改 `degraded` 事件时失效，返回值与每次重扫逐位相同。
    public func latestDegradationReason(key: String) throws -> String? {
        if let cached = degradationReasonMemo[key] { return cached }
        let reason = try EventLogEntry.latestDegradationReason(key: key, in: modelContext)
        degradationReasonMemo.updateValue(reason, forKey: key)
        return reason
    }

    /// 清空 `latestDegradationReason(key:)` 的记忆。写事件表时有 `degraded` 条目（`appendEvents` / `insertEvents`）、导入、
    /// 两种删除调它。
    func forgetDegradationReasons() {
        degradationReasonMemo.removeAll()
    }

    // MARK: - 换夜间来源（阶段 7 车道 I，裁定 R-P7-I10；T32 缺口 ②）

    /// 换夜间来源的时间线：事件表里的 `nightSourceSwitch` 记录按记录时刻升序交给 `NightSourceTimeline` 整理；解不开的记录记日志跳过
    ///（R-16-3）。没换过为空——`cycles` / `sleeps` / `latestCycle` 于是逐位照旧。结果记忆（`nightSourceTimelineMemo`）：
    /// 这三个读法很常用，不能每次都扫事件表。
    public func nightSourceTimeline() throws -> NightSourceTimeline {
        if let memo = nightSourceTimelineMemo { return memo }
        let kind = EventLogEntry.nightSourceSwitchKind
        let descriptor = FetchDescriptor<EventLogEntry>(
            predicate: #Predicate { $0.kind == kind }, sortBy: [SortDescriptor(\.recordedAt)]
        )
        var switches: [NightSourceSwitch] = []
        for row in try modelContext.fetch(descriptor) {
            do {
                switches.append(try Self.decoder.decode(NightSourceSwitch.self, from: row.detail))
            } catch {
                logger.error("换夜间来源的记录无法解码，已跳过：\(String(describing: error), privacy: .public)")
            }
        }
        let timeline = NightSourceTimeline(switches)
        nightSourceTimelineMemo = timeline
        return timeline
    }

    /// 记一次换夜间来源（组合根在生效来源变了时调）。库里还没有周期（没有要隔开的历史）、或库里数据现在的来源（时间线的当前来源；
    /// 没换过时看最新周期的周期号）已经是 `source` → 不记，返回 nil；否则生效时刻 = 最新（生效的）周期的开始 + 12 h
    ///（`NightSourceTimeline.switchMoment`），落一条事件并返回它。同一天里换过去又换回来，两条的生效时刻相同，时间线把它们合成没换。
    /// 读与写在本 actor 的一次同步调用里，中间没有挂起点：并发的两次调用不会基于同一份旧读数各记一条。
    @discardableResult
    public func recordNightSourceSwitch(to source: NightSource, at recordedAt: Date) throws -> NightSourceSwitch? {
        let timeline = try nightSourceTimeline()
        guard let latest = try latestCycle(before: .distantFuture) else { return nil }
        let current = timeline.current ?? NightSourceTimeline.source(of: latest.cycleID)
        guard current != source else { return nil }
        let change = NightSourceSwitch(at: NightSourceTimeline.switchMoment(latestCycleStart: latest.start), from: current, to: source)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try appendEvent(cycleID: "", kind: EventLogEntry.nightSourceSwitchKind, detail: try encoder.encode(change), at: recordedAt)
        logger.notice("换夜间来源：\(current.rawValue, privacy: .public) → \(source.rawValue, privacy: .public)")
        return change
    }

    /// 清空 `nightSourceTimeline()` 的记忆。写事件表时有 `nightSourceSwitch` 条目（`appendEvents` / `insertEvents`）、导入、
    /// 两种删除调它。
    func forgetNightSourceTimeline() {
        nightSourceTimelineMemo = nil
        // The timeline filters `cycles` and `sleeps`, and the import and both deletions that also call this change the raw
        // observations: readers that keep them read again (`observationRevision`).
        noteObservationsChanged()
    }

    /// 库里全部周期按时间线取舍、接上（换过来源时 `cycles` 与 `latestCycle` 用）。
    private func cycles(through timeline: NightSourceTimeline) throws -> [CycleRecord] {
        timeline.apply(
            decode(CycleRecord.self, from: try observations(kind: .cycle, from: .distantPast, to: .distantFuture))
                .sorted { $0.start < $1.start }
        )
    }

    /// 某一种事件涉及过的周期号去重集合（Task 11 导入去重：`EngineService.run` 在
    /// `reason == .noSnapshot` 时先取 `cycleIDs(withEventKind: "engineRun")`，这些周期的
    /// `engineRun`/`finding`/`degraded` 不再重复写）。空表返回空集合。
    /// 只取 `cycleID` 一列：`engineRun` 的 `detail` 是整份 `DailyEngineOutput`（约 10 KB），这里用不到。
    public func cycleIDs(withEventKind kind: String) throws -> Set<String> {
        var descriptor = FetchDescriptor<EventLogEntry>(predicate: #Predicate { $0.kind == kind })
        descriptor.propertiesToFetch = [\.cycleID]
        return Set(try modelContext.fetch(descriptor).map(\.cycleID))
    }

    /// The same, for the events recorded at or after `since` (29 October 2026; `EngineRunWindow`). Only the `cycleID` column
    /// is fetched, so no `detail` is loaded.
    public func cycleIDs(withEventKind kind: String, recordedSince since: Date) throws -> Set<String> {
        var descriptor = FetchDescriptor<EventLogEntry>(predicate: #Predicate { $0.kind == kind && $0.recordedAt >= since })
        descriptor.propertiesToFetch = [\.cycleID]
        return Set(try modelContext.fetch(descriptor).map(\.cycleID))
    }

    // MARK: - 场景快照

    /// 保留的场景快照行数上限。`saveSceneSnapshot` 每次写入后裁剪，只留最近这么多行
    /// （按 `generatedAt` 降序取前 N 条，其余删除）——widget 只读最新一行，多出来的历史
    /// 行只为排查用，不需要无限增长。
    public static let keepSceneSnapshots = 48

    /// 追加一行场景快照，随后裁剪到只保留最近 `keepSceneSnapshots` 行，单次 `save()`。
    public func saveSceneSnapshot(_ snapshot: SceneSnapshotSnapshot) throws {
        _ = try applySceneSnapshot(snapshot)
        try trimSceneSnapshots(in: modelContext)
        try modelContext.save()
    }

    /// 同上，但写之前在本 actor 上问一次 `admit`（数据删除的写入栅栏，`AppCore.ErasureWriteFence`）：判定与写入之间没有挂起点，
    /// 与删除的 purge（同在本 actor 上）全序——判定在 purge 之后就看得见删除已开始。`admit` 答 false 时什么都不写，返回 false。
    @discardableResult
    public func saveSceneSnapshot(_ snapshot: SceneSnapshotSnapshot, admittedBy admit: @Sendable () -> Bool) throws -> Bool {
        guard admit() else { return false }
        try saveSceneSnapshot(snapshot)
        return true
    }

    /// 最新一行场景快照（按 `generatedAt` 降序取第一条）。widget 只读这一行。
    public func latestSceneSnapshot() throws -> SceneSnapshotSnapshot? {
        try SceneSnapshotSnapshot.latest(in: modelContext)
    }

    /// 场景快照写入核心：按 `generatedAt` 先查后写、**不 `save()`**——`saveSceneSnapshot`
    /// （实时写入路径）写完就裁剪再存一次，`importEnvelope`（导入路径）整份载荷处理完
    /// 才裁剪、存一次。真实使用中 `generatedAt` 几乎不会撞（每次合成的时刻都不同），
    /// 这里按内容合并只是为了让导入天然幂等，不依赖调用方自己去重。
    func applySceneSnapshot(_ incoming: SceneSnapshotSnapshot) throws -> MergeWrite {
        let generatedAt = incoming.generatedAt
        let descriptor = FetchDescriptor<SceneSnapshotRecord>(
            predicate: #Predicate { $0.generatedAt == generatedAt }
        )
        return applySceneSnapshot(incoming, existing: try modelContext.fetch(descriptor).first, in: modelContext).write
    }

    /// 同上，同 `generatedAt` 的既有行由调用方查好（导入路径的预取字典）。返回写入结果与写入后的那一行。
    /// 新行插进 `context`，`existing` 必须属于同一个上下文。
    func applySceneSnapshot(
        _ incoming: SceneSnapshotSnapshot, existing: SceneSnapshotRecord?, in context: ModelContext
    ) -> (write: MergeWrite, row: SceneSnapshotRecord) {
        guard let existing else {
            let fresh = SceneSnapshotRecord(
                cycleID: incoming.cycleID, generatedAt: incoming.generatedAt,
                reason: incoming.reason, payload: incoming.payload
            )
            context.insert(fresh)
            return (.inserted, fresh)
        }
        if SceneSnapshotSnapshot(existing) == incoming { return (.unchanged, existing) }
        existing.cycleID = incoming.cycleID
        existing.reason = incoming.reason
        existing.payload = incoming.payload
        return (.updated, existing)
    }

    /// 只保留最近 `keepSceneSnapshots` 行，其余按 `generatedAt` 从旧到新依次删除。
    /// 变异验证 #2（简报）：去掉这个裁剪，"只保留 48 行" 测试即红。
    ///
    /// 访问级别是 internal（不是 `private`）：`VitalsImport.swift` 里的 `importEnvelope`
    /// 导入完场景快照后要复用同一次裁剪，不重复写一份逻辑；`private` 在 Swift 里只在
    /// 同一个文件内对同类型的扩展可见，另一个文件的 `extension VitalsStore` 够不着。
    ///
    /// 只取 `generatedAt` 一列（`propertiesToFetch`）：每行的 `payload` 是整份场景快照 JSON，裁剪用不到。
    /// **不能**改用 `fetchOffset = keepSceneSnapshots` 只取要删的行：两条调用路径都在 `save()` 之前裁剪、
    /// 表里有未保存的插入，SwiftData 此时的偏移不作数、整表都会被删（实测；`trimAccountsForTheUnsavedRow` 钉住）。
    func trimSceneSnapshots(in context: ModelContext) throws {
        var descriptor = FetchDescriptor<SceneSnapshotRecord>(
            sortBy: [SortDescriptor(\.generatedAt, order: .reverse)]
        )
        descriptor.propertiesToFetch = [\.generatedAt]
        let all = try context.fetch(descriptor)
        guard all.count > Self.keepSceneSnapshots else { return }
        for stale in all[Self.keepSceneSnapshots...] {
            context.delete(stale)
        }
    }

    // MARK: - 专注会话

    /// 按 `sessionID` upsert 一场专注会话记录，单次 `save()`。
    public func upsertFocusSession(_ session: FocusSessionSnapshot) throws {
        _ = try applyFocusSession(session)
        try modelContext.save()
    }

    /// 进行中的会话：`end == nil` 且 `start` 最新的一行；没有进行中的会话时 `nil`。
    public func activeFocusSession() throws -> FocusSessionSnapshot? {
        try FocusSessionSnapshot.active(in: modelContext)
    }

    /// `[from, to)` 内按 `start` 落点的会话，按 `start` 升序。
    public func focusSessions(from: Date, to: Date) throws -> [FocusSessionSnapshot] {
        let descriptor = FetchDescriptor<FocusSessionRecord>(
            predicate: #Predicate { $0.start >= from && $0.start < to },
            sortBy: [SortDescriptor(\.start)]
        )
        return try modelContext.fetch(descriptor).map(FocusSessionSnapshot.init)
    }

    /// 专注会话写入核心：按 `sessionID` 先查后写、**不 `save()`**——`upsertFocusSession`
    /// （实时写入路径）每次写完就存，`importEnvelope`（导入路径）整份载荷只存一次。
    func applyFocusSession(_ incoming: FocusSessionSnapshot) throws -> MergeWrite {
        let sessionID = incoming.sessionID
        let descriptor = FetchDescriptor<FocusSessionRecord>(
            predicate: #Predicate { $0.sessionID == sessionID }
        )
        return applyFocusSession(incoming, existing: try modelContext.fetch(descriptor).first, in: modelContext).write
    }

    /// 同上，同 `sessionID` 的既有行由调用方查好（导入路径的预取字典）。返回写入结果与写入后的那一行。
    /// 新行插进 `context`，`existing` 必须属于同一个上下文。
    func applyFocusSession(
        _ incoming: FocusSessionSnapshot, existing: FocusSessionRecord?, in context: ModelContext
    ) -> (write: MergeWrite, row: FocusSessionRecord) {
        guard let existing else {
            let fresh = FocusSessionRecord()
            context.insert(fresh)
            assign(incoming, to: fresh)
            return (.inserted, fresh)
        }
        if FocusSessionSnapshot(existing) == incoming { return (.unchanged, existing) }
        assign(incoming, to: existing)
        return (.updated, existing)
    }

    /// 值类型 → `FocusSessionRecord`。13 个字段的赋值只写这一处，与 `FocusSessionSnapshot.init(_:)`
    /// （模型 → 值类型的方向）互为镜像。
    private func assign(_ snapshot: FocusSessionSnapshot, to target: FocusSessionRecord) {
        target.sessionID = snapshot.sessionID
        target.kind = snapshot.kind
        target.start = snapshot.start
        target.end = snapshot.end
        target.endReason = snapshot.endReason
        target.statusTier = snapshot.statusTier
        target.readingMinutes = snapshot.readingMinutes
        target.walkingMinutes = snapshot.walkingMinutes
        target.segmentsPayload = snapshot.segmentsPayload
        target.costPayload = snapshot.costPayload
        target.selfRating = snapshot.selfRating
        target.experimentArm = snapshot.experimentArm
        target.hrCoverage = snapshot.hrCoverage
    }

    // MARK: - 实验单元（V4，阶段 4 Task 8）

    /// 按 `unitID` 逐条先查后写（同一个读段只有一行），整批一次 `save()`：会话开始时整场的单元一次写进去，
    /// 结束 / 自评 / 迟到补填改写其中几条。批内同 `unitID` 出现两次时后一条覆盖前一条（逐条查得到未保存的插入）。
    /// 空数组什么也不做。
    public func upsertExperimentUnits(_ units: [ExperimentUnitSnapshot]) throws {
        guard !units.isEmpty else { return }
        for unit in units {
            _ = try applyExperimentUnit(unit)
        }
        try modelContext.save()
    }

    /// `plannedStart` 落在 `[from, to)` 的单元，按 `plannedStart` 升序（同一时刻按 `unitID` 升序，两次查询顺序恒定）。
    public func experimentUnits(from: Date, to: Date) throws -> [ExperimentUnitSnapshot] {
        let descriptor = FetchDescriptor<ExperimentUnitRecord>(
            predicate: #Predicate { $0.plannedStart >= from && $0.plannedStart < to },
            sortBy: [SortDescriptor(\.plannedStart), SortDescriptor(\.unitID)]
        )
        return try modelContext.fetch(descriptor).map(ExperimentUnitSnapshot.init)
    }

    /// 一场会话的全部单元，按读段序号升序；没有为空数组。
    public func experimentUnits(sessionID: String) throws -> [ExperimentUnitSnapshot] {
        let descriptor = FetchDescriptor<ExperimentUnitRecord>(
            predicate: #Predicate { $0.sessionID == sessionID },
            sortBy: [SortDescriptor(\.readingIndex)]
        )
        return try modelContext.fetch(descriptor).map(ExperimentUnitSnapshot.init)
    }

    /// 实验单元写入核心：按 `unitID` 先查后写、**不 `save()`**——`upsertExperimentUnits`（实时写入路径）整批写完存一次，
    /// `importEnvelope`（导入路径）整份载荷只存一次。
    func applyExperimentUnit(_ incoming: ExperimentUnitSnapshot) throws -> MergeWrite {
        let unitID = incoming.unitID
        let descriptor = FetchDescriptor<ExperimentUnitRecord>(
            predicate: #Predicate { $0.unitID == unitID }
        )
        return applyExperimentUnit(incoming, existing: try modelContext.fetch(descriptor).first, in: modelContext).write
    }

    /// 同上，同 `unitID` 的既有行由调用方查好（导入路径的预取字典）。返回写入结果与写入后的那一行。
    /// 新行插进 `context`，`existing` 必须属于同一个上下文。
    func applyExperimentUnit(
        _ incoming: ExperimentUnitSnapshot, existing: ExperimentUnitRecord?, in context: ModelContext
    ) -> (write: MergeWrite, row: ExperimentUnitRecord) {
        guard let existing else {
            let fresh = ExperimentUnitRecord()
            context.insert(fresh)
            assign(incoming, to: fresh)
            return (.inserted, fresh)
        }
        if ExperimentUnitSnapshot(existing) == incoming { return (.unchanged, existing) }
        assign(incoming, to: existing)
        return (.updated, existing)
    }

    /// 值类型 → `ExperimentUnitRecord`。7 个字段的赋值只写这一处，与 `ExperimentUnitSnapshot.init(_:)` 互为镜像。
    private func assign(_ snapshot: ExperimentUnitSnapshot, to target: ExperimentUnitRecord) {
        target.unitID = snapshot.unitID
        target.sessionID = snapshot.sessionID
        target.readingIndex = snapshot.readingIndex
        target.cycleID = snapshot.cycleID
        target.plannedStart = snapshot.plannedStart
        target.payload = snapshot.payload
        target.updatedAt = snapshot.updatedAt
    }

    // MARK: - Journal 标签（规格 11.7；阶段 4 收口：实验调节分析的 alcohol 一项）

    /// `cycleStart` 落在 `[from, to)` 的 journal 标签（WHOOP 数据导出导入的，五问原文原样），按 (`cycleStart`, `question`) 升序，
    /// 两次查询顺序恒定。值类型与导出信封同一个（`ExportEnvelope.JournalTag`），调用方拿不到模型对象。没有为空数组。
    public func journalTags(from: Date, to: Date) throws -> [ExportEnvelope.JournalTag] {
        let descriptor = FetchDescriptor<JournalTag>(
            predicate: #Predicate { $0.cycleStart >= from && $0.cycleStart < to },
            sortBy: [SortDescriptor(\.cycleStart), SortDescriptor(\.question)]
        )
        return try modelContext.fetch(descriptor).map {
            ExportEnvelope.JournalTag(
                cycleStart: $0.cycleStart, cycleEnd: $0.cycleEnd, question: $0.question, answeredYes: $0.answeredYes, notes: $0.notes
            )
        }
    }

    // MARK: - 私有

    private func upsertObservation(
        kind: ObservationKind, externalID: String,
        record: some Encodable, observedAt: Date,
        sourceUpdatedAt: Date, fetchedAt: Date
    ) throws -> IngestOutcome {
        try upsertObservation(
            kind: kind, externalID: externalID, record: record, observedAt: observedAt,
            sourceUpdatedAt: sourceUpdatedAt, fetchedAt: fetchedAt,
            existing: try findObservation(kind: kind, externalID: externalID)
        )
    }

    /// 同上，(kind, externalID) 的既有行由调用方查好（`ingest(appleDaily:)` 比内容时已经查过一次）。
    private func upsertObservation(
        kind: ObservationKind, externalID: String,
        record: some Encodable, observedAt: Date,
        sourceUpdatedAt: Date, fetchedAt: Date,
        existing: RawObservation?
    ) throws -> IngestOutcome {
        let payload = try Self.encoder.encode(record)
        let write = applyObservation(
            kindValue: kind.rawValue, externalID: externalID, payload: payload,
            observedAt: observedAt, sourceUpdatedAt: sourceUpdatedAt, fetchedAt: fetchedAt,
            existing: existing, in: modelContext
        ).write
        switch write {
        case .inserted:
            // Before the save: a save that throws leaves the change in the context, where the next read sees it.
            noteObservationsChanged()
            try modelContext.save()
            return .inserted
        case .replaced(let previous):
            noteObservationsChanged()
            try modelContext.save()
            logger.info("\(kind.rawValue, privacy: .public) \(externalID, privacy: .private(mask: .hash)) 被来源重算，已覆盖")
            return .replaced(previousUpdatedAt: previous)
        case .unchanged, .stale:
            // 来源未更新，或响应乱序拿到了更旧的版本，都不写。拉取路径不区分这两种。
            return .unchanged
        }
    }

    /// 观测写入的核心：(kind, externalID) 的既有行由调用方查好，这里只比较与写入，**不 `save()`**。
    /// `upsertObservation`（拉取路径）逐条 `findObservation` 后每条写完就存；`importEnvelope`（导入路径）
    /// 整表预取成字典、整份载荷只存一次。返回写入结果与写入后的那一行（新插入时是新对象，导入路径把它放回字典）。
    /// `kindValue` 是原样字符串、不经 `ObservationKind` 校验——导入器要能把它不认识的 kind
    /// 原样带回来（R-18-1；`RawObservation.kind` 用字符串存本来就是为了不被枚举绑死）。
    /// 新行插进 `context`（实时路径 `modelContext`，导入路径是导入专用的上下文），`existing` 必须属于同一个上下文。
    func applyObservation(
        kindValue: String, externalID: String, payload: Data,
        observedAt: Date, sourceUpdatedAt: Date, fetchedAt: Date,
        existing: RawObservation?, in context: ModelContext
    ) -> (write: ObservationWrite, row: RawObservation) {
        guard let existing else {
            let fresh = RawObservation(
                kind: kindValue, externalID: externalID, payload: payload,
                observedAt: observedAt, fetchedAt: fetchedAt,
                sourceUpdatedAt: sourceUpdatedAt
            )
            context.insert(fresh)
            return (.inserted, fresh)
        }
        if sourceUpdatedAt == existing.sourceUpdatedAt { return (.unchanged, existing) }
        if sourceUpdatedAt < existing.sourceUpdatedAt { return (.stale, existing) }

        let previous = existing.sourceUpdatedAt
        existing.payload = payload
        existing.observedAt = observedAt
        existing.fetchedAt = fetchedAt
        existing.sourceUpdatedAt = sourceUpdatedAt
        return (.replaced(previousUpdatedAt: previous), existing)
    }

    private func findObservation(kind: ObservationKind, externalID: String) throws -> RawObservation? {
        let kindValue = kind.rawValue
        let descriptor = FetchDescriptor<RawObservation>(
            predicate: #Predicate { $0.kind == kindValue && $0.externalID == externalID }
        )
        return try modelContext.fetch(descriptor).first
    }

    private func observations(kind: ObservationKind, from: Date, to: Date) throws -> [RawObservation] {
        let kindValue = kind.rawValue
        let descriptor = FetchDescriptor<RawObservation>(
            predicate: #Predicate {
                $0.kind == kindValue && $0.observedAt >= from && $0.observedAt < to
            },
            sortBy: [SortDescriptor(\.observedAt)]
        )
        return try modelContext.fetch(descriptor)
    }

    /// 解码一批观测的载荷。R-16-3：解不开的行 `logger.error` 并跳过——不落 degraded 事件、不抛。
    /// 一行坏载荷不该让整段历史读不出来；坏行留在表里，导出与人工排查仍能看到它。
    private func decode<Record: Decodable>(_ type: Record.Type, from rows: [RawObservation]) -> [Record] {
        var records: [Record] = []
        records.reserveCapacity(rows.count)
        for row in rows {
            do {
                records.append(try Self.decoder.decode(Record.self, from: row.payload))
            } catch {
                logger.error(
                    "\(row.kind, privacy: .public) \(row.externalID, privacy: .private(mask: .hash)) 载荷无法解码，已跳过：\(String(describing: error), privacy: .public)"
                )
            }
        }
        return records
    }
}
