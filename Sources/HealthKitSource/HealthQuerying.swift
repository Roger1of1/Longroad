import Foundation
import VitalsCore

public enum HealthSourceError: Error, Sendable, Equatable {
    /// 还没调用 `refreshSourceCache()` 就查询。
    case sourceCacheNotReady
    /// 受保护数据不可读（设备锁定）：HealthKit 回调 `HKError.errorDatabaseInaccessible`，由 `HealthKitQuerying` 归一成这个 case。
    /// 不是故障：规格 11.5 与第 12 节故障表「设备锁定时后台唤醒 → 静默退出」，解锁后再读。调用方据此与「未授权」等真故障分开，
    /// 不必 import HealthKit 去认错误码。
    case protectedDataUnavailable
    /// 要读的区间起点早于本人授权读取的最早时刻（iOS 27 起的「有限历史」，裁定 R-P7-I17；`HealthQuerying.earliestAuthorizedDate()`）。
    /// HealthKit 按样本的**结束**时刻过界，起点在界之前的窗读到的是半截或空的——那段历史是「不知道」，不是「没有」，不能当数落库。
    /// 不是故障，也不是「稍后再读」：授权不放开就一直读不到。
    case beforeAuthorizedHistory
}

/// HealthKit 查询的抽象，便于在 macOS 上测试过滤逻辑。
public protocol HealthQuerying: Sendable {
    /// The device's time zone changed (29 October 2026, `HealthKitSource.adopt(calendar:)`): later queries take local days, and
    /// the zone of samples without one, from `calendar`.
    func adopt(calendar: Calendar)

    func sources(forQuantity quantity: HealthQuantity) async throws -> [SourceDescriptor]

    /// `[from, to)` 内 `allowedSources` 样本的总和；没有样本时 nil（HealthKit 分不出「0」与「没数据」）。
    ///
    /// 只对累计量（步数、站立时长）有意义：一条 `HKStatisticsQuery(.cumulativeSum)`，不分桶——窗口只有一两天，
    /// 谓词已把样本限定在 `[from, to)`，按日分桶再合计得到的是同一批样本。区间内没有匹配样本时 HealthKit
    /// 可能回调 `HKError.errorNoData`，归 nil，与 `average` 同一语义。
    func sum(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> Double?

    /// 某日最后一条样本的值；当日没有样本时 nil（`HKError.errorNoData` 也归 nil）。
    func latestSample(
        quantity: HealthQuantity, on day: Date, allowedSources: [SourceDescriptor]
    ) async throws -> Double?

    func workouts(
        from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> [WorkoutRecord]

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
    /// 白天心率的佩戴时长代理（规格 4.4 / 4.5、阶段 2 计划 R-16-1）也走这里：有样本的 5 分钟心率桶数 = 结果的 `count`，
    /// 桶数 × 5 分钟 ≈ 佩戴时长（不数样本条数：Series 12 每 5 秒一条，条数随采样率与锻炼时段的系列样本而变）。
    /// 走 `HKStatisticsCollectionQuery`，不逐条拉样本（规格 4.5）。
    func bucketStatistics(
        quantity: HealthQuantity, from: Date, to: Date, bucketLength: TimeInterval,
        allowedSources: [SourceDescriptor]
    ) async throws -> [Date: Double]

    /// `[from, to)` 内有 `menstrualFlow` 记录且流量**不是** `.none` 的当地日历日（各日零点，升序、去重）。
    /// 月经记录不走来源白名单（用户在健康 app 手记或经期 app 写入都算），所以没有 `allowedSources`。
    /// 区间内没有样本返回空数组（HealthKit 的 `errorNoData` 也归空）。阶段 3 Task 2 的月经锚点用。
    func menstrualFlowDays(from: Date, to: Date) async throws -> [Date]

    // MARK: Apple 夜间来源（阶段 7 车道 I Task 30）

    /// 写过某类别样本的全部来源，形状同 `sources(forQuantity:)`（Apple 设备来源带设备型号）。睡眠分期只收手表（`SourceAllowlist`）。
    func sources(forCategory category: HealthCategory) async throws -> [SourceDescriptor]

    /// `[from, to)` 内的睡眠分析样本（分期），只收 `allowedSources`，按开始时刻升序；带样本时区（`HKMetadataKeyTimeZone`，
    /// 没有就用设备时区）与写入它的设备型号。区间内没有样本返回空数组。
    func sleepStageSamples(from: Date, to: Date, allowedSources: [SourceDescriptor]) async throws -> [SleepStageSample]

    /// `[from, to)` 内 Apple Watch 写的 `heartRateVariabilityRMSSD`（毫秒），按时刻升序。这个类型是 iOS 27 的，
    /// 本系统没有它（`HKObjectType.quantityType(forIdentifier:)` 为 nil）时返回 nil，与「有类型、没样本」的空数组分开。
    func rmssdSamples(from: Date, to: Date) async throws -> [(date: Date, value: Double)]?

    /// The same samples as `rmssdSamples(from:to:)`, in the same order, with their end dates (research report DQ-1, 2 November
    /// 2026): the night's RMSSD over asleep stages places each sample by its midpoint (`AppleNightQuality.AsleepRMSSD`). nil
    /// exactly when `rmssdSamples` is nil.
    func rmssdSampleIntervals(from: Date, to: Date) async throws -> [(start: Date, end: Date, value: Double)]?

    // MARK: 生殖健康（阶段 7 Task 34，裁定 R-P7-I4）

    /// 与 `[from, to)` 相交的避孕、妊娠、哺乳样本（三类合起来，按开始时刻升序）。与月经记录一样不走来源白名单（健康 app 手记或周期 app
    /// 写入都算），没有 `allowedSources`。区间内没有样本返回空数组（`errorNoData` 也归空）；没授权的类型 HealthKit 读出来就是空的。
    func reproductiveStatusSamples(from: Date, to: Date) async throws -> [ReproductiveStatusSample]

    // MARK: 有限历史（iOS 27 授权流，裁定 R-P7-I17）

    /// 本人只授权了「有限历史」时，最早能读的时刻：首启授权页的全部读项（性别未知那一张，含 Apple 夜间读项）里各自的最早可读时刻取
    /// **最晚**的那个（`HKHealthStore.earliestAuthorizedSampleDate(for:)`）——起点不早于它的窗，每一项都读得全。
    /// 都是完整历史为 nil：HealthKit 对完整授权与拒绝都不给日期（两者分不开，有意如此）；系统早于 iOS 27、或编译用的 SDK 早于 27
    /// 也是 nil。查询失败照抛（锁屏归一成 `HealthSourceError.protectedDataUnavailable`）。
    func earliestAuthorizedDate() async throws -> Date?
}

/// 车道 I 之前就有的测试替身不实现 Apple 夜间来源的三个方法、生殖健康样本与有限历史：缺省为「没有来源、没有样本、没有这个类型、
/// 完整历史」。真实实现（`HealthKitQuerying`）覆盖全部五个。Since DQ-1 (2 November 2026) also `rmssdSampleIntervals`, which a
/// double answers from its `rmssdSamples`; `HealthKitQuerying` answers it with the samples' own end dates.
public extension HealthQuerying {
    /// Test doubles hold no calendar.
    func adopt(calendar: Calendar) {}
    func sources(forCategory category: HealthCategory) async throws -> [SourceDescriptor] { [] }
    func sleepStageSamples(from: Date, to: Date, allowedSources: [SourceDescriptor]) async throws -> [SleepStageSample] { [] }
    func rmssdSamples(from: Date, to: Date) async throws -> [(date: Date, value: Double)]? { nil }
    /// A double that answers only `rmssdSamples` (all of them before DQ-1): its samples as instants, each ending where it starts.
    func rmssdSampleIntervals(from: Date, to: Date) async throws -> [(start: Date, end: Date, value: Double)]? {
        try await rmssdSamples(from: from, to: to)?.map { (start: $0.date, end: $0.date, value: $0.value) }
    }
    func reproductiveStatusSamples(from: Date, to: Date) async throws -> [ReproductiveStatusSample] { [] }
    /// 有限历史之前就有的替身：完整历史。
    func earliestAuthorizedDate() async throws -> Date? { nil }
}
