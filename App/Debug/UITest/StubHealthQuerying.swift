#if DEBUG
import Foundation
import HealthKitSource
import VitalsCore

/// UI 测试的 HealthKit 查询（裁定 R-P6-17）：九个方法都返回空或 nil——来源缓存刷得上（没有来源），场景与结算按「没有 Apple 数据」走。
struct StubHealthQuerying: HealthQuerying {
    func sources(forQuantity quantity: HealthQuantity) async throws -> [SourceDescriptor] { [] }

    func sum(quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]) async throws -> Double? { nil }

    func latestSample(quantity: HealthQuantity, on day: Date, allowedSources: [SourceDescriptor]) async throws -> Double? { nil }

    func workouts(from: Date, to: Date, allowedSources: [SourceDescriptor]) async throws -> [WorkoutRecord] { [] }

    func average(quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]) async throws -> Double? { nil }

    func latestSampleEnd(category: HealthCategory, allowedSources: [SourceDescriptor]) async throws -> Date? { nil }

    func samples(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> [(date: Date, value: Double)] { [] }

    func bucketStatistics(
        quantity: HealthQuantity, from: Date, to: Date, bucketLength: TimeInterval, allowedSources: [SourceDescriptor]
    ) async throws -> [Date: Double] { [:] }

    func menstrualFlowDays(from: Date, to: Date) async throws -> [Date] { [] }
}
#endif
