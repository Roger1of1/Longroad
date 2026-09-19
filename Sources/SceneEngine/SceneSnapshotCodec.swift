import Foundation

/// `SceneSnapshot` ↔ `SceneSnapshotRecord.payload`（Storage 的 `Data` 列）的唯一编码约定。
///
/// 主 app 进程（Task 12 `SceneService`）写、widget 进程（Task 14 timeline provider）读，两边都只经这里，
/// 不各自 `JSONEncoder()`——日期策略、键序一旦两边不一致，widget 就会静默解不开而卡在占位视图（规格 11.6）。
/// 放在 SceneEngine 是因为 widget 不链接 AppCore / Storage 之外的包（阶段 3 计划 Global Constraints「依赖边界」）。
///
/// 编码：标准 JSON，`.sortedKeys`（同一快照两次编码逐字节相同，Storage 靠内容相等判「重写同一份」），
/// 日期用 `.secondsSince1970`（显式写死，不依赖 Foundation 的默认策略）。
public enum SceneSnapshotCodec {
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

    public static func encode(_ snapshot: SceneSnapshot) throws -> Data {
        try encoder.encode(snapshot)
    }

    public static func decode(_ data: Data) throws -> SceneSnapshot {
        try decoder.decode(SceneSnapshot.self, from: data)
    }
}
