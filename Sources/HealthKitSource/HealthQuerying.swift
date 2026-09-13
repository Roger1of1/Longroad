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
}
