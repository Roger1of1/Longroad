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

    public func latestSettlement() throws -> DailySettlementSnapshot? {
        var descriptor = FetchDescriptor<DailySettlement>(
            sortBy: [SortDescriptor(\.settledAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        guard let model = try modelContext.fetch(descriptor).first else { return nil }
        return DailySettlementSnapshot(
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

    public func settlementCount() throws -> Int {
        try modelContext.fetchCount(FetchDescriptor<DailySettlement>())
    }

    // MARK: - 事件日志

    public func appendEvent(cycleID: String, kind: String, detail: Data, at: Date) throws {
        modelContext.insert(EventLogEntry(
            recordedAt: at, cycleID: cycleID, kind: kind, detail: detail
        ))
        try modelContext.save()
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
