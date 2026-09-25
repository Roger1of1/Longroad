import Foundation

/// 一个因子的有效性门（阶段 7 计划 Task 8，裁定 R-P7-10）：提示消除了「只在停下的那一段有结局」，剩下的选择只有两处——
/// 读没读到走动段开始（完成，随机化之后发生，可能依赖读段 25 对 50 分钟），与被提示后应不应答。按该因子的臂分开数：
///
/// - 完成率 = 读到走动段开始（`ExperimentUnit.readingCompleted`）/ 开始了的读段；
/// - 应答率 = 窗内应答（`ExperimentUnit.answeredPrompt`）/ 被提示的单元（`ExperimentUnit.wasPrompted`）。
///
/// 数的单元（裁定 R-P7-B4）：该因子在实验里（处理列非 0：p ∈ (0, 1) 且水平已知；走动因子不含 k = 0）、有提示决定（后面有发通知的
/// 走动段）、除「过短」外合格（已结束、未被兜底截断、当日无排除标签、非急性候选日——过短本身就是没读完）、读段开始了（有效分钟 > 0）。
///
/// `blocksConclusion` ⇔ 完成率或应答率的按臂之差「置信序列不含 0 且 |差| > 0.10」（`ArmProportions.differs`）：挡下时该因子的自评
/// 三态停在「还在观察」并带原因（Task 9）。心率与远端结局只报方向，不受门影响。
public struct AttritionDiagnostics: Sendable, Equatable, Codable {
    public let factor: ExperimentFactor
    public let completionByArm: ArmProportions
    public let responseByArm: ArmProportions
    public let completionDifferenceCS: ClosedRange<Double>
    public let responseDifferenceCS: ClosedRange<Double>
    public let blocksConclusion: Bool

    public init(factor: ExperimentFactor, completionByArm: ArmProportions, responseByArm: ArmProportions) {
        self.factor = factor
        self.completionByArm = completionByArm
        self.responseByArm = responseByArm
        self.completionDifferenceCS = completionByArm.differenceConfidenceSequence
        self.responseDifferenceCS = responseByArm.differenceConfidenceSequence
        self.blocksConclusion = completionByArm.differs || responseByArm.differs
    }
}
