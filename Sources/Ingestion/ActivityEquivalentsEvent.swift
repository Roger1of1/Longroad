import AgeEngine
import Foundation
import VitalsCore

/// `kind == "activityEquivalents"` 的 detail（阶段 7 Task 7，裁定 R-P7-33、R-P7-A9）：结算时算好的一个白天的「活动步数」。
///
/// 微生命步数项（`DailyMicrolifeSettler.settle(activity:…)`）与动作触发 2 的表岁当量（`ActionDay.yesterdayActivity`）读**同一个数**：
/// Apple 锻炼不落库（用时经 HealthKit 现查），动作引擎逐日回看时查不回当时的锻炼，所以在结算那一刻落一条。只在它与「只看步数」不同时落
///（有折当量的锻炼，或轮椅使用者）；没有这条事件的白天，活动步数就是 `AppleDailyRecord.steps`。同一白天多次结算各落一条，读的一方取最后一条。
/// 不是新数据：锻炼与步数都还在 HealthKit，这里只是把结算用的那个派生量留痕（与 `ageWeekly` 同理）。
public struct ActivityEquivalentsEvent: Sendable, Equatable, Codable {
    public static let kind = "activityEquivalents"

    public let ageEngineVersion: String
    /// 这个白天所属的周期（`AppleDailyRecord.cycleID`，即周期 N − 1）。
    public let daytimeCycleID: CycleID
    public let windowStart: Date
    public let windowEnd: Date
    public let equivalents: ActivityEquivalents
    /// 折了当量的锻炼条数（裁进白天窗之后）。
    public let creditedWorkouts: Int

    public init(
        ageEngineVersion: String, daytimeCycleID: CycleID, windowStart: Date, windowEnd: Date,
        equivalents: ActivityEquivalents, creditedWorkouts: Int
    ) {
        self.ageEngineVersion = ageEngineVersion
        self.daytimeCycleID = daytimeCycleID
        self.windowStart = windowStart
        self.windowEnd = windowEnd
        self.equivalents = equivalents
        self.creditedWorkouts = creditedWorkouts
    }
}
