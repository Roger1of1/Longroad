import Foundation

/// 会话记录里两个 JSON 列的唯一编码约定（Storage `FocusSessionRecord.segmentsPayload` / `costPayload`）。
///
/// 主 app（Task 12 `FocusSessionService`）写、widget（Task 14：进行中会话的读 / 走条目与进度）读，两边都只经这里，
/// 不各自 `JSONEncoder()`。`segmentsPayload` 是**预排段表** `plannedSegments`（会话开始时一次算到兜底），
/// 实际发生的段由 `FocusSessionMachine.completedSegments(_:until:)` 按 `end` 截断得到，不另存。
/// 编码：`.sortedKeys` + 日期 `.secondsSince1970`（与 `SceneEngine.SceneSnapshotCodec` 同一口径）。
public enum FocusSessionCodec {
    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .secondsSince1970
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }()

    public static func encodeSegments(_ segments: [Segment]) throws -> Data {
        try encoder.encode(segments)
    }

    public static func decodeSegments(_ data: Data) throws -> [Segment] {
        try decoder.decode([Segment].self, from: data)
    }

    public static func encodeCost(_ cost: FocusCost) throws -> Data {
        try encoder.encode(cost)
    }

    public static func decodeCost(_ data: Data) throws -> FocusCost {
        try decoder.decode(FocusCost.self, from: data)
    }
}
