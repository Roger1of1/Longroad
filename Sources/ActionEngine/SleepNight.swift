import Foundation
import VitalsCore

/// 一个周期的主睡眠（`MainSleepIndex.mainSleep(for:recovery:)` 配出的那一夜，由 Task 16 组装）。
/// 入睡时刻偏离（B 的来源）、X（中点与 TST）、C 的来源与 M（`sleepNeeded − totalSleepTime`）都从这里读。
public struct SleepNight: Sendable, Equatable, Codable {
    /// 入睡时刻（`SleepRecord.start`）。
    public let onset: Date
    /// 醒来时刻（`SleepRecord.end`）。
    public let end: Date
    /// 这一夜自己的时区偏移（秒，东正）。TRAVEL 期间就是目的地的偏移。
    public let timezoneOffset: TimeInterval
    /// WHOOP 总睡眠时长（秒）；未打分为 nil。
    public let totalSleepTime: TimeInterval?
    /// WHOOP 个体化睡眠需求（秒，`sleep_needed`）；未打分为 nil。
    public let sleepNeeded: TimeInterval?

    public init(
        onset: Date, end: Date, timezoneOffset: TimeInterval, totalSleepTime: TimeInterval?, sleepNeeded: TimeInterval?
    ) {
        self.onset = onset
        self.end = end
        self.timezoneOffset = timezoneOffset
        self.totalSleepTime = totalSleepTime
        self.sleepNeeded = sleepNeeded
    }

    /// 入睡的当地钟点分钟 [0, 1440)，按本记录自己的偏移（TRAVEL 时即目的地钟点）；秒向下取整。
    /// 与 `CovariateBuilder.medianSleepOnsetSecondsOfDay` 同一换算（`Calendar.localSecondsOfDay`）。
    public var localOnsetMinute: Int {
        Self.localMinute(onset, offset: timezoneOffset)
    }

    /// 睡眠中点 start + (end − start) / 2 的当地钟点分钟 [0, 1440)，同上按本记录自己的偏移。
    public var localMidpointMinute: Int {
        Self.localMinute(onset.addingTimeInterval(end.timeIntervalSince(onset) / 2), offset: timezoneOffset)
    }

    private static func localMinute(_ date: Date, offset: TimeInterval) -> Int {
        let seconds = Calendar.localSecondsOfDay(date, offset: offset)
        return Int((seconds / ActionConstants.secondsPerMinute).rounded(.down)) % ActionConstants.minutesPerDay
    }
}
