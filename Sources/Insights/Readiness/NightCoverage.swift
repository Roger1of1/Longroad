import Foundation

/// 每夜覆盖（B1 的「数据质量」，用户需求 P0-1；`NightCoverageAssessor` 从已有记录算，不另测）。
///
/// 编码：合成编码之外只改一处——`channelsPresent` 按 `NightChannel.allCases` 的顺序写成数组（阶段 7 Task 19）。`Set` 的遍历顺序随实例的
/// 哈希种子变，合成编码下同一份报告两次编码字节不同；事件的 detail 要「同一内容编出同一串字节」（`CanonicalJSON` 的约定）。JSON 形状
/// 不变（仍是字符串数组），解码照旧接受任何顺序。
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

    private enum CodingKeys: String, CodingKey {
        case sleepDetected, recoveryScored, inBedHours, asleepHours, hrvQuality, channelsPresent, watchWearHours, watchWearAdequate
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(sleepDetected, forKey: .sleepDetected)
        try container.encode(recoveryScored, forKey: .recoveryScored)
        try container.encodeIfPresent(inBedHours, forKey: .inBedHours)
        try container.encodeIfPresent(asleepHours, forKey: .asleepHours)
        try container.encode(hrvQuality, forKey: .hrvQuality)
        try container.encode(NightChannel.allCases.filter(channelsPresent.contains), forKey: .channelsPresent)
        try container.encodeIfPresent(watchWearHours, forKey: .watchWearHours)
        try container.encode(watchWearAdequate, forKey: .watchWearAdequate)
    }
}
