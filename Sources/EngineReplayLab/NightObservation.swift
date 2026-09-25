import Foundation

/// 一夜（及其后的白天）的合成观测值，量纲与 WHOOP / HealthKit 的原始记录一致。由 `PhysiologyModel` 确定地算出。
public struct NightObservation: Sendable, Equatable {
    /// WHOOP 记录到这一觉（否则没有这个周期）。
    public let isRecorded: Bool
    public let isRecoveryUnscored: Bool
    public let onset: Date
    public let sleepEnd: Date
    public let totalSleepMinutes: Double
    public let remMinutes: Double
    public let slowWaveMinutes: Double
    public let awakeMinutes: Double
    public let respiratoryRate: Double
    /// WHOOP `resting_heart_rate` 是整数 bpm。
    public let restingHeartRate: Double
    /// `hrv_rmssd_milli`，ms。
    public let hrvRMSSD: Double
    public let spo2: Double?
    public let skinTemp: Double?
    /// 醒来之后那个白天的 strain。
    public let strain: Double
    public let steps: Double?
    public let walkingSpeed: Double?
    public let vo2Max: Double?
    public let standHours: Double?
    public let hasNap: Bool
    /// 当夜所在时区的偏移，秒（生活计划的时区；阶段 7 的高原行跨时区时另加偏移）。周期与睡眠记录的 `timezoneOffset` 取它。
    public let timezoneOffsetSeconds: Int
}
