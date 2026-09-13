import Foundation

/// 一个生理日：一个 WHOOP 周期，加上它的行为聚合窗口与当日清晨的 recovery。
///
/// 规格 4.3：所有"一天"以 `cycle_id` 为键，不用日历日。
/// 这保证"昨天的行为"与"今晨的状态"属于同一个生理周期。
public struct PhysiologicalDay: Sendable, Equatable {
    public let cycleID: CycleID
    /// 行为项聚合区间：周期开始 到 下一次主睡眠入睡。
    public let behaviorWindow: Range<Date>
    /// 该周期结束时产生的 recovery。尚未打分时为 nil。
    public let morningRecovery: RecoveryRecord?
    public let timezoneOffset: TimeInterval

    public init(
        cycleID: CycleID, behaviorWindow: Range<Date>,
        morningRecovery: RecoveryRecord?, timezoneOffset: TimeInterval
    ) {
        self.cycleID = cycleID
        self.behaviorWindow = behaviorWindow
        self.morningRecovery = morningRecovery
        self.timezoneOffset = timezoneOffset
    }
}
