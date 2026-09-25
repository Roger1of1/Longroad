import Foundation

/// 一次 Apple 锻炼属于哪一类活动（阶段 7 Task 4；`WorkoutRecord.activityKind`）。
///
/// 由 HealthKit 的 `HKWorkoutActivityType` 查表得出（`HealthKitSource` 的 `WorkoutActivityKindTable`，表是常量、穷举有测试），
/// 本包不 import HealthKit，只放分类本身。用途（都不在本任务里消费）：身体年龄的非步数活动折步当量（T7：骑行、游泳这类不产生步数的
/// 锻炼按 METs 折算，走跑徒步已经计在步数里，不再折）、轮椅用户的活动量（T7）、心肺通道挑样本（T18）。
///
/// rawValue 进 `WorkoutRecord` 的 JSON，只加不改。
public enum WorkoutActivityKind: String, Sendable, Codable, CaseIterable {
    /// 产生步数的走跑类：步行、跑步、徒步、爬楼。步数已在 `AppleDailyRecord.steps` 里。
    case ambulatory
    /// 不产生（或很少产生）步数的耐力类：骑行、手摇车、游泳、划船、椭圆机、越野与高山滑雪。
    case nonAmbulatory
    /// 轮椅走速 / 跑速（HealthKit 的 wheelchairWalkPace / wheelchairRunPace）。
    case wheelchair
    /// 低强度：瑜伽、拉伸。
    case lowIntensity
    /// 表里没有的其余类型（含 HealthKit 以后新加的）。
    case other
}
