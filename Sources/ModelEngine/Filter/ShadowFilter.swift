import Foundation

/// δ_level 重选的一个影子滤波器（阶段 4 Task 5，ModelEngine 2.6.0；规格 5.1 / 14）。
///
/// 从第 0 天起与主滤波器同一天、同一顺序、同一输入步进（改标后的行、协变量、CUSUM 冻结信号、lnRMSSD 第 15 夜替换、
/// 硬件更换倒计时），只有该键 `.level` 块的折扣换成 `levelDiscount`。选定日若选中它，整份 `state` 换进主滤波器——
/// 于是该键的状态与「从第 0 天起就用这个 δ」逐位相同，不需要事后回放（DLM 水平冻结依赖当天的 CUSUM，事后拿不到）。
public struct ShadowFilter: Sendable, Equatable, Codable {
    /// 该影子 `.level` 块的折扣（网格 `EngineParameters.FeatureModel.levelDiscountGridValues` 里除 0.97 以外的一个）。
    public let levelDiscount: Double
    /// 与主滤波器同构的全部状态（DLM 与三个计数）。
    public var state: FeatureFilterState
    /// 燃烧期后贡献步的一步预测对数密度之和 Σ ln p(y_t | D_{t−1})（Student-t，原始残差，`DLMStep.logPredictiveDensity`）。
    public var logLikelihood: Double
    /// `logPredictiveDensity != nil` 的步数（含燃烧期）。
    public var contributingSteps: Int

    public init(levelDiscount: Double, state: FeatureFilterState, logLikelihood: Double = 0, contributingSteps: Int = 0) {
        self.levelDiscount = levelDiscount
        self.state = state
        self.logLikelihood = logLikelihood
        self.contributingSteps = contributingSteps
    }

    /// 计入一步：`logPredictiveDensity` 为 nil（缺失、TRAVEL、协变量缺失的 `.none`）不算贡献步；
    /// 前 `reselectionBurnInSteps` 个贡献步只计数、不进 ℓ（先验主导，δ 之间的差来自先验而不是动态）。
    mutating func record(_ logPredictiveDensity: Double?) {
        Self.accumulate(logPredictiveDensity, logLikelihood: &logLikelihood, contributingSteps: &contributingSteps)
    }

    /// 主滤波器与影子同一口径的累计（`DiscountSelectionState.recordMain` 也用它）。
    static func accumulate(_ logPredictiveDensity: Double?, logLikelihood: inout Double, contributingSteps: inout Int) {
        guard let logPredictiveDensity else { return }
        if contributingSteps >= EngineParameters.FeatureModel.reselectionBurnInSteps {
            logLikelihood += logPredictiveDensity
        }
        contributingSteps += 1
    }
}
