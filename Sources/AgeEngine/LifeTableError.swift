import Foundation

/// `LifeTable.bundled(region:)` 的失败原因。调用方对 `regionNotFound` 回退 `LifeTable.fallbackRegion`。
public enum LifeTableError: Error, Sendable, Equatable {
    /// 内置资源里没有该区域。
    case regionNotFound(String)
    /// 包资源缺失或解析失败（打包问题，不是运行时数据问题）。
    case resourceUnavailable(String)
}
