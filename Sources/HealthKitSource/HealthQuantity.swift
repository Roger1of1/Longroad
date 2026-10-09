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
    /// 步行平均心率（阶段 7 Task 4，审计第 12 项；T18 起进心肺长期通道）。
    case walkingHeartRateAverage
    /// 一分钟心率恢复（阶段 7 Task 4，审计第 12 项；T18 起进心肺长期通道）。
    case heartRateRecoveryOneMinute
    /// 轮椅推动次数（阶段 7 Task 4，裁定 R-P7-33；T7 起身体年龄按它算活动量）。
    case pushCount

    // MARK: Apple 夜间来源（阶段 7 车道 I Task 30；只在夜间来源为 Apple Watch 时申请与读取）

    /// 心率变异性 SDNN（毫秒）。构念与 RMSSD 不同，不进 `lnRMSSD`（裁定 R-P7-I12）；RMSSD 另走 `HealthQuerying.rmssdSamples`
    ///（iOS 27 的类型，26.2 SDK 没有符号，运行时按原始标识符探测）。
    case heartRateVariabilitySDNN
    /// 睡眠呼吸率（次 / 分）。
    case respiratoryRate
    /// 血氧（HealthKit 给 0–1 的比例）。
    case oxygenSaturation
    /// 睡眠腕温（°C，绝对值；Series 8+ / Ultra / SE 3，每夜一个）。
    case appleSleepingWristTemperature
    /// 活动能量（千卡，累计量）：Apple 的白天负荷（T33b，裁定 R-P7-I24）。
    case activeEnergyBurned
    /// 体能强度（METs，离散量；watchOS 10+）：R-P7-I14 原定的负荷口径，R-P7-I24 改用活动能量后只申请、不读。
    case physicalEffort

    /// 阶段 7 Task 4 的补充读项（`AppleDailyRecord` 的补充字段）。
    ///
    /// 它们的来源枚举或查询出错（未授权、还没弹过授权页、查询失败）只让自己的字段为 nil，不让来源缓存刷新或整条日聚合失败——
    /// 原有的量与结算不能因为新读项倒退（裁定 R-P7-G3）。锁屏（`HealthSourceError.protectedDataUnavailable`）照常抛：
    /// 那是整次读取都该稍后再来。
    public var isSupplementary: Bool {
        switch self {
        case .stepCount, .appleStandTime, .walkingSpeed, .vo2Max, .restingHeartRate, .heartRate: false
        case .walkingHeartRateAverage, .heartRateRecoveryOneMinute, .pushCount: true
        case .heartRateVariabilitySDNN, .respiratoryRate, .oxygenSaturation, .appleSleepingWristTemperature,
             .activeEnergyBurned, .physicalEffort: false
        }
    }

    /// Apple 夜间来源的读项（阶段 7 车道 I Task 30）：只在夜间来源为 Apple Watch 时申请与读取（`HealthReadAudience.appleWatchNights`）。
    public var isAppleNight: Bool {
        switch self {
        case .heartRateVariabilitySDNN, .respiratoryRate, .oxygenSaturation, .appleSleepingWristTemperature,
             .activeEnergyBurned, .physicalEffort: true
        case .stepCount, .appleStandTime, .walkingSpeed, .vo2Max, .restingHeartRate, .heartRate,
             .walkingHeartRateAverage, .heartRateRecoveryOneMinute, .pushCount: false
        }
    }

    /// 来源枚举出错（锁屏除外）按没有来源、不让来源缓存刷新失败：补充量（R-P7-G3）与 Apple 夜间读项（WHOOP 用户没授权这些类型）。
    public var toleratesSourceErrors: Bool { isSupplementary || isAppleNight }
}
