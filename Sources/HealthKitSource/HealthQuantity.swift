import Foundation

/// 我们关心的 HealthKit 数量类型。
public enum HealthQuantity: String, Sendable, CaseIterable {
    case stepCount
    case appleStandTime
    case walkingSpeed
    case vo2Max
    case restingHeartRate
    /// 白天心率。阶段 2 只用它「有样本的 5 分钟桶数」做佩戴时长代理（规格 4.4 / 4.5、R-16-1），
    /// 不用它的数值。阶段 7 Task 4 起同一张桶表还给出零步心率（`ZeroStepHeartRate`，只落库）。
    case heartRate
    /// 步行平均心率（阶段 7 Task 4，审计第 12 项；只落库，T18 的心肺通道才消费）。
    case walkingHeartRateAverage
    /// 一分钟心率恢复（阶段 7 Task 4，审计第 12 项；只落库，T18 才消费）。
    case heartRateRecoveryOneMinute
    /// 轮椅推动次数（阶段 7 Task 4，裁定 R-P7-33；只落库，T7 才消费）。
    case pushCount

    /// 阶段 7 Task 4 的新读项：只落库（`AppleDailyRecord` 的补充字段），不进任何引擎。
    ///
    /// 它们的来源枚举或查询出错（未授权、还没弹过授权页、查询失败）只让自己的字段为 nil，不让来源缓存刷新或整条日聚合失败——
    /// 原有的量与结算不能因为新读项倒退（裁定 R-P7-G3）。锁屏（`HealthSourceError.protectedDataUnavailable`）照常抛：
    /// 那是整次读取都该稍后再来。
    public var isSupplementary: Bool {
        switch self {
        case .stepCount, .appleStandTime, .walkingSpeed, .vo2Max, .restingHeartRate, .heartRate: false
        case .walkingHeartRateAverage, .heartRateRecoveryOneMinute, .pushCount: true
        }
    }
}
