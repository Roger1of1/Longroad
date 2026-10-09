import Foundation

/// 周报最后一句的建议（语言中立）：本周动作、试一个关联（转自我实验）、照旧。
public enum SuggestionFact: Sendable, Equatable, Codable {
    /// `ActionID.rawValue` 与措辞序号。
    case weeklyAction(actionKey: String, variant: Int)
    case tryAssociation(BehaviorKey)
    case keepGoing
}
