import Foundation

/// 「还在观察」的原因（阶段 7 计划 Task 9）：n 已 ≥ 60、却还不能下结论时说明为什么；n 不足时不带原因（显示「n/60」就够了）。
public enum ObservingReason: String, Sendable, Codable, CaseIterable {
    /// 完成率或应答率依赖臂（有效性门挡下，`AttritionDiagnostics.blocksConclusion`，裁定 R-P7-10）。
    case attrition
    /// 近 4 周的估计与全程反号或不到一半（规格 9.3 非平稳）：方向性结论（有帮助 / 可能反效果）先不下（裁定 R-P7-B7）。
    case decaying
    /// 回归里有单元的日历日 < 56（`ExperimentConstants.Analysis.minimumClaimDays`，裁定 R4-9-1）。
    case notEnoughDays
}
