import Foundation
import VitalsCore

/// `AcuteRuleEngine.step` 一夜的输出。
public struct AcuteStepOutput: Sendable, Equatable {
    public let verdict: AcuteVerdict
    /// 当夜追加的标签。在骨架 R-8-2（R3 不标回带夜）与 R-8-4（R1 判定夜的临时 EXOGENOUS 由 Task 14 按 verdict 加）
    /// 之下，本引擎在所有分支都返回空集；字段保留以维持契约与调用方的并集合并路径。
    /// 调用方检测 R3 撤销要看 `relabelDays.values.contains(.transientImmune)`，不能看这里。
    public let addedLabels: Set<ContextLabel>
    /// 事后改标：dayIndex → 标签。R1 确认给 dayIndex−1 打 .exogenous；
    /// R3 给 clusterStartDay..<dayIndex（不含当夜）打 .transientImmune，同键时 R3 覆盖 R1
    /// （R-8-9 让簇内的夜不再退回 R1，同键场景已不可达，覆盖语义保留为防御性约定）。
    /// 调用方按键升序并入 EngineSnapshot.relabels；R3 撤销的信号 = 值里含 .transientImmune。
    public let relabelDays: [Int: ContextLabel]
    /// R0：确认层阈值 h 的倍数，1.0 或 1.5。
    public let thresholdMultiplier: Double
    /// R0：当夜是否允许单独触发。带 TRAVEL / TRAINING / LATE / WEEKEND 时 false。
    public let allowsStandaloneTrigger: Bool
    /// R2 候选当夜为黄。
    public let isYellow: Bool

    /// 公开 memberwise 初始化器（契约修订 2）：Task 14 在急性层未激活期构造空输出需要。
    public init(
        verdict: AcuteVerdict,
        addedLabels: Set<ContextLabel>,
        relabelDays: [Int: ContextLabel],
        thresholdMultiplier: Double,
        allowsStandaloneTrigger: Bool,
        isYellow: Bool
    ) {
        self.verdict = verdict
        self.addedLabels = addedLabels
        self.relabelDays = relabelDays
        self.thresholdMultiplier = thresholdMultiplier
        self.allowsStandaloneTrigger = allowsStandaloneTrigger
        self.isYellow = isYellow
    }
}
