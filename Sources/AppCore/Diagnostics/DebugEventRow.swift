import Foundation

/// 调试页事件列表的一行：记录时刻、种类、周期号、一句摘要（`DebugDigest.eventRows`）。
public struct DebugEventRow: Sendable, Equatable, Identifiable {
    /// 在列表里的序号（最新在前，0 起）；事件表没有主键，时刻可能重复，用序号作标识。
    public let index: Int
    public let recordedAt: Date
    public let kind: String
    public let cycleID: String
    public let summary: String
    /// `degraded` 事件（调试页标颜色）。
    public let isDegraded: Bool

    public var id: Int { index }

    public init(index: Int, recordedAt: Date, kind: String, cycleID: String, summary: String, isDegraded: Bool) {
        self.index = index
        self.recordedAt = recordedAt
        self.kind = kind
        self.cycleID = cycleID
        self.summary = summary
        self.isDegraded = isDegraded
    }
}
