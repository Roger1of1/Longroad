import Foundation
import Storage

/// 打开容器之前的 schema 标记比对结果（承接清单第 10 条；`ReadOnlyVitalsStore.canOpen(storeDirectory:)` 的三分法）。
public enum SceneWidgetStoreGate: Sendable, Equatable {
    /// 标记与本 widget 的 schema 版本严格相等：可以只读打开。
    case ready
    /// 没有标记：主 app 从没建过容器（刚装好、还没打开过）。
    case missing
    /// 标记存在但版本不等或解不开：等主 app 迁移。
    case mismatch
}

extension SceneWidgetStoreGate {

    /// 读存储目录里的 schema 标记（只读，不建目录）：严格相等才 `.ready`（`ReadOnlyVitalsStore.canOpen` 的同一判定），
    /// 否则按标记文件在不在分 `.missing` / `.mismatch`——只影响占位那句话，两者都不打开容器。
    public static func evaluate(storeDirectory: URL) -> SceneWidgetStoreGate {
        if ReadOnlyVitalsStore.canOpen(storeDirectory: storeDirectory) {
            return .ready
        }
        let marker = storeDirectory.appendingPathComponent(VitalsStoreLocation.schemaMarkerFileName)
        return FileManager.default.fileExists(atPath: marker.path) ? .mismatch : .missing
    }
}
