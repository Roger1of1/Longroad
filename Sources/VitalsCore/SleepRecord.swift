import Foundation

/// WHOOP API v2 `sleep` 资源的一条记录。所有时长单位为秒。
public struct SleepRecord: Sendable, Codable, Equatable {
    public let sleepID: SleepID
    public let start: Date
    public let end: Date
    /// 记录该睡眠时用户所在时区相对 UTC 的偏移，秒。
    public let timezoneOffset: TimeInterval
    public let isNap: Bool
    public let scoreState: ScoreState
    /// 总睡眠时长，不含清醒时间。
    public let totalSleepTime: TimeInterval?
    public let remTime: TimeInterval?
    public let slowWaveTime: TimeInterval?
    public let awakeTime: TimeInterval?
    public let respiratoryRate: Double?
    /// WHOOP 算出的个体化睡眠需求，含睡眠债与前日 strain 的分量。
    public let sleepNeeded: TimeInterval?
    public let updatedAt: Date

    /// 规格 5.6：慢波睡眠短于此阈值时，WHOOP 的 HRV 加权算法退化。
    public static let minimumSlowWaveForReliableHRV: TimeInterval = 30 * 60

    public init(
        sleepID: SleepID, start: Date, end: Date, timezoneOffset: TimeInterval,
        isNap: Bool, scoreState: ScoreState, totalSleepTime: TimeInterval?,
        remTime: TimeInterval?, slowWaveTime: TimeInterval?, awakeTime: TimeInterval?,
        respiratoryRate: Double?, sleepNeeded: TimeInterval?, updatedAt: Date
    ) {
        self.sleepID = sleepID
        self.start = start
        self.end = end
        self.timezoneOffset = timezoneOffset
        self.isNap = isNap
        self.scoreState = scoreState
        self.totalSleepTime = totalSleepTime
        self.remTime = remTime
        self.slowWaveTime = slowWaveTime
        self.awakeTime = awakeTime
        self.respiratoryRate = respiratoryRate
        self.sleepNeeded = sleepNeeded
        self.updatedAt = updatedAt
    }

    /// 规格 4.2：nap 单独标记，不计入 TST。
    public var countsTowardNightlyTotal: Bool { !isNap && scoreState.hasScore }

    /// 规格 5.6：SWS <30 分钟的夜，该夜 HRV 观测噪声方差 ×4。
    public var hrvNoiseMultiplier: Double {
        guard let sws = slowWaveTime else { return 4.0 }
        return sws < Self.minimumSlowWaveForReliableHRV ? 4.0 : 1.0
    }
}
