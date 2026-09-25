import Foundation

/// 所需单元估算的目标（阶段 7 计划 Task 9）。
public enum ForecastGoal: Sendable, Equatable, Codable {
    /// 真效应为 0 时，置信序列整个落进 (−0.5, +0.5)（「大概没差别」，`ExperimentConstants.Equivalence.margin`）。
    case equivalence
    /// 真效应为 `effect`（分，> 0）时，置信序列下界 > 0（「看起来有帮助」；反方向对称）。
    case detect(effect: Double)
}
