import Foundation
import VitalsCore

/// `AcuteRuleEngine.step` 一夜的输出。
public struct AcuteStepOutput: Sendable, Equatable {
    public let verdict: AcuteVerdict
    /// 事后改标：dayIndex → 标签。R1 确认给 dayIndex−1 打 .exogenous；
    /// R3 给 clusterStartDay..<dayIndex（不含当夜）打 .transientImmune，同键时 R3 覆盖 R1
    /// （R-8-9 让簇内的夜不再退回 R1，同键场景已不可达，覆盖语义保留为防御性约定）。
    /// 调用方按键升序并入 EngineSnapshot.relabels；R3 撤销的信号 = 值里含 .transientImmune。
    public let relabelDays: [Int: ContextLabel]
    /// R0：确认层阈值 h 的倍数：1.0，或当夜 R0 标签里最大的倍数（1.5；只有 CLOCK_SHIFT 时 1.25，`EngineParameters.Labels`）。
    public let thresholdMultiplier: Double
    /// R0：当夜是否允许单独触发。带任一 R0 标签（`AcuteRules.contextLabels`）时 false。
    public let allowsStandaloneTrigger: Bool
    /// R2 候选当夜为黄。
    public let isYellow: Bool

    /// 公开 memberwise 初始化器（契约修订 2）：Task 14 在急性层未激活期构造空输出需要。
    public init(
        verdict: AcuteVerdict,
        relabelDays: [Int: ContextLabel],
        thresholdMultiplier: Double,
        allowsStandaloneTrigger: Bool,
        isYellow: Bool
    ) {
        self.verdict = verdict
        self.relabelDays = relabelDays
        self.thresholdMultiplier = thresholdMultiplier
        self.allowsStandaloneTrigger = allowsStandaloneTrigger
        self.isYellow = isYellow
    }
}
