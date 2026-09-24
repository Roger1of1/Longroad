import Foundation

/// 一个键在选定日的判定理由。
public enum DiscountChoiceReason: String, Sendable, Codable {
    /// ℓ(g*) − ℓ(0.97) ≥ 1 nat，换成 g*。
    case selected
    /// 最优的 g* 领先 0.97 不足 1 nat（或 g* 就是 0.97），保持 0.97。
    case notDecisive
    /// 燃烧期后的贡献步不足 42（或各滤波器的贡献步数不一致、ℓ 不可比），保持 0.97。
    case insufficient
}

/// 一个键在选定日的判定（`DiscountReselector.choose`），原样进 `DiscountReselection` 与 `discountReselection` 事件。
public struct DiscountChoice: Sendable, Equatable, Codable {
    /// 网格，升序（`EngineParameters.FeatureModel.levelDiscountGridValues`）。
    public let grid: [Double]
    /// 与 `grid` 逐项对应的 ℓ(g)：燃烧期后贡献步的一步预测对数密度之和。
    public let logLikelihoods: [Double]
    /// 燃烧期后的贡献步数（ℓ 的求和项数）。
    public let observations: Int
    /// 选定的 δ_level。
    public let chosen: Double
    public let reason: DiscountChoiceReason

    public init(grid: [Double], logLikelihoods: [Double], observations: Int, chosen: Double, reason: DiscountChoiceReason) {
        self.grid = grid
        self.logLikelihoods = logLikelihoods
        self.observations = observations
        self.chosen = chosen
        self.reason = reason
    }
}
