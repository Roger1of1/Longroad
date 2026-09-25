import Foundation

/// 一个读段在走动段开始时是否被提示一键自评（阶段 7 计划 Task 8，裁定 R-P7-9）。
///
/// - `unitID`：单元主键 `"<sessionID>#<readingIndex>"`（`ExperimentUnit.unitID`）。
/// - `walkStart`：读段 k 的计划终点 = 走动段 k 的开始 = 「起身走走」通知的时刻，也是应答窗的起点。
/// - `probability`：这次抽签用的 π（`ExperimentConstants.Prompt.probability`；自评在设置里关掉时为 0，裁定 R-P7-B2）。
/// - `prompted`：抽签结果。只看会话号、读段号与种子（`SegmentPromptPolicy`），不看臂、不看任何状态。
///
/// 决定在会话计划时一次算好、写进单元（与臂独立，提前算不改变分布），通知与 Live Activity 据它决定是否带一键自评。
/// 「被提示的单元」还要求会话在走动段开始时仍在进行（`ExperimentUnit.readingCompleted`）。
public struct PromptDecision: Sendable, Equatable, Codable {
    public let unitID: String
    public let walkStart: Date
    public let probability: Double
    public let prompted: Bool

    public init(unitID: String, walkStart: Date, probability: Double, prompted: Bool) {
        self.unitID = unitID
        self.walkStart = walkStart
        self.probability = probability
        self.prompted = prompted
    }
}
