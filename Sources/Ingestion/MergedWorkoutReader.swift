import Foundation
import HealthKitSource
import Storage
import VitalsCore

/// 规格 8.2 动作 D（「今天别上强度」的采纳判定）的锻炼来源（阶段 4 收口）：WHOOP 锻炼读库（日常结算与首次回填按 `updated_at`
/// 幂等落的原始观测，`VitalsStore.whoopWorkouts`），Apple 锻炼经 HealthKit 现查（`HealthKitSource.appleWorkouts`，只收 Apple Watch
/// 来源——WHOOP 写进 Health 的那一份不收），按 `WorkoutDeduplicator` 去重合并（规格 4.2：重叠 ≥ 50% 且起始差 ≤ 10 分钟算同一次，
/// Apple 的区间进 `zoneDurations`，WHOOP 的 strain 与区间另存）。
///
/// 口径：与 `[from, to)` 重叠的锻炼（与 HealthKit 的样本谓词同一口径）。WHOOP 锻炼在库里按开始时刻存，查询往前放宽
/// `whoopLookback` 再按「结束 > from」筛。HealthKit 读不到（锁屏、来源缓存未就绪）原样抛出——只剩 WHOOP 一边时判 D 会把
/// 「Apple 有区间」的那次当成没有，由调用方决定等还是回退。
public struct MergedWorkoutReader: Sendable {
    /// 与 `[from, to)` 重叠的 WHOOP 锻炼最早可以在 `from` 之前多久开始。
    /// 裁定值，规格未给：WHOOP 的一次锻炼不会连续记一整天；超过 24 h 的记录只可能是忘了结束，截掉它的重叠部分无碍判定。（2026-09-24）
    public static let whoopLookback: TimeInterval = 24 * 3_600

    private let store: VitalsStore
    private let appleWorkouts: @Sendable (Date, Date) async throws -> [WorkoutRecord]

    /// 生产装配：Apple 锻炼经 `HealthKitSource.appleWorkouts(from:to:)`。
    public init(store: VitalsStore, health: HealthKitSource) {
        self.init(store: store) { try await health.appleWorkouts(from: $0, to: $1) }
    }

    /// `appleWorkouts`：`[from, to)` 内（重叠）的 Apple Watch 锻炼；测试注入。
    public init(store: VitalsStore, appleWorkouts: @escaping @Sendable (Date, Date) async throws -> [WorkoutRecord]) {
        self.store = store
        self.appleWorkouts = appleWorkouts
    }

    /// 与 `[from, to)` 重叠的锻炼，去重合并后按开始时刻升序。读库或 HealthKit 失败原样抛出。
    public func workouts(from: Date, to: Date) async throws -> [MergedWorkout] {
        let whoop = try await store.whoopWorkouts(from: from.addingTimeInterval(-Self.whoopLookback), to: to)
            .filter { $0.end > from }
        let apple = try await appleWorkouts(from, to)
        return WorkoutDeduplicator.merge(apple: apple, whoopWorkouts: whoop)
    }
}
