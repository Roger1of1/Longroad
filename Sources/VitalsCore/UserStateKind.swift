import Foundation

/// 用户标的状态种类（阶段 7 Task 15）。rawValue 是契约（进事件表与导出），不含禁用词。
public enum UserStateKind: String, Sendable, Hashable, Codable, CaseIterable {
    case feelingUnwell
}
