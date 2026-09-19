import Foundation

/// 该记的事件（`FocusEffect.recordEvent`）：Task 12 映射到 Storage 的 `EventLogEntry`（`kind` 字符串 + `detail` JSON）。
/// 自评以事件为真相，记录列是副本（Task 12 规则）。
public struct FocusLogEntry: Sendable, Equatable, Codable, Hashable {
    /// 事件内容。
    public enum Payload: Sendable, Equatable, Codable, Hashable {
        case started(FocusKind)
        case ended(EndReason)
        case rated(SelfRating)
    }

    public let sessionID: UUID
    public let at: Date
    public let payload: Payload

    public init(sessionID: UUID, at: Date, payload: Payload) {
        self.sessionID = sessionID
        self.at = at
        self.payload = payload
    }

    /// 事件种类字符串（计划「命名与版本」表：`"focusSession"`、`"selfRating"`）。
    public var kind: String {
        switch payload {
        case .started, .ended: "focusSession"
        case .rated: "selfRating"
        }
    }
}
