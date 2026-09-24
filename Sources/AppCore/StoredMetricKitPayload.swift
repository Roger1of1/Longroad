import Foundation

/// 诊断目录里的一个 MetricKit 载荷（`DiagnosticsArchive.payloads()`）。
public struct StoredMetricKitPayload: Sendable, Equatable {
    public let kind: MetricKitPayloadKind
    /// 收到的时刻（文件名里的毫秒）；报告只取它的「日」。
    public let receivedAt: Date
    /// `jsonRepresentation()` 原样。
    public let json: Data

    public init(kind: MetricKitPayloadKind, receivedAt: Date, json: Data) {
        self.kind = kind
        self.receivedAt = receivedAt
        self.json = json
    }
}
