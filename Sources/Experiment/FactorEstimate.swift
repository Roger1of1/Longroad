import Foundation

/// 一个处理系数的估计（规格 9.3）：中心化回归的 β̂、按日聚合 Newey–West 的 SE、任意时刻有效的置信序列与固定 n 的 95% 区间。
///
/// - `n`：该处理列非 0 的行数（单元或日），也是置信序列乘数 m(n) 的 n。
/// - `csLower / csUpper` = β̂ ∓ m(n) · SE（`ConfidenceSequence`）：三态与方向只看它们。
/// - `fixedNLower / fixedNUpper` = β̂ ∓ 1.96 · SE：只供方法页对照（重复看时不控制 α，不许驱动任何判定）。
/// 全部数值有限（分析不出 NaN / ∞；算不出时整条估计缺席，不是填占位值）。
public struct FactorEstimate: Sendable, Equatable, Codable {
    /// 因子；nil = 两因子的交互。
    public let factor: ExperimentFactor?
    public let n: Int
    public let estimate: Double
    public let standardError: Double
    public let csLower: Double
    public let csUpper: Double
    public let fixedNLower: Double
    public let fixedNUpper: Double

    public init(
        factor: ExperimentFactor?,
        n: Int,
        estimate: Double,
        standardError: Double,
        csLower: Double,
        csUpper: Double,
        fixedNLower: Double,
        fixedNUpper: Double
    ) {
        self.factor = factor
        self.n = n
        self.estimate = estimate
        self.standardError = standardError
        self.csLower = csLower
        self.csUpper = csUpper
        self.fixedNLower = fixedNLower
        self.fixedNUpper = fixedNUpper
    }
}
