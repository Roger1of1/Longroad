import Foundation

/// 一天的触发源判定结果（`TriggerEvaluator.evaluate`）。不含选择：哪条动作出、哪条被挡由 Task 14 决定。
public struct TriggerEvaluation: Sendable, Equatable, Codable {
    /// 今天成立的源，按 `TriggerSource.allCases` 序；急性激活时含 `.acute`。不含只在周选择里评估的 `aerobicDecline` / `vo2Stale`。
    public let sources: [TriggerSource]
    /// 输入或样本不足、无法判定的源，同序；与 `sources` 不相交。
    public let notEvaluable: [TriggerSource]
    /// 急性激活（R-A16）：Task 14 据此只留 D / E。
    public let acuteActive: Bool
    /// 今天是否派生触发（触发 2、3）的计数日：标签不暂停计数（`ContextLabel.pausesActionTriggerCounting`）。
    /// 各触发还各自要求输入齐（触发 2 要 Y，触发 3 要可评估的微生命），见 `TriggerEvaluator`。
    public let countedDay: Bool
    public let quantities: TriggerQuantities

    public init(
        sources: [TriggerSource],
        notEvaluable: [TriggerSource],
        acuteActive: Bool,
        countedDay: Bool,
        quantities: TriggerQuantities
    ) {
        self.sources = sources
        self.notEvaluable = notEvaluable
        self.acuteActive = acuteActive
        self.countedDay = countedDay
        self.quantities = quantities
    }
}
