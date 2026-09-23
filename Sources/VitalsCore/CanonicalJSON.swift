import Foundation

/// 跨进程共享的 JSON 列的规范编码：`.sortedKeys` + 日期 `.secondsSince1970`（解码同一日期策略）。
///
/// `SceneEngine.SceneSnapshotCodec`（场景快照，主 app 写、widget 读）与 `FocusSession.FocusSessionCodec` 的两个记录列
///（段表、成本）都是它的薄包装。键序固定让同一值两次编码逐字节相同（Storage 靠内容相等判「重写同一份」）；
/// 日期策略显式写死，不依赖 Foundation 的默认 `.deferredToDate`（2001 纪元）——两边口径一旦不一致，读方会静默解错。
///
/// 编码器与解码器不公开：`JSONEncoder` 是引用类型，公开的共享实例谁都能改它的策略，改一处就改了全部已落库列的口径。
/// 已落库字节不许变（`CanonicalJSONTests` 用改前的配置逐字节比对）；**不是**规范口径的列（事件 detail 用 Foundation 默认
/// `JSONEncoder()`，见 `FocusSessionCodec.encodeLogEntry`）不要改走这里，那会改已落库的字节。
public enum CanonicalJSON {
    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .secondsSince1970
        return encoder
    }()

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }()

    public static func encode<Value: Encodable>(_ value: Value) throws -> Data {
        try encoder.encode(value)
    }

    public static func decode<Value: Decodable>(_ type: Value.Type, from data: Data) throws -> Value {
        try decoder.decode(type, from: data)
    }
}
