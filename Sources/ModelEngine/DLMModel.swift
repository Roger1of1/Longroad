import Foundation

/// 一个特征的 DLM 在一次运行里不变的派生量：演化矩阵 G、回归块下标、折扣因子。
///
/// 全部是 `DLMSpec` 的纯函数（同一 spec 建两次逐位相同），所以按 spec 建一次、跨天复用与每步现算结果逐位相同。
/// `EngineRunner` 每次运行按档案给 11 个键各建一份（`EngineRunContext`），不再每天每步重建 G（含 Fourier 块的 cos/sin）
/// 与折扣因子数组；公开的 `DiscountDLM.step(_:spec:…)` / `FeatureFilter.step(_:key:spec:…)` 每次调用现建一份，行为不变。
struct DLMModel: Sendable {
    let spec: DLMSpec
    /// 状态维数（`spec.stateDimension`）。
    let dimension: Int
    /// G = blockdiag(各块的演化块)。
    let evolution: Matrix
    /// 回归块在状态向量里的下标（可能为空）。
    let regressionIndices: [Int]
    /// 其余分量（水平、斜率、指示、Fourier）的下标，升序。`.regressionOnly` 的跨块协方差按它逐行更新（R4-5-2）。
    let nonRegressionIndices: [Int]
    /// 每个状态分量的折扣因子 1/√δ（所在块的 δ）。硬件更换期的过程噪声倍数不改它：倍数只加在先验的水平那一格上（R4-4-1，
    /// 见 `DiscountDLM.discountedPrior`），所以平日与更换期共用这一份。
    let discountFactors: [Double]

    init(spec: DLMSpec) {
        self.spec = spec
        dimension = spec.stateDimension
        evolution = DiscountDLM.evolutionMatrix(spec: spec)
        regressionIndices = DiscountDLM.regressionIndices(spec: spec)
        let regression = Set(regressionIndices)
        nonRegressionIndices = (0..<dimension).filter { !regression.contains($0) }
        discountFactors = DiscountDLM.discountFactors(spec: spec)
    }
}
