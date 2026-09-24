import Foundation

/// 动作的节奏（规格 8.3「每天最多一条日动作（含 E）；周动作每周最多一条」）。
public enum ActionCadence: String, Sendable, Codable {
    /// 日动作：A、B、C、D、E，每个结算周期恰好一条决定。
    case daily
    /// 周动作：W，每周日晚随周报投放（规格 8.2 W、7.4）。
    case weekly
}
