import Foundation

/// 单个 DLM 的全部状态 (m, C, n, S)，对应规格 11.1 `engineState` 的存储布局。
///
/// θ | D ~ T_n(m, C)：R-3-8——`covariance` 是**观测尺度**的 C（已乘 S，West & Harrison 4.6 的约定），
/// Task 12/14 直接用 `covariance[i·dim + i]` 作方差、以 `degreesOfFreedom` 为 Student-t 自由度取区间。
/// 观测方差 V 的后验为逆伽马，等价参数 (n, S)，d = n·S。
public struct DLMState: Sendable, Equatable, Codable {
    /// 后验均值 m。
    public var mean: [Double]
    /// 后验协方差 C（观测尺度），行优先扁平，dim×dim。
    public var covariance: [Double]
    /// 观测方差的自由度 n。
    public var degreesOfFreedom: Double
    /// 观测方差的点估计 S。
    public var scale: Double

    public init(prior mean: [Double], covariance: [Double], degreesOfFreedom: Double, scale: Double) {
        precondition(!mean.isEmpty, "状态至少 1 维")
        precondition(covariance.count == mean.count * mean.count, "协方差长度必须是维数的平方")
        precondition(degreesOfFreedom > 0, "自由度必须为正")
        precondition(scale > 0, "观测方差尺度必须为正")
        self.mean = mean
        self.covariance = covariance
        self.degreesOfFreedom = degreesOfFreedom
        self.scale = scale
    }
}
