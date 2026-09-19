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

    /// `allowedSources` 写入的某类别样本里 `endDate` 最晚的那一条的 `endDate`；没有样本时 nil。
    ///
    /// 谓词**只带来源**，不带时间窗——规格 11.4 触发 1 的两道过滤里，「endDate 在 12 小时内」由
    /// `HealthKitSource.hasRecentWhoopSleepWrite` 在拿到时刻后判，这里只负责「谁写的」。
    /// 阶段 3 Task 11：睡眠观察者回调先问它，不是 WHOOP 写的（Apple Watch 下午的小睡）或太旧（恢复备份时的批量写入）不结算。
    func latestSampleEnd(category: HealthCategory, allowedSources: [SourceDescriptor]) async throws -> Date?

    /// `[from, to)` 内 `allowedSources` 的逐条离散样本 `(startDate, value)`，按 `startDate` 升序。
    /// 只对稀疏的离散量有意义（VO2 max 一周几条）；心率这种每 5 秒一条的量不许走这里。
    func samples(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> [(date: Date, value: Double)]

    /// 把 `[from, to)` 从 `from` 起切成长 `bucketLength` 的等长桶，返回**有样本的桶**的 `桶起点 → 统计值`：
    /// 累计量（步数、站立时长）给桶内求和，离散量（心率、步速、VO2 max）给桶内均值；空桶不出现在结果里
    ///（调用方据此区分「0 步」与「没样本」，`ActivityBucket` 的 nil 语义）。只统计 `allowedSources` 的样本。
    ///
    /// 阶段 3 Task 12：`HealthKitSource.intradayBuckets` 用它拼 5 分钟桶（规格 10.4「输入」：心率桶均值 + 步数桶求和）。
    /// 与 `occupiedBucketCount` 同一条 `HKStatisticsCollectionQuery` 路径，不逐条拉样本（规格 4.5）。
    func bucketStatistics(
        quantity: HealthQuantity, from: Date, to: Date, bucketLength: TimeInterval,
        allowedSources: [SourceDescriptor]
    ) async throws -> [Date: Double]

    /// `[from, to)` 内有 `menstrualFlow` 记录且流量**不是** `.none` 的当地日历日（各日零点，升序、去重）。
    /// 月经记录不走来源白名单（用户在健康 app 手记或经期 app 写入都算），所以没有 `allowedSources`。
    /// 区间内没有样本返回空数组（HealthKit 的 `errorNoData` 也归空）。阶段 3 Task 2 的月经锚点用。
    func menstrualFlowDays(from: Date, to: Date) async throws -> [Date]
}
