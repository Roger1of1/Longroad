import Foundation

/// 折扣 DLM 的状态块（West & Harrison 第 6 章的分块叠加形式，6.3 节分块折扣）。
///
/// 每个块自带折扣因子 δᵢ。规格 5.1：δ_level = 0.97、δ_regression = 0.995、δ_dummy = 0.99；
/// 常量本身由 Task 1 的 `EngineParameters.FeatureModel` 持有、Task 4 的 `FeatureModelSpecs` 装配，这里只定义结构。
public enum StateBlock: Sendable, Equatable, Codable {
    /// 局部水平，1 维。G = [1]，F = [1]。
    case level(discount: Double)
    /// 局部线性趋势，2 维（level, slope）。G = [[1, 1], [0, 1]]，F = [1, 0]。
    case trend(discount: Double)
    /// 回归块，count 维。G = I，F = 当日回归量。
    case regression(count: Int, discount: Double)
    /// 工作日/非工作日二值项，1 维。G = [1]，F = 当日指示值（0/1）。
    case indicator(discount: Double)
    /// Fourier 周期项（旋转形式；生产用它，`MenstrualTuning.production` = `.legacy`）：harmonics 个 2×2 旋转块，第 j 个谐波转角 ω_j = 2πj/period（W&H 8.6）。
    /// G_j = [[cos ω_j, sin ω_j], [−sin ω_j, cos ω_j]]，F = 每谐波 [1, 0]。
    /// 相位由旋转承担（等价于 dayIndex 相位占位），`DLMObservation.phase` 只透传、不参与 F 的构造——与月经锚点无关（缺陷 12）。
    /// 阶段 7 Task 12 的锚定形式（`anchoredFourier`，`MenstrualTuning.fourierForm`）两次预注册都未采纳（裁定 R-P7-M12），只给回放实验室的 V 表与测试。
    case fourier(harmonics: Int, period: Double, discount: Double)
    /// 锚定的回归 Fourier 项（阶段 7 Task 12，裁定 R-P7-20；规格 5.1「周期项」）：harmonics 个 2 维回归块，G_j = I，
    /// F_j = [cos(jφ_t), sin(jφ_t)]，φ_t = `DLMObservation.phase`（周期模型给的锚定相位角，`CycleModel.phaseAngle`）。
    /// φ_t 为 nil（相位未知、门控、男性）的夜 F_j = 0：该块不贡献预测、不被更新，只按折扣放宽（先验只折扣不学）。
    /// 状态维数、先验与折扣与旋转形式相同（同一块位置、同一 R-4-4 的 SD）。
    case anchoredFourier(harmonics: Int, discount: Double)
}

extension StateBlock {
    /// 该块占用的状态维数。
    var dimension: Int {
        switch self {
        case .level, .indicator:
            return 1
        case .trend:
            return 2
        case .regression(let count, _):
            return count
        case .fourier(let harmonics, _, _), .anchoredFourier(let harmonics, _):
            return 2 * harmonics
        }
    }

    /// 该块的折扣因子 δᵢ。
    var discount: Double {
        switch self {
        case .level(let discount), .trend(let discount), .indicator(let discount):
            return discount
        case .regression(_, let discount):
            return discount
        case .fourier(_, _, let discount), .anchoredFourier(_, let discount):
            return discount
        }
    }

    var isRegression: Bool {
        if case .regression = self { return true }
        return false
    }

    /// 状态演化矩阵 G 中属于该块的对角块。
    var evolutionBlock: Matrix {
        switch self {
        case .level, .indicator:
            return Matrix.identity(1)
        case .trend:
            return Matrix(rows: 2, cols: 2, storage: [1, 1, 0, 1])
        case .regression(let count, _):
            return Matrix.identity(count)
        case .fourier(let harmonics, let period, _):
            let rotations = stride(from: 1, through: harmonics, by: 1).map { j -> Matrix in
                let angle = 2 * Double.pi * Double(j) / period
                let c = cos(angle)
                let s = sin(angle)
                return Matrix(rows: 2, cols: 2, storage: [c, s, -s, c])
            }
            return Matrix.blockDiagonal(rotations)
        case .anchoredFourier(let harmonics, _):
            return Matrix.identity(2 * harmonics)
        }
    }

    /// 观测向量 F 中属于该块的分量，追加到 `components` 末尾（`DiscountDLM.observationVector` 逐块拼接）。
    func appendObservationComponents(for observation: DLMObservation, to components: inout [Double]) {
        switch self {
        case .level:
            components.append(1)
        case .trend:
            components.append(1)
            components.append(0)
        case .regression(let count, _):
            // R-3-7：长度不符是调用方（Task 6 FeatureFilter）的编程错误，不是数据缺失，立即暴露
            precondition(observation.regressors.count == count,
                         "回归量个数 \(observation.regressors.count) 与回归块维数 \(count) 不符")
            components.append(contentsOf: observation.regressors)
        case .indicator:
            components.append(observation.indicator)
        case .fourier(let harmonics, _, _):
            for _ in 0..<harmonics {
                components.append(1)
                components.append(0)
            }
        case .anchoredFourier(let harmonics, _):
            // R-P7-20：F_j = [cos jφ, sin jφ]；相位未知（nil）的夜 F = 0。
            for j in 1...harmonics {
                if let phase = observation.phase {
                    let angle = Double(j) * phase
                    components.append(cos(angle))
                    components.append(sin(angle))
                } else {
                    components.append(0)
                    components.append(0)
                }
            }
        }
    }
}
