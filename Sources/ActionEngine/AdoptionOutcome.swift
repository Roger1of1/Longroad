import Foundation

/// 一次已投放动作的采纳判定结果（规格 8.2 采纳信号列；判定在 Task 15）。Task 14 的 E 巩固句只消费这个值（R-A17）。
public enum AdoptionOutcome: String, Sendable, Codable {
    /// 被动信号达到判据。
    case adopted
    /// 信号可判但未达判据。
    case notAdopted
    /// 信号缺失，无法判定（如 D 当日有锻炼但区间时长取不到）。
    case unassessable
}
