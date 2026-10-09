import Foundation

/// MetricKit 载荷的两种（`MXMetricPayload` / `MXDiagnosticPayload`）。原始值进文件名。
public enum MetricKitPayloadKind: String, Sendable, Equatable, CaseIterable {
    /// 每日指标（CPU、内存、启动、退出原因、卡顿直方图）。
    case metric
    /// 诊断（崩溃、卡顿、CPU 异常、磁盘写入异常、启动诊断，带调用栈）。
    case diagnostic
}
