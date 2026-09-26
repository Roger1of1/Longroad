import Foundation

/// 周报第五句「一条建议」（计划 Task 24 规则 5）：周动作 W（有则优先）> strength = clear 的行为关联的「试一试」（转自我实验，T25；
/// clear 按定义已过实际意义门）> 「照这样保持」。只有 suggestive 的关联不进建议（「关联，未证实」本来就弱，再弱的不拿来劝人）。
/// 这一周什么数据都没有时连「照这样保持」也不说（没看就说「照旧」是没看就下结论；新用户的周报只有「数据还不够」一句）。纯函数。
public enum SuggestionPicker {

    public static func pick(weeklyAction: SuggestionFact?, associations: [BehaviorAssociation], weekHasData: Bool) -> SuggestionFact? {
        if case .weeklyAction = weeklyAction { return weeklyAction }
        if let association = clearest(associations) { return .tryAssociation(association.behavior) }
        return weekHasData ? .keepGoing : nil
    }

    /// clear 的关联里 q 最小的一条（最站得住）；并列按行为、再按结局的声明顺序。
    static func clearest(_ associations: [BehaviorAssociation]) -> BehaviorAssociation? {
        let behaviorOrder = Dictionary(uniqueKeysWithValues: BehaviorKey.allCases.enumerated().map { ($1, $0) })
        let outcomeOrder = Dictionary(uniqueKeysWithValues: AssociationOutcome.allCases.enumerated().map { ($1, $0) })
        return associations.filter { $0.strength == .clear }.min { lhs, rhs in
            if lhs.qValue != rhs.qValue { return lhs.qValue < rhs.qValue }
            let (lb, rb) = (behaviorOrder[lhs.behavior] ?? 0, behaviorOrder[rhs.behavior] ?? 0)
            if lb != rb { return lb < rb }
            return (outcomeOrder[lhs.outcome] ?? 0) < (outcomeOrder[rhs.outcome] ?? 0)
        }
    }
}
