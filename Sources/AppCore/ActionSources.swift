import Foundation
import HealthKitSource
import Ingestion
import VitalsCore

/// `ActionService` 在库之外要读的量（阶段 4b Task 16）：引擎快照的首个打分日与事后改标、跨源一致性、HealthKit 与 WHOOP 锻炼、
/// VO2 max 样本、一段时间的步数。生产由 `live(engine:health:workouts:)` 装配（`ActionWiring`），测试注入假的——`HealthKitSource`
/// 与 `EngineService` 是具体 actor，采纳与周候选里「读不到」的分支要能在测试里造出来。
///
/// 约定：HealthKit 读不到（锁屏、来源缓存未就绪、未授权）一律**抛出**，「没有」给空数组或 nil——调用方靠这一点把「读不到」与
/// 「没有锻炼」分开（`AdoptionJudge.easyDay` 的 nil ≠ []，阶段 4b 计划 Task 15 实现注）。
public struct ActionSources: Sendable {
    /// `EngineService.firstScoredDayIndex()`：冷启动的钟与校准的起点。
    public let firstScoredDayIndex: @Sendable () async -> Int?
    /// `EngineService.currentRelabels()`：历史标签的事后改标（R1 EXOGENOUS、R3 TRANSIENT_IMMUNE），键为绝对行下标。
    public let relabels: @Sendable () async -> [Int: ContextLabel]
    /// 跨源静息心率的偏移变了、RHR 推送被抑制（`EngineService.latestCrossSourceStatus()?.suppressesRHRAlerts`——阶段 7 Task 5 起只有
    /// `shifted` 为真，语义同旧的 `isInconsistent`；读不到按一致）：只记进决定（裁定 R-A15）。
    public let deviceInconsistent: @Sendable () async -> Bool
    /// 与 `[from, to)` 重叠的原始锻炼记录，Apple 与 WHOOP 两个来源都给、不合并（`MergedWorkoutReader.records`）。
    public let workoutRecords: @Sendable (Date, Date) async throws -> [WorkoutRecord]
    /// `[from, to)` 内 Apple Watch 的 VO2 max 估计（`HealthKitSource.vo2MaxSamples`；合格口径由调用方套 `AgeInputsBuilder.qualifiedVO2Samples`）。
    public let vo2MaxSamples: @Sendable (Date, Date) async throws -> [(date: Date, value: Double)]
    /// `[from, to)` 的步数合计（Apple Watch + iPhone，HealthKit 去重）；区间内没有任何步数样本为 nil。
    public let steps: @Sendable (Date, Date) async throws -> Double?

    public init(
        firstScoredDayIndex: @escaping @Sendable () async -> Int?,
        relabels: @escaping @Sendable () async -> [Int: ContextLabel],
        deviceInconsistent: @escaping @Sendable () async -> Bool,
        workoutRecords: @escaping @Sendable (Date, Date) async throws -> [WorkoutRecord],
        vo2MaxSamples: @escaping @Sendable (Date, Date) async throws -> [(date: Date, value: Double)],
        steps: @escaping @Sendable (Date, Date) async throws -> Double?
    ) {
        self.firstScoredDayIndex = firstScoredDayIndex
        self.relabels = relabels
        self.deviceInconsistent = deviceInconsistent
        self.workoutRecords = workoutRecords
        self.vo2MaxSamples = vo2MaxSamples
        self.steps = steps
    }

    /// 生产装配。步数经 `HealthKitSource.intradayBuckets` 以整段为一个桶取（一条统计查询），桶里没有样本为 nil。
    public static func live(engine: EngineService, health: HealthKitSource, workouts: MergedWorkoutReader) -> ActionSources {
        ActionSources(
            firstScoredDayIndex: { await engine.firstScoredDayIndex() },
            relabels: { await engine.currentRelabels() },
            deviceInconsistent: { await engine.latestCrossSourceStatus()?.suppressesRHRAlerts ?? false },
            workoutRecords: { try await workouts.records(from: $0, to: $1) },
            vo2MaxSamples: { try await health.vo2MaxSamples(from: $0, to: $1) },
            steps: { from, to in
                let length = to.timeIntervalSince(from)
                guard length > 0 else { return nil }
                let values = try await health.intradayBuckets(from: from, to: to, bucketLength: length).compactMap(\.steps)
                return values.isEmpty ? nil : values.reduce(0, +)
            }
        )
    }
}
