import Foundation

/// 感觉打卡被拒的原因（阶段 7 Task 22）。
public enum FeelCheckInError: Error, Sendable, Equatable {
    /// 感觉或精力不在 1…5。
    case outOfRange
}
