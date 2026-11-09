import Foundation
import SwiftData

/// The current event-log model: the class nested in `VitalsSchema.V6` (schema 6.0.0).
///
/// Code uses this alias, never `VitalsSchema.V6.EventLogEntry`. The class that wrote every 4.0.0 and 5.0.0 store keeps the
/// top-level name `EventLogEntry`, frozen for `V4` and `V5` (`EventLogEntry.swift`; `SchemaV4Tests` pins that it stays top level),
/// and keeps the event-kind constants its callers name (`EventLogEntry.degradedKind` and the others). A `FetchDescriptor` or an
/// insert that names `EventLogEntry` against a 6.0.0 container fails at run time, so `FrozenModelGuardTests` refuses one in the
/// sources.
public typealias EventLogRecord = VitalsSchema.V6.EventLogEntry

extension VitalsSchema.V6 {
    /// 第三层：追加写、不可变的事件日志 (schema 6.0.0).
    ///
    /// Rows are appended and never changed. Since 9 November 2026 (Roger: "清理旧记录加索引", the data review's D3) superseded
    /// `engineRun` and `dailyReport` rows are removed, the ones a newer row of the same cycle replaced for every reader
    /// (`VitalsStore.removeEvents`, decided by Ingestion's `SupersededEvents`); no other row is ever removed but by the deletions.
    ///
    /// The four columns of 4.0.0 and 5.0.0, unchanged, with two indexes (the data review's D5, Roger, 9 November 2026): every
    /// read of the table names one `kind`, and then either a time (`events(kind:from:to:)`, `recordedSince`, the order by
    /// `recordedAt` every read asks for) or some cycles (`events(kind:cycleIDs:)`, the guarded appends, `latestEventPerCycle`).
    /// Without an index each of them was a scan of the whole table, details included.
    ///
    /// `kind` carries a version hash modifier. Core Data's version hash covers an entity's name and its properties, not its
    /// indexes, so without it 6.0.0 would hash like 5.0.0: the migration plan would hold two versions with one checksum, and a
    /// 5.0.0 store would open as it is, without the indexes. With it the entity's hash differs, a 5.0.0 store is recognised as
    /// one, and the lightweight stage `V5 → V6` builds the table with its indexes. The modifier never changes the column.
    /// `SchemaV6Tests` pins the layout, the indexes and the hashes.
    @Model
    public final class EventLogEntry {
        #Index<EventLogEntry>([\.kind, \.recordedAt], [\.kind, \.cycleID])

        public var recordedAt: Date = Date(timeIntervalSince1970: 0)
        public var cycleID: String = ""
        /// 事件种类（`degraded`、`engineRun`、`finding`、`settlement`、`dailyReport`…）；常量在各写入方
        ///（`EngineService.engineRunEventKind`、`DailyReport.eventKind` 等），Storage 不校验取值。
        @Attribute(hashModifier: "6.0.0-indexes")
        public var kind: String = ""
        /// 该事件的结构化负载，JSON。
        public var detail: Data = Data()

        public init(
            recordedAt: Date = Date(timeIntervalSince1970: 0),
            cycleID: String = "", kind: String = "", detail: Data = Data()
        ) {
            self.recordedAt = recordedAt
            self.cycleID = cycleID
            self.kind = kind
            self.detail = detail
        }
    }
}
