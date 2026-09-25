import Foundation

/// 每夜覆盖（B1 的「数据质量」，用户需求 P0-1；`NightCoverageAssessor` 从已有记录算，不另测）。
public struct NightCoverage: Sendable, Equatable, Codable {
    /// 配到主睡眠（`DayBoundary.mainSleep`）。
    public let sleepDetected: Bool
    public let recoveryScored: Bool
    /// 主睡眠 end − start，小时。
    public let inBedHours: Double?
    /// TST，小时。
    public let asleepHours: Double?
    public let hrvQuality: SignalQuality
    public let channelsPresent: Set<NightChannel>
    /// 上一白天窗的心率 5 分钟桶 × 5 / 60，小时；没有 Apple 日聚合为 nil。
    public let watchWearHours: Double?
    /// 桶 ≥ 120（规格 4.4；`InsightsConstants.Coverage.minimumHeartBuckets`）。
    public let watchWearAdequate: Bool

    public init(
        sleepDetected: Bool, recoveryScored: Bool, inBedHours: Double?, asleepHours: Double?, hrvQuality: SignalQuality,
        channelsPresent: Set<NightChannel>, watchWearHours: Double?, watchWearAdequate: Bool
    ) {
        self.sleepDetected = sleepDetected
        self.recoveryScored = recoveryScored
        self.inBedHours = inBedHours
        self.asleepHours = asleepHours
        self.hrvQuality = hrvQuality
        self.channelsPresent = channelsPresent
        self.watchWearHours = watchWearHours
        self.watchWearAdequate = watchWearAdequate
    }
}
