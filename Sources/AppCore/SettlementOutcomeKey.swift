import Foundation

/// 诊断报告里结算事件的分组键：触发（`SettlementTrigger.rawValue`）与结果（`settled` / `provisional` / `corrected` / `rebuilt`）。
public struct SettlementOutcomeKey: Sendable, Hashable, Comparable {
    public let trigger: String
    public let outcome: String

    public init(trigger: String, outcome: String) {
        self.trigger = trigger
        self.outcome = outcome
    }

    public static func < (lhs: SettlementOutcomeKey, rhs: SettlementOutcomeKey) -> Bool {
        (lhs.trigger, lhs.outcome) < (rhs.trigger, rhs.outcome)
    }
}
