#if canImport(HealthKit)
import Foundation
import HealthKit
import VitalsCore

/// `HKWorkoutActivityType` → `WorkoutActivityKind` 的查表（阶段 7 Task 4；计划 Task 4「锻炼元数据」规则，裁定 R-P7-G8）。
///
/// 表是常量，不在表里的类型（含 HealthKit 以后新加的）一律 `.other`；`HealthKitNewReadsMappingTests` 按 rawValue 穷举
/// `HKWorkoutActivityType` 的取值范围核对这一条。计划原文的五类之外只多收了三项：爬楼机与爬楼（产生步数 → 走跑类，
/// 否则 T7 会把它们当非步数锻炼再折一遍步当量）、手摇车（骑行一族 → 非步数）。
public enum WorkoutActivityKindTable {
    public static let kinds: [HKWorkoutActivityType: WorkoutActivityKind] = [
        // 走跑类：步数已计在白天的步数里。
        .walking: .ambulatory,
        .running: .ambulatory,
        .hiking: .ambulatory,
        .stairClimbing: .ambulatory,
        .stairs: .ambulatory,
        // 非步数耐力类：T7 按 METs 折步当量。
        .cycling: .nonAmbulatory,
        .handCycling: .nonAmbulatory,
        .swimming: .nonAmbulatory,
        .rowing: .nonAmbulatory,
        .elliptical: .nonAmbulatory,
        .crossCountrySkiing: .nonAmbulatory,
        .downhillSkiing: .nonAmbulatory,
        // 轮椅。
        .wheelchairWalkPace: .wheelchair,
        .wheelchairRunPace: .wheelchair,
        // 低强度。
        .yoga: .lowIntensity,
        .flexibility: .lowIntensity,
    ]

    public static func kind(of type: HKWorkoutActivityType) -> WorkoutActivityKind {
        kinds[type] ?? .other
    }
}
#endif
