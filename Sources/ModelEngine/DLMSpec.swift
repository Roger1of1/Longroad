import Foundation

/// 一个特征的 DLM 结构与超参数（规格 5.1）。常量由 Task 4 的 `FeatureModelSpecs` 从 `EngineParameters.FeatureModel` 装配。
public struct DLMSpec: Sendable, Equatable, Codable {
    /// 状态块，按状态向量顺序。第一块必须是 `.level` 或 `.trend`，其第一个分量即"水平"。
    public let blocks: [StateBlock]
    /// 观测方差折扣 δ_v（规格 5.1：0.98）。
    public let varianceDiscount: Double
    /// 稳健更新的 Student-t 自由度 ν（规格 5.1：≈4）。`.infinity` 退化为高斯更新。
    public let robustDF: Double
    /// 标准化残差裁剪（规格 5.1：±3）。`.infinity` 不裁剪。
    public let residualClip: Double

    /// 状态维数 = 各块维数之和。R-3-5：只读计算属性，不参与编解码，因此不可能与 blocks 不一致。
    public var stateDimension: Int {
        blocks.reduce(0) { $0 + $1.dimension }
    }

    /// R-3-5 采纳的公开初始化器。结构性错误（空块、首块不是水平、折扣越界）按 R-3-7 用 precondition 暴露。
    public init(blocks: [StateBlock], varianceDiscount: Double, robustDF: Double, residualClip: Double) {
        guard let first = blocks.first else {
            preconditionFailure("DLMSpec 至少要有一个块")
        }
        switch first {
        case .level, .trend:
            break
        case .regression, .indicator, .fourier, .anchoredFourier:
            preconditionFailure("第一块必须是 level 或 trend：DLMStep.level 取它的第一个分量")
        }
        for block in blocks {
            precondition(block.discount > 0 && block.discount <= 1, "折扣因子必须在 (0, 1]")
            switch block {
            case .regression(let count, _):
                precondition(count >= 1, "回归块至少 1 维")
            case .fourier(let harmonics, let period, _):
                precondition(harmonics >= 1 && period > 0, "Fourier 块至少 1 个谐波且周期为正")
            case .anchoredFourier(let harmonics, _):
                precondition(harmonics >= 1, "Fourier 块至少 1 个谐波")
            case .level, .trend, .indicator:
                break
            }
        }
        precondition(varianceDiscount > 0 && varianceDiscount <= 1, "观测方差折扣必须在 (0, 1]")
        precondition(robustDF > 0, "ν 必须为正")
        precondition(residualClip > 0, "裁剪阈值必须为正")
        self.blocks = blocks
        self.varianceDiscount = varianceDiscount
        self.robustDF = robustDF
        self.residualClip = residualClip
    }
}
