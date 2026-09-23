import Foundation

/// 会话记录里两个 JSON 列（Storage `FocusSessionRecord.segmentsPayload` / `costPayload`）与会话事件 detail 的唯一编码约定。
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

    // MARK: - 事件 detail（`focusSession` / `selfRating`）

    /// 事件 detail 的口径与上面两列**不同**：Foundation 默认的 `JSONEncoder()`（日期 `.deferredToDate` = 2001 纪元秒，不排序键）。
    /// 已落库的事件都是这个口径，换口径要一次迁移——读写事件都只经这两个函数，别用 `.secondsSince1970` 的解码器去读
    ///（会把日期错开 978 307 200 秒）。
    private static let logEntryEncoder = JSONEncoder()
    private static let logEntryDecoder = JSONDecoder()

    public static func encodeLogEntry(_ entry: FocusLogEntry) throws -> Data {
        try logEntryEncoder.encode(entry)
    }

    public static func decodeLogEntry(_ data: Data) throws -> FocusLogEntry {
        try logEntryDecoder.decode(FocusLogEntry.self, from: data)
    }
}
