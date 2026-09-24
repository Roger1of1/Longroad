import Foundation

/// 一个因子在本场会话的处理方式（Task 10 的生命周期给；缺省 = `randomized`）。
public enum FactorMode: String, Sendable, Codable, CaseIterable {
    /// 照常随机化，P(high) = 0.5。
    case randomized
    /// 已结论「多动有帮助」：固定为高水平（p = 1）。
    case fixedHigh
    /// 已结论「看不出差别或可能反效果」：固定为低水平（p = 0）。
    case fixedLow
    /// 一年期限到仍未结论：回到节奏表的值，不在实验里（p 记 nil）。
    case tableDefault

    /// 单元记录里的 P(high)：随机 0.5、固定赢家 1 / 0、回表 nil（阶段 4 计划 Task 7「p 的记法」）。
    public var probability: Double? {
        switch self {
        case .randomized: ExperimentConstants.probability
        case .fixedHigh: 1
        case .fixedLow: 0
        case .tableDefault: nil
        }
    }
}
