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
    /// The marker is there but cannot be read now (23 November 2026): the store's directory is Data Protection class C
    /// (`VitalsStoreLocation.storeProtection`), so before the first unlock after a restart no file in it can be opened. Until
    /// then every such read was taken for a version mismatch ("Open Longroad to finish updating", `.never`), and the widget
    /// waited for the app; now it is the store not readable yet, asked again in 30 minutes (`SceneWidgetLoader`).
    case unreadable
}

extension SceneWidgetStoreGate {

    /// 读存储目录里的 schema 标记（只读，不建目录）：严格相等才 `.ready`（`ReadOnlyVitalsStore.canOpen` 的同一判定），
    /// 否则按标记文件在不在分 `.missing` / `.mismatch`——只影响占位那句话，两者都不打开容器。
    /// A marker that is there but cannot be read (a file error, not a malformed version) is `.unreadable`: the phone is locked
    /// since a restart, or the file cannot be opened for the moment; a malformed one stays `.mismatch`.
    public static func evaluate(storeDirectory: URL) -> SceneWidgetStoreGate {
        if ReadOnlyVitalsStore.canOpen(storeDirectory: storeDirectory) {
            return .ready
        }
        let marker = storeDirectory.appendingPathComponent(VitalsStoreLocation.schemaMarkerFileName)
        guard FileManager.default.fileExists(atPath: marker.path) else { return .missing }
        do {
            _ = try VitalsStoreLocation.readSchemaMarker(inStoreDirectory: storeDirectory)
            return .mismatch
        } catch VitalsStoreLocationError.corruptedSchemaMarker {
            return .mismatch
        } catch {
            return .unreadable
        }
    }
}
