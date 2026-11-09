import Foundation
import SwiftData

/// The current raw-observation model: the class nested in `VitalsSchema.V6` (schema 6.0.0).
///
/// Code uses this alias, never `VitalsSchema.V6.RawObservation`. The class that wrote every 4.0.0 and 5.0.0 store keeps the
/// top-level name `RawObservation`, frozen for `V4` and `V5` (`RawObservation.swift`; `SchemaV4Tests` pins that it stays top
/// level). A `FetchDescriptor` or an insert that names `RawObservation` against a 6.0.0 container fails at run time, so
/// `FrozenModelGuardTests` refuses one in the sources.
public typealias RawObservationRecord = VitalsSchema.V6.RawObservation

extension VitalsSchema.V6 {
    /// 第一层：原样保存的观测 (schema 6.0.0).
    ///
    /// The six columns of 4.0.0 and 5.0.0, unchanged, with two indexes (the data review's D5, Roger, 9 November 2026): every read
    /// names one `kind`, and then either the source's identifier (`upsertObservation`'s lookup by `externalID` on every ingest,
    /// the backup import) or a time range (`observations(kind:from:to:)`, by `observedAt`). Without an index each was a scan of the
    /// whole table, payloads included.
    ///
    /// `kind` carries a version hash modifier, for the reason given at `VitalsSchema.V6.EventLogEntry`: indexes alone leave Core
    /// Data's version hash unchanged. `SchemaV6Tests` pins the layout, the indexes and the hashes.
    @Model
    public final class RawObservation {
        #Index<RawObservation>([\.kind, \.externalID], [\.kind, \.observedAt])

        @Attribute(hashModifier: "6.0.0-indexes")
        public var kind: String = ""
        /// WHOOP 的 cycle_id / sleep_id / workout_id，或 HealthKit 的日期键。
        public var externalID: String = ""
        public var payload: Data = Data()
        /// 这条观测描述的时刻（周期开始、睡眠开始等）。
        public var observedAt: Date = Date(timeIntervalSince1970: 0)
        /// 我们把它拉下来的时刻。
        public var fetchedAt: Date = Date(timeIntervalSince1970: 0)
        /// 来源系统标记的最后修改时刻。变化即触发重放。
        public var sourceUpdatedAt: Date = Date(timeIntervalSince1970: 0)

        public init(
            kind: String = "", externalID: String = "", payload: Data = Data(),
            observedAt: Date = Date(timeIntervalSince1970: 0),
            fetchedAt: Date = Date(timeIntervalSince1970: 0),
            sourceUpdatedAt: Date = Date(timeIntervalSince1970: 0)
        ) {
            self.kind = kind
            self.externalID = externalID
            self.payload = payload
            self.observedAt = observedAt
            self.fetchedAt = fetchedAt
            self.sourceUpdatedAt = sourceUpdatedAt
        }
    }
}
