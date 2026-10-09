import Foundation

/// 一条数据说明（`DailyReport.dataNotes`：跨源偏移、周期门控、VO2 剔除、设备更换……只陈述，不判断）。数值按 `unit`。
public struct DataNote: Sendable, Equatable, Codable {
    public let kind: DataNoteKind
    public let value: Double?
    public let unit: MetricUnit?
    /// 从哪一天起（如换设备日、门控开始日）。
    public let since: LocalDay?

    public init(kind: DataNoteKind, value: Double? = nil, unit: MetricUnit? = nil, since: LocalDay? = nil) {
        self.kind = kind
        self.value = value
        self.unit = unit
        self.since = since
    }
}
