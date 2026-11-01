import Foundation
import os
import SwiftData

/// 数据权利的两种删除（阶段 5 B 线，裁定 R-P5-B10、B11）。两个方法都是**一次 `save()`**：SQLite 一个事务，进程在中途被杀要么全删、
/// 要么一条没删；都幂等（已经删过的再删是空操作），调用方的墓碑续做（`AppCore.DataErasureService`）靠这一点。
///
/// 事件表平时只加不改（第三层「追加写、不可变」）；这里是唯一的例外——用户要求删除自己的数据高于审计轨迹的不可变性。
extension VitalsStore {

    /// 断开 WHOOP 并删除 WHOOP 数据（R-P5-B10）删掉的原始观测种类：WHOOP 的四种（含从没写过的遗留 `workout`，它是阶段 1 的 WHOOP 锻炼
    /// 形状）与 Apple 日聚合（键是 WHOOP 周期号、窗口由 WHOOP 睡眠定；苹果健康里的样本不动，重连后回填按 HealthKit 重聚合）。
    public static let whoopPurgedObservationKinds: Set<ObservationKind> = [.cycle, .sleep, .recovery, .workout, .whoopWorkout, .appleDaily]

    /// 删 WHOOP 来源的记录与由它算出、以后会重算的一切：上面几种原始观测、全部引擎状态行（快照、检查点、校准备忘、年龄与体型、
    /// 假日表、回填进度、重授权标志）、全部结算、全部场景快照、journal 标签（WHOOP 导出的内容），以及 `retainingEventKinds` 之外的
    /// 全部事件。专注会话与实验单元不动（本人的活动与随机化日志）。返回删掉的行数。
    @discardableResult
    public func purgeWhoopData(retainingEventKinds retained: Set<String>) throws -> Int {
        var deleted = 0
        let kinds = Set(Self.whoopPurgedObservationKinds.map(\.rawValue))
        for row in try modelContext.fetch(FetchDescriptor<RawObservation>()) where kinds.contains(row.kind) {
            modelContext.delete(row)
            deleted += 1
        }
        for row in try modelContext.fetch(FetchDescriptor<EventLogEntry>()) where !retained.contains(row.kind) {
            modelContext.delete(row)
            deleted += 1
        }
        deleted += try deleteEvery(EngineStateRecord.self)
        deleted += try deleteEvery(DailySettlement.self)
        deleted += try deleteEvery(SceneSnapshotRecord.self)
        deleted += try deleteEvery(JournalTag.self)
        try modelContext.save()
        forgetDegradationReasons()
        forgetNightSourceTimeline()
        return deleted
    }

    /// 删除全部数据（R-P5-B11）：库里 8 张表逐行删。容器开着，不删文件；返回删掉的行数。
    @discardableResult
    public func deleteAllRows() throws -> Int {
        var deleted = 0
        deleted += try deleteEvery(RawObservation.self)
        deleted += try deleteEvery(EngineStateRecord.self)
        deleted += try deleteEvery(EventLogEntry.self)
        deleted += try deleteEvery(DailySettlement.self)
        deleted += try deleteEvery(JournalTag.self)
        deleted += try deleteEvery(SceneSnapshotRecord.self)
        deleted += try deleteEvery(FocusSessionRecord.self)
        deleted += try deleteEvery(ExperimentUnitRecord.self)
        try modelContext.save()
        deleteChangeHistory()
        forgetDegradationReasons()
        forgetNightSourceTimeline()
        return deleted
    }

    /// SwiftData's persistent history: the store keeps a log of every insert, update and delete (which row of which model, the
    /// columns changed, when), about 18 changes a morning, and "Delete All Data" left 1,059 such rows behind even after the
    /// compaction (ST-3, `StoreHistoryTests` on Xcode Cloud build 9, 1 November 2026). No health value is in it, but when and what
    /// the app wrote is the person's data too, so the deletion removes the log as well. Best effort, after the rows' own save: a
    /// failure here is logged and never undoes or fails the deletion.
    private func deleteChangeHistory() {
        do {
            try modelContext.deleteHistory(HistoryDescriptor<DefaultHistoryTransaction>(predicate: nil))
        } catch {
            Logger(subsystem: "com.longroad.app", category: "store")
                .error("Delete All Data: the change history could not be deleted: \(String(describing: error), privacy: .public)")
        }
    }

    /// Asks the next launch to compact the store file (`VitalsStoreCompaction`): deleted rows stay in SQLite's free pages
    /// and log until then. Called after `deleteAllRows()`; the compaction itself needs the store closed, so it runs before
    /// the next launch opens the container (`VitalsSchema.container(at:)`). Writes a marker file beside the store;
    /// idempotent; nothing for an in-memory store.
    public func scheduleCompaction() throws {
        guard let configuration = modelContainer.configurations.first, !configuration.isStoredInMemoryOnly else { return }
        try VitalsStoreCompaction.markPending(inStoreDirectory: configuration.url.deletingLastPathComponent())
    }

    /// 各表行数（删除的测试核对用），按表名。
    public func rowCounts() throws -> [String: Int] {
        [
            "RawObservation": try modelContext.fetchCount(FetchDescriptor<RawObservation>()),
            "EngineStateRecord": try modelContext.fetchCount(FetchDescriptor<EngineStateRecord>()),
            "EventLogEntry": try modelContext.fetchCount(FetchDescriptor<EventLogEntry>()),
            "DailySettlement": try modelContext.fetchCount(FetchDescriptor<DailySettlement>()),
            "JournalTag": try modelContext.fetchCount(FetchDescriptor<JournalTag>()),
            "SceneSnapshotRecord": try modelContext.fetchCount(FetchDescriptor<SceneSnapshotRecord>()),
            "FocusSessionRecord": try modelContext.fetchCount(FetchDescriptor<FocusSessionRecord>()),
            "ExperimentUnitRecord": try modelContext.fetchCount(FetchDescriptor<ExperimentUnitRecord>()),
        ]
    }

    /// 标记删除某表全部行（不 `save()`，调用方一次存）。
    private func deleteEvery<Model: PersistentModel>(_ type: Model.Type) throws -> Int {
        let rows = try modelContext.fetch(FetchDescriptor<Model>())
        for row in rows { modelContext.delete(row) }
        return rows.count
    }
}
