import Foundation
import VitalsCore

/// 生殖健康区间读没读到（阶段 7 Task 12，裁定 R-P7-M3；来源见阶段 7 Task 34、R-P7-I4）。把「没读（还没请求过读权限、生产仍是旧规则）」与「读了、没有区间」分开，
/// 因为两者的门控规则不同（R-P7-18 与 Q2「不同意」分支）：
/// - `unavailable`：没有来源。宫内节育器规则对所有人适用——已登记周期 ≥ 3 个且最近周期长 CV < 20% 才建周期，否则相位未知
///  （`MenstrualPhase.UnknownReason.fewLoggedCycles` / `.irregularCycles`）；孕期不特殊处理（Q2 原文）。生产仍是旧月经规则（T12 未采纳）时恒为它。
/// - `available(intervals)`：区间是全部事实（可以为空）。激素避孕 → 不建；宫内节育器 → 规律才建；妊娠 / 哺乳与其后 12 周 → 不建；
///   区间之外按自然周期（已登记周期 < 3 个时用档案周期长）。
public enum ReproductiveStatusCoverage: Sendable, Hashable, Codable {
    case unavailable
    case available([ReproductiveStatusInterval])

    /// 读到了生殖健康区间（可以为空）。
    public var isAvailable: Bool {
        if case .available = self { return true }
        return false
    }

    /// 读到的区间（`unavailable` 为空）。
    public var intervals: [ReproductiveStatusInterval] {
        switch self {
        case .unavailable: []
        case .available(let intervals): intervals
        }
    }
}
