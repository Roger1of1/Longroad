import Foundation

/// WHOOP API v2 `cycle` 资源的一条记录。
///
/// cycle 是生理周期而非日历日：主睡眠入睡时开始，下一次主睡眠入睡时结束（规格 4.3）。
/// recovery 由周期首那一觉算出；清晨的进行中周期就是今天要结算的周期。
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
