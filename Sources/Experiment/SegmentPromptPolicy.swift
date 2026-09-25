import Foundation

/// 走动段开始时是否提示一键自评（阶段 7 计划 Task 8，裁定 R-P7-9、R-P7-10；审计第 6 项、缺陷 2）。
///
/// 旧口径只有会话结束那一次自评进单元：停在哪一段发生在随机化之后、且很可能依赖臂（25 对 50 分钟的读段），只分析有评分的单元等于
/// 在碰撞因子上条件化。新口径在每个走动段开始（= 读段 k 的计划终点、「起身走走」通知的时刻）按固定概率 π 提示，提示流与臂流独立
///（`ArmRandomizer.promptUniform`），所以「是否被提示」在设计上与臂、与状态都无关；主结局只用被提示且在窗内应答的单元。
/// 剩下的选择只有「读没读到走动段开始」（完成）与「提示后应不应答」，由 `AttritionDiagnostics` 的有效性门挡。
///
/// 纯函数：同一 (种子, 会话, 读段, π) 跨进程、跨版本恒同一结果。
public enum SegmentPromptPolicy {

    /// 读段 `readingIndex` 的提示决定：prompted ⇔ u < π，u = `ArmRandomizer.promptUniform`。π = 1 恒提示，π = 0 恒不提示。
    /// `probability` 缺省为 `ExperimentConstants.Prompt.probability`；只有两处传别的值：自评在设置里关掉时计划器传 0（裁定 R-P7-B2），
    /// 以及测试（π = 0.5 的比例）。应在 [0, 1]（违反是调用方编程错误）。
    public static func decide(
        sessionID: UUID, readingIndex: Int, walkStart: Date, seed: UInt64,
        probability: Double = ExperimentConstants.Prompt.probability
    ) -> PromptDecision {
        precondition(probability >= 0 && probability <= 1, "提示概率必须在 [0, 1]")
        let u = ArmRandomizer.promptUniform(seed: seed, sessionID: sessionID, readingIndex: readingIndex)
        return PromptDecision(
            unitID: "\(sessionID.uuidString)#\(readingIndex)",
            walkStart: walkStart,
            probability: probability,
            prompted: u < probability
        )
    }

    /// 一次自评是不是对这次提示的应答：单元被抽中提示、来源是 `.segmentPrompt`（走动段的一键自评入口），且时刻在
    /// [走动段开始, 走动段开始 + `responseWindow`] 内（两端含）。会话结束弹层的自评（`.sessionEnd`）即使恰在走动段里给出也不算——
    /// 结束弹层是因为用户选择停下才出现的，正是审计指出的碰撞因子（裁定 R-P7-B3）；它与窗外的自评只进敏感性分析。
    public static func isResponse(decision: PromptDecision?, source: RatingSource, at: Date) -> Bool {
        guard let decision, decision.prompted, source == .segmentPrompt else { return false }
        return at >= decision.walkStart && at <= decision.walkStart.addingTimeInterval(ExperimentConstants.Prompt.responseWindow)
    }
}
