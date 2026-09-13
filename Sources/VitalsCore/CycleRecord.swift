import Foundation

/// WHOOP API v2 `cycle` 资源的一条记录。
///
/// cycle 是生理周期而非日历日：醒来时开始，下一次主睡眠结束时结束。
/// 来源：https://developer.whoop.com/docs/developing/user-data/cycle/
public struct CycleRecord: Sendable, Codable, Equatable {
    public let cycleID: CycleID
    public let start: Date
    /// nil 表示用户当前正处于这个周期。
    public let end: Date?
    public let timezoneOffset: TimeInterval
    public let strain: Double?
    public let scoreState: ScoreState
    public let updatedAt: Date

    public init(
        cycleID: CycleID, start: Date, end: Date?, timezoneOffset: TimeInterval,
        strain: Double?, scoreState: ScoreState, updatedAt: Date
    ) {
        self.cycleID = cycleID
        self.start = start
        self.end = end
        self.timezoneOffset = timezoneOffset
        self.strain = strain
        self.scoreState = scoreState
        self.updatedAt = updatedAt
    }

    public var isOpen: Bool { end == nil }
}
