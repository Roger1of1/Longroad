import Foundation

/// 一个特征的 DLM 在一次运行里不变的派生量：演化矩阵 G、回归块下标、过程噪声倍数为 1 时的折扣因子。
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
    /// 过程噪声倍数为 1 时每个状态分量的折扣因子 1/√δ（第一块同样经 `effectiveDiscount(δ, 1)`，与现算同式）。
    private let unitDiscountFactors: [Double]

    init(spec: DLMSpec) {
        self.spec = spec
        dimension = spec.stateDimension
        evolution = DiscountDLM.evolutionMatrix(spec: spec)
        regressionIndices = DiscountDLM.regressionIndices(spec: spec)
        unitDiscountFactors = DiscountDLM.discountFactors(spec: spec, processNoiseMultiplier: 1)
    }

    /// 给定过程噪声倍数的折扣因子。倍数恰为 1（平日）取预建的那份，否则（硬件更换期 ×10）现算。
    func discountFactors(processNoiseMultiplier: Double) -> [Double] {
        processNoiseMultiplier == 1
            ? unitDiscountFactors
            : DiscountDLM.discountFactors(spec: spec, processNoiseMultiplier: processNoiseMultiplier)
    }
}
