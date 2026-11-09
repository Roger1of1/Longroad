import Foundation
import os
import SwiftData

/// 数据权利的两种删除（阶段 5 B 线，裁定 R-P5-B10、B11）。都幂等（已经删过的再删是空操作），调用方的墓碑续做（`AppCore.DataErasureService`）
/// 靠这一点。
///
/// **Batch deletes** (D8, 8 November 2026): each table, or each table's matching rows, goes with SwiftData's
/// `delete(model:where:)`, which deletes in the store without loading the rows. The old way fetched every row of every table
/// (every payload and detail) into memory first, which on a large store could end the process and, since the tombstone makes the
/// next launch start the deletion again, do so on every launch. The rows are counted first (`fetchCount`) for the return value.
/// Then one `save()` as before. SwiftData may commit a table's batch delete on its own rather than with the others; a process
/// killed between two tables leaves the rest for the tombstone's resume, which deletes again from the start, so the end state is
/// the same as before: every row gone. The change history and the compaction marker follow as before.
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
        let kinds = Self.whoopPurgedObservationKinds.map(\.rawValue).sorted()
        deleted += try deleteEvery(RawObservationRecord.self, where: #Predicate { kinds.contains($0.kind) })
        let retainedKinds = retained.sorted()
        deleted += try deleteEvery(EventLogRecord.self, where: #Predicate { !retainedKinds.contains($0.kind) })
        deleted += try deleteEvery(EngineStateRecord.self)
        deleted += try deleteEvery(DailySettlement.self)
        deleted += try deleteEvery(SceneSnapshotRecord.self)
        deleted += try deleteEvery(JournalTag.self)
        try modelContext.save()
        forgetDegradationReasons()
        forgetNightSourceTimeline()
        return deleted
    }

    /// 删除全部数据（R-P5-B11）：库里 8 张表全删（D8: a batch delete per table, type doc）。容器开着，不删文件；返回删掉的行数。
    @discardableResult
    public func deleteAllRows() throws -> Int {
        var deleted = 0
        deleted += try deleteEvery(RawObservationRecord.self)
        deleted += try deleteEvery(EngineStateRecord.self)
        deleted += try deleteEvery(EventLogRecord.self)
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
            "RawObservation": try modelContext.fetchCount(FetchDescriptor<RawObservationRecord>()),
            "EngineStateRecord": try modelContext.fetchCount(FetchDescriptor<EngineStateRecord>()),
            "EventLogEntry": try modelContext.fetchCount(FetchDescriptor<EventLogRecord>()),
            "DailySettlement": try modelContext.fetchCount(FetchDescriptor<DailySettlement>()),
            "JournalTag": try modelContext.fetchCount(FetchDescriptor<JournalTag>()),
            "SceneSnapshotRecord": try modelContext.fetchCount(FetchDescriptor<SceneSnapshotRecord>()),
            "FocusSessionRecord": try modelContext.fetchCount(FetchDescriptor<FocusSessionRecord>()),
            "ExperimentUnitRecord": try modelContext.fetchCount(FetchDescriptor<ExperimentUnitRecord>()),
        ]
    }

    /// 删某表全部行，或 `predicate` 选中的行（D8：batch delete, without loading them; the caller saves once）。Returns how many there
    /// were.
    private func deleteEvery<Model: PersistentModel>(_ type: Model.Type, where predicate: Predicate<Model>? = nil) throws -> Int {
        let count = try modelContext.fetchCount(FetchDescriptor<Model>(predicate: predicate))
        guard count > 0 else { return 0 }
        try modelContext.delete(model: type, where: predicate)
        return count
    }
}
