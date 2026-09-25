import Foundation

/// 我们关心的 HealthKit 数量类型。
public enum HealthQuantity: String, Sendable, CaseIterable {
    case stepCount
    case appleStandTime
    case walkingSpeed
    case vo2Max
    case restingHeartRate
    /// 白天心率。阶段 2 只用它「有样本的 5 分钟桶数」做佩戴时长代理（规格 4.4 / 4.5、R-16-1），
    /// 不用它的数值。
    case heartRate
}
