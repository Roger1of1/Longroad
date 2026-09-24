import Foundation

/// `DiagnosticsArchive.store` 拒收的载荷。
public enum DiagnosticsArchiveError: Error, Sendable, Equatable {
    /// 超过 `AppCoreConstants.Diagnostics.maximumPayloadBytes`（字节数）。
    case payloadTooLarge(Int)
    /// 不是 JSON 对象。
    case notJSONObject
}
