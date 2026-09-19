import Foundation
import VitalsCore

public enum HealthSourceError: Error, Sendable, Equatable {
    /// 还没调用 `refreshSourceCache()` 就查询。
    case sourceCacheNotReady
    case authorizationDenied
    case unsupportedPlatform
}

/// HealthKit 查询的抽象，便于在 macOS 上测试过滤逻辑。
public protocol HealthQuerying: Sendable {
    func sources(forQuantity quantity: HealthQuantity) async throws -> [SourceDescriptor]

    /// 按本地日历日求和，只统计 `allowedSources` 里的样本。
    func dailySums(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> [Date: Double]

    /// 某日最后一条样本的值。
    func latestSample(
        quantity: HealthQuantity, on day: Date, allowedSources: [SourceDescriptor]
    ) async throws -> Double?

    func workouts(
        from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> [WorkoutRecord]

    /// 把 `[from, to)` 从 `from` 起切成长 `bucketLength` 的等长桶，返回其中**至少含一条**
    /// `allowedSources` 样本的桶数。空桶不计。
    ///
    /// 规格 4.4 / 4.5 与阶段 2 计划 R-16-1 的佩戴时长代理：白天心率按 5 分钟桶聚合，
    /// 桶数 × 5 分钟 ≈ 佩戴时长；不数样本条数（Series 12 每 5 秒一条，条数随采样率与
    /// 锻炼时段的系列样本而变）。只对离散量（心率）有意义。
    func occupiedBucketCount(
        quantity: HealthQuantity, from: Date, to: Date, bucketLength: TimeInterval,
        allowedSources: [SourceDescriptor]
    ) async throws -> Int

    /// `[from, to)` 内 `allowedSources` 样本的算术平均；没有样本时 nil。
    ///
    /// 只对离散量（步速、VO2 max、心率）有意义。对累计量（步数、站立时长）HealthKit
    /// 会抛 NSException，调用方不得用它求累计量的均值。
    func average(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> Double?
}
