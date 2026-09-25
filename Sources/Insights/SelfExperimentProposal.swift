import Foundation

/// 把一条关联转成分块自我实验的提议（本阶段只给提议与排程，分析器在 UI 阶段）。
public struct SelfExperimentProposal: Sendable, Equatable, Codable {
    public let behavior: BehaviorKey
    public let outcome: AssociationOutcome
    /// 2–4（SleepBandits 2020：越短越多人做完）。
    public let blockLengthDays: Int
    /// 按本人结局 SD 与效应估。
    public let estimatedDaysNeeded: Int
    public let schedule: [ExperimentBlock]

    public init(
        behavior: BehaviorKey, outcome: AssociationOutcome, blockLengthDays: Int, estimatedDaysNeeded: Int, schedule: [ExperimentBlock]
    ) {
        self.behavior = behavior
        self.outcome = outcome
        self.blockLengthDays = blockLengthDays
        self.estimatedDaysNeeded = estimatedDaysNeeded
        self.schedule = schedule
    }
}
