import Foundation
import SwiftData

/// 第二层：每个特征的滤波器状态。
///
/// 矩阵以扁平 `[Double]` 存，因为状态维度 ≤6，不值得引入依赖。
/// `engineVersion` 让升级后能判断是否需要整段重放。
@Model
public final class EngineStateRecord {
    /// 特征键，如 "lnRMSSD"、"sleepRHR"、"steps"。
    public var featureKey: String = ""
    public var engineVersion: String = ""
    /// 后验均值 m。
    public var mean: [Double] = []
    /// 后验协方差 C，按行优先扁平化。
    public var covariance: [Double] = []
    /// 观测方差的自由度 n。
    public var degreesOfFreedom: Double = 0
    /// 观测方差的尺度 S。
    public var scale: Double = 0
    public var updatedAt: Date = Date(timeIntervalSince1970: 0)

    public init(
        featureKey: String = "", engineVersion: String = "",
        mean: [Double] = [], covariance: [Double] = [],
        degreesOfFreedom: Double = 0, scale: Double = 0,
        updatedAt: Date = Date(timeIntervalSince1970: 0)
    ) {
        self.featureKey = featureKey
        self.engineVersion = engineVersion
        self.mean = mean
        self.covariance = covariance
        self.degreesOfFreedom = degreesOfFreedom
        self.scale = scale
        self.updatedAt = updatedAt
    }
}
