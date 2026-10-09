import Foundation

/// 数据删除的墓碑（阶段 5 B 线，裁定 R-P5-B12）：删除的第一步是写它、最后一步才清它；它在的时候代际闸的准入一律拒绝，下次启动
/// 组合根先把它指的删除续做完。
///
/// 存在 app **私有**的 `UserDefaults.standard`（生产；测试给独立域），不在 App Group：删除全部数据要清掉整个 App Group 域，墓碑必须
/// 活过那一步；删 app 时私有域随之删除，不会留下。`UserDefaults` 线程安全但未标注 Sendable，与 `SharedDefaults` 同一理由包一层。
public struct ErasureTombstone: @unchecked Sendable {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    /// 待续做的删除；nil = 没有。
    public var pending: ErasureRequest? {
        defaults.string(forKey: AppCoreConstants.DataRights.tombstoneDefaultsKey).flatMap(ErasureRequest.init(rawValue:))
    }

    /// 写墓碑；已有一个时留更强的那个。
    public func begin(_ request: ErasureRequest) {
        let merged = max(pending ?? request, request)
        defaults.set(merged.rawValue, forKey: AppCoreConstants.DataRights.tombstoneDefaultsKey)
    }

    public func clear() {
        defaults.removeObject(forKey: AppCoreConstants.DataRights.tombstoneDefaultsKey)
    }
}
