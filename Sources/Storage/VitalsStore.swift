import Foundation
import os
import SwiftData
import VitalsCore

/// 唯一的写入者。app 侧只有这一个 actor 能写，widget 只读。
@ModelActor
public actor VitalsStore {
    private var logger: Logger {
        Logger(subsystem: "com.thinkspace.dualvitals", category: "store")
    }

    private static let encoder = JSONEncoder()
    private static let decoder = JSONDecoder()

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

    public func ingest(workout: WorkoutRecord, fetchedAt: Date) throws -> IngestOutcome {
        try upsertObservation(
            kind: .workout, externalID: workout.workoutID.rawValue,
            record: workout, observedAt: workout.start,
            // 锻炼没有 updated_at，用结束时刻当版本戳。
            sourceUpdatedAt: workout.end, fetchedAt: fetchedAt
        )
    }

    // MARK: - 读取

    public func cycles(from: Date, to: Date) throws -> [CycleRecord] {
        try observations(kind: .cycle, from: from, to: to)
            .compactMap { try? Self.decoder.decode(CycleRecord.self, from: $0.payload) }
            .sorted { $0.start < $1.start }
    }

    public func sleeps(from: Date, to: Date) throws -> [SleepRecord] {
        try observations(kind: .sleep, from: from, to: to)
            .compactMap { try? Self.decoder.decode(SleepRecord.self, from: $0.payload) }
            .sorted { $0.start < $1.start }
    }

    public func recovery(forCycle cycleID: CycleID) throws -> RecoveryRecord? {
        guard let stored = try findObservation(kind: .recovery, externalID: cycleID.rawValue) else {
            return nil
        }
        return try Self.decoder.decode(RecoveryRecord.self, from: stored.payload)
    }

    // MARK: - 重放

    /// 删除该时刻之后的全部引擎状态，迫使下次运行从原始观测重放。
    /// 返回删除条数。
    ///
    /// 语义是 `updatedAt >= fromCycleStart`，含边界。快照行（`featureKey == "_snapshot"`）
    /// 的 `updatedAt` 是最后处理的周期开始时刻，所以覆盖到被作废周期的快照会一并删掉、
    /// 早于起点的保留——`EngineSnapshotTests` 三条作废测试钉住了这一点。
    @discardableResult
    public func invalidateDerivedState(fromCycleStart: Date) throws -> Int {
        let descriptor = FetchDescriptor<EngineStateRecord>(
            predicate: #Predicate { $0.updatedAt >= fromCycleStart }
        )
        let stale = try modelContext.fetch(descriptor)
        for state in stale { modelContext.delete(state) }
        try modelContext.save()
        if !stale.isEmpty {
            logger.info("作废 \(stale.count) 条引擎状态以便重放")
        }
        return stale.count
    }

    // MARK: - 引擎快照（V2）

    /// 写入引擎快照。同一次 `save()` 里先查后写：`featureKey == "_snapshot"` 的行
    /// 永远只有一条（幂等靠先查后写，不靠唯一约束——CLAUDE.md 禁止 `@Attribute(.unique)`）。
    /// R-15-2：只写这一行；`mean` / `covariance` / `degreesOfFreedom` / `scale` 是遗留列，不碰。
    ///
    /// - `data`：`EngineSnapshot` 的 JSON，对 Storage 是不透明字节（Storage 不 import ModelEngine）。
    /// - `engineVersion`：产出这份快照的 `ModelEngine.version`。调用方下次读到不等的版本就整段重放。
    /// - `at`：**最后处理的周期开始时刻**，写进 `updatedAt`，让 `invalidateDerivedState(fromCycleStart:)`
    ///   作废某周期起的状态时把覆盖到该周期的快照一并删掉。不是写入时刻——写入时刻对重放没有意义。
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

    /// 读回引擎快照；没有快照行时返回 `nil`（冷启动，或刚被 `invalidateDerivedState` 作废）。
    public func loadEngineSnapshot() throws -> (data: Data, engineVersion: String)? {
        guard let row = try findSnapshotRow() else { return nil }
        return (data: row.payload, engineVersion: row.engineVersion)
    }

    /// 快照行。按 `updatedAt` 降序取第一条只是防御：先查后写已保证至多一条。
    private func findSnapshotRow() throws -> EngineStateRecord? {
        let key = EngineStateRecord.snapshotFeatureKey
        var descriptor = FetchDescriptor<EngineStateRecord>(
            predicate: #Predicate { $0.featureKey == key },
            sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }

    // MARK: - 结算

    public func upsertSettlement(_ snapshot: DailySettlementSnapshot) throws {
        let cycleID = snapshot.cycleID
        let descriptor = FetchDescriptor<DailySettlement>(
            predicate: #Predicate { $0.cycleID == cycleID }
        )
        let existing = try modelContext.fetch(descriptor).first
        let target = existing ?? {
            let fresh = DailySettlement()
            modelContext.insert(fresh)
            return fresh
        }()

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

        try modelContext.save()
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

    /// 最新结算的那一行（按结算时刻，不按周期号）。widget 只读这一行。
    public func latestSettlement() throws -> DailySettlementSnapshot? {
        var descriptor = FetchDescriptor<DailySettlement>(
            sortBy: [SortDescriptor(\.settledAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        guard let model = try modelContext.fetch(descriptor).first else { return nil }
        return snapshot(of: model)
    }

    public func settlementCount() throws -> Int {
        try modelContext.fetchCount(FetchDescriptor<DailySettlement>())
    }

    /// `DailySettlement` → 值类型镜像。`latestSettlement()` 与 `settlement(forCycle:)` 共用，
    /// 15 个字段的映射只写一次；`SettlementLookupTests.roundTripIsFieldExact` 逐字守着它。
    private func snapshot(of model: DailySettlement) -> DailySettlementSnapshot {
        DailySettlementSnapshot(
            cycleID: model.cycleID, sleepID: model.sleepID,
            sourceUpdatedAt: model.sourceUpdatedAt, settledAt: model.settledAt,
            microlives: model.microlives, microlivesLower: model.microlivesLower,
            microlivesUpper: model.microlivesUpper,
            baselineAgeLower: model.baselineAgeLower, baselineAgeUpper: model.baselineAgeUpper,
            statusTier: model.statusTier, contextLabels: model.contextLabels,
            headline: model.headline, advice: model.advice,
            dataQuality: DataQuality(rawValue: model.dataQuality) ?? .partial,
            isProvisional: model.isProvisional
        )
    }

    // MARK: - 事件日志

    /// 批量追加事件，**单次 `save()`**（R-15-4）。重放一次可能产生几十条 `engineRun` /
    /// `finding` 事件外加一条 `engineReplay` 摘要（R-17-2），逐条 save 会把一次重放
    /// 拆成几十次磁盘事务；这里全部插入后只 save 一次，要么全落、要么全不落。
    /// 空数组直接 save（无变更的 save 是空操作），不抛。
    public func appendEvents(_ entries: [(cycleID: String, kind: String, detail: Data, at: Date)]) throws {
        for entry in entries {
            modelContext.insert(EventLogEntry(
                recordedAt: entry.at, cycleID: entry.cycleID,
                kind: entry.kind, detail: entry.detail
            ))
        }
        try modelContext.save()
    }

    /// 单条追加 = 长度为 1 的批。签名与阶段 1 相同。
    public func appendEvent(cycleID: String, kind: String, detail: Data, at: Date) throws {
        try appendEvents([(cycleID: cycleID, kind: kind, detail: detail, at: at)])
    }

    public func eventCount() throws -> Int {
        try modelContext.fetchCount(FetchDescriptor<EventLogEntry>())
    }

    // MARK: - 私有

    private func upsertObservation(
        kind: ObservationKind, externalID: String,
        record: some Encodable, observedAt: Date,
        sourceUpdatedAt: Date, fetchedAt: Date
    ) throws -> IngestOutcome {
        let payload = try Self.encoder.encode(record)

        guard let existing = try findObservation(kind: kind, externalID: externalID) else {
            modelContext.insert(RawObservation(
                kind: kind.rawValue, externalID: externalID, payload: payload,
                observedAt: observedAt, fetchedAt: fetchedAt,
                sourceUpdatedAt: sourceUpdatedAt
            ))
            try modelContext.save()
            return .inserted
        }

        // 来源未更新，或响应乱序拿到了更旧的版本，都不写。
        guard sourceUpdatedAt > existing.sourceUpdatedAt else {
            return .unchanged
        }

        let previous = existing.sourceUpdatedAt
        existing.payload = payload
        existing.observedAt = observedAt
        existing.fetchedAt = fetchedAt
        existing.sourceUpdatedAt = sourceUpdatedAt
        try modelContext.save()
        logger.info("\(kind.rawValue, privacy: .public) \(externalID, privacy: .public) 被来源重算，已覆盖")
        return .replaced(previousUpdatedAt: previous)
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
}
