import Foundation

/// X 表跨源行里一种判据（`CrossSourceRule`）的计数（可相加；阶段 7 Task 5）。天 = 跨源检查的日历日（行的夜锚点日连续展开）。
public struct CrossSourceCounts: Sendable, Equatable {
    // MARK: 空跑

    /// 空跑的日历日与其中推送被抑制的天、抑制段（连续被抑制的天算一段）。
    public var days = 0
    public var suppressedDays = 0
    public var suppressedSegments = 0
    /// 空跑里进入 `relearning` 的次数（个人偏移两种判据）。
    public var relearnings = 0
    /// 空跑的红色事件（7 天合并，按事件开始夜）与其中开始夜被抑制的（= 挡掉的无意义推送）。
    public var nullRedEvents = 0
    public var nullRedEventsBlocked = 0
    /// 空跑里学完的用户（个人偏移两种判据）；学完用的日历日数（从第一个日历日起）。
    public var learnedUsers = 0
    public var learningDays: [Int] = []
    /// 第一次学到的偏移、它 − 长程真值（空跑全程 D_d 的中位）、带的半宽（bpm，每人一个）；半宽取到下限的人数。
    public var learnedOffsets: [Double] = []
    public var learnedMinusLongRun: [Double] = []
    public var halfWidths: [Double] = []
    public var floorBindingUsers = 0
    /// 空跑里任一天 `unusualOffset` 的用户。
    public var unusualUsers = 0

    // MARK: 急性注入

    /// 感染簇里检出的（窗内至少一个红夜）与其中窗内红夜全落在抑制日的（检出了，但推送全被挡）。
    public var detectedInfections = 0
    public var blockedInfections = 0

    // MARK: WHOOP 阶跃（`.whoopStep`，+6 bpm）

    public var steps = 0
    /// 阶跃后 21 个日历日内（含阶跃那天起的第 0…20 天）被判抑制的用户（计划 Task 5 预注册 ≥ 80%）。
    public var stepsFlaggedWithin21Days = 0
    /// 阶跃后 112 夜的窗内被判抑制的用户与延迟（日历日，阶跃那天 = 0）。
    public var stepsFlagged = 0
    public var stepFlagDelays: [Int] = []
    /// 阶跃后 112 夜的日历日与其中被抑制的天。
    public var postStepDays = 0
    public var postStepSuppressedDays = 0
    /// 阶跃后 112 夜开始的红色事件、其中开始夜被抑制的（推送被挡），成对空跑同窗的红色事件。
    public var postStepRedEvents = 0
    public var postStepRedEventsBlocked = 0
    public var pairedNullPostStepRedEvents = 0

    public init() {}

    public static func + (lhs: CrossSourceCounts, rhs: CrossSourceCounts) -> CrossSourceCounts {
        var sum = lhs
        sum.days += rhs.days
        sum.suppressedDays += rhs.suppressedDays
        sum.suppressedSegments += rhs.suppressedSegments
        sum.relearnings += rhs.relearnings
        sum.nullRedEvents += rhs.nullRedEvents
        sum.nullRedEventsBlocked += rhs.nullRedEventsBlocked
        sum.learnedUsers += rhs.learnedUsers
        sum.learningDays += rhs.learningDays
        sum.learnedOffsets += rhs.learnedOffsets
        sum.learnedMinusLongRun += rhs.learnedMinusLongRun
        sum.halfWidths += rhs.halfWidths
        sum.floorBindingUsers += rhs.floorBindingUsers
        sum.unusualUsers += rhs.unusualUsers
        sum.detectedInfections += rhs.detectedInfections
        sum.blockedInfections += rhs.blockedInfections
        sum.steps += rhs.steps
        sum.stepsFlaggedWithin21Days += rhs.stepsFlaggedWithin21Days
        sum.stepsFlagged += rhs.stepsFlagged
        sum.stepFlagDelays += rhs.stepFlagDelays
        sum.postStepDays += rhs.postStepDays
        sum.postStepSuppressedDays += rhs.postStepSuppressedDays
        sum.postStepRedEvents += rhs.postStepRedEvents
        sum.postStepRedEventsBlocked += rhs.postStepRedEventsBlocked
        sum.pairedNullPostStepRedEvents += rhs.pairedNullPostStepRedEvents
        return sum
    }
}
