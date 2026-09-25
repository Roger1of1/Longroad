import Foundation

/// 目录里的一条：稳定的键（审计与文档用，如 `"action.A.0"`）与它的两种语言。各区域把自己的全部文案列成 `[CopyEntry]`
///（如 `ActionCopy.catalog`），目录测试逐条核对两种语言齐全、占位符配对、禁用词与长度。
public struct CopyEntry: Sendable, Hashable {
    public let key: String
    public let copy: LocalizedCopy

    public init(_ key: String, _ copy: LocalizedCopy) {
        self.key = key
        self.copy = copy
    }
}
