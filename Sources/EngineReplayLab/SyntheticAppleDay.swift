import Foundation

/// 一个周期的 Apple 白天窗里、`AppleDailyRecord` 还没有的字段（阶段 7 Task 2）：白天零步心率、步行平均心率、一分钟心率恢复。
/// Task 4（HealthKit 新读项，车道 G）给 `AppleDailyRecord` 加正式字段；它合入之前这些值只在实验室里（计划 Task 2「Consumes」），
/// 合入后 `RecordAssembler` 改为写进正式字段，引擎的新通道（T13、T18）才读得到。现在引擎不读它们。
public struct SyntheticAppleDay: Sendable, Equatable {
    public let zeroStepHeartRate: Double?
    public let walkingHeartRateAverage: Double?
    public let heartRateRecoveryOneMinute: Double?

    public init(zeroStepHeartRate: Double?, walkingHeartRateAverage: Double?, heartRateRecoveryOneMinute: Double?) {
        self.zeroStepHeartRate = zeroStepHeartRate
        self.walkingHeartRateAverage = walkingHeartRateAverage
        self.heartRateRecoveryOneMinute = heartRateRecoveryOneMinute
    }
}
