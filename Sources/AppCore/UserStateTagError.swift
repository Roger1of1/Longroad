import Foundation

/// 用户标签的改动被拒的原因（阶段 7 Task 15）。
public enum UserStateTagError: Error, Sendable, Equatable {
    /// 没有这个 id 的标签（已删掉，或从没有过）。
    case notFound
}
