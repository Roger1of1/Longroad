import Foundation

/// 一个生理日：一个 WHOOP 周期，加上它自己的白天窗口与清晨的 recovery。
///
/// 规格 4.3：所有"一天"以 `cycle_id` 为键，不用日历日。周期从主睡眠入睡开始，
/// recovery 由周期首那一觉算出，白天紧随其后 —— "今晨的状态"与"今天的行为"
/// 属于同一个周期；"昨天的行为"是上一个周期的白天。
public struct PhysiologicalDay: Sendable, Equatable {
    public let cycleID: CycleID
    /// 本周期自己的白天：主睡眠 end 到 cycle.end。Apple 行为项在这里聚合。
    public let daytimeWindow: Range<Date>
    /// 由本周期首那一觉算出的 recovery（清晨那份）。WHOOP 尚未产出时为 nil。
    public let morningRecovery: RecoveryRecord?
    public let timezoneOffset: TimeInterval

    public init(
        cycleID: CycleID, daytimeWindow: Range<Date>,
        morningRecovery: RecoveryRecord?, timezoneOffset: TimeInterval
    ) {
        self.cycleID = cycleID
        self.daytimeWindow = daytimeWindow
        self.morningRecovery = morningRecovery
        self.timezoneOffset = timezoneOffset
    }
}
