import Foundation
import HealthKitSource
import VitalsCore

/// `HealthSummarising` 的生产实现：把编排器要的白天聚合映射到 `HealthKitSource`。
///
/// 承接清单第一节第 3 条：阶段 1 这个协议只有测试替身实现，生产侧无路可走。
/// 「读不到」在这里原样抛出（`HealthSourceError` 或 HealthKit 的错误），由编排器落
/// `degraded` 事件；不在这里压成 0 或 nil。
public struct HealthKitSummaryAdapter: HealthSummarising {
    let source: HealthKitSource
    private let now: @Sendable () -> Date

    /// - `now`：给 `AppleDailyRecord.fetchedAt` 盖章的时钟。库代码不读系统时钟，
    ///   与 `SettlementCoordinator` 一样由 app 侧注入（生产传 `{ Date.now }`，测试传固定值）。
    public init(source: HealthKitSource, now: @escaping @Sendable () -> Date) {
        self.source = source
        self.now = now
    }

    public func appleDaily(for cycleID: CycleID, window: Range<Date>) async throws -> AppleDailyRecord {
        try await source.appleDaily(for: cycleID, window: window, fetchedAt: now())
    }

    public func vo2MaxSamples(from: Date, to: Date) async throws -> [(date: Date, value: Double)] {
        try await source.vo2MaxSamples(from: from, to: to)
    }

    public func earliestAuthorizedDate() async throws -> Date? {
        try await source.earliestAuthorizedDate()
    }

    public func systolicBloodPressureSamples(from: Date, to: Date) async throws -> [(date: Date, value: Double)] {
        try await source.systolicBloodPressureSamples(from: from, to: to)
    }

    public func hypertensionEventDates(from: Date, to: Date) async throws -> [Date] {
        try await source.hypertensionEventDates(from: from, to: to)
    }
}
