import Foundation

/// 调节（异质性）分析的一条估计：主结局上 t_j × m 的系数（m = 1 与 m = 0 时效应之差），固定 n 的 95% 区间，标「探索」
///（阶段 4 计划 Task 9：随机化下调节变量不混淆主效应，调节是次要分析；因子 n ≥ 150 才出，永不驱动回写）。
///
/// - `moderator`：`"WEEKEND"`、`"TRAINING"`、`"LATE"`、`"lowTier"`（Care / Recover）、`"alcohol"`（导入过 WHOOP journal 才有）。
/// - `n`：t_j × m 非 0 的单元数。
public struct ModeratorEstimate: Sendable, Equatable, Codable {
    public let moderator: String
    public let factor: ExperimentFactor
    public let estimate: Double
    public let lower: Double
    public let upper: Double
    public let n: Int

    public init(moderator: String, factor: ExperimentFactor, estimate: Double, lower: Double, upper: Double, n: Int) {
        self.moderator = moderator
        self.factor = factor
        self.estimate = estimate
        self.lower = lower
        self.upper = upper
        self.n = n
    }
}
