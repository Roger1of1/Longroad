import Foundation
import VitalsCore
@testable import HealthKitSource

/// 模拟 HealthKit 侧抛出的任意错误（未授权、查询失败）。
struct FakeQueryFailure: Error, Equatable {
    let message: String
}

/// 假的查询层，记录传进来的来源过滤条件与查询参数。
///
/// 阶段 1 是 `DailyAggregateTests` 里的私有类型；Task 16 加 `AppleDailyTests` 后两个
/// 文件共用，提到文件级（仍是测试 target 内部类型）。
///
/// `sourcesByQuantity` 按量分别存来源列表 —— 修复轮次 1 之前这里曾经是
/// 单一的 `availableSources`，对所有量一视同仁返回同一份列表，导致
/// 「只查步数来源」与「查全部量来源的并集」这两种实现表现完全一致，
/// `hasWhoopStepWrites()` 的跨量误报缺陷因此没被测出来。
///
/// 同理，每个查询方法都把**实际收到的参数**记下来（量、区间、桶长、来源），
/// 让「传错量」「传错区间」「传错桶长」「漏了来源谓词」四类错误都能被测出来。
actor FakeHealthQuerying: HealthQuerying {
    let sourcesByQuantity: [HealthQuantity: [SourceDescriptor]]
    /// `sum` 的返回值，按量分别设；未设的量返回 nil（没有样本）。
    var sums: [HealthQuantity: Double] = [:]
    /// `sum` 按量抛出的错误（第二波 D 组：验证并发后几个查询同时抛错时浮出的是哪一个）。
    var sumErrors: [HealthQuantity: any Error] = [:]
    var latest: Double?
    var averages: [HealthQuantity: Double] = [:]
    /// `average` 按量抛出的错误（阶段 7 Task 4：补充量出错只让自己为 nil）。
    var averageErrors: [HealthQuantity: any Error] = [:]
    /// `sources(forQuantity:)` 按量抛出的错误（阶段 7 Task 4：补充量的来源枚举出错按没有来源）。
    var sourcesErrors: [HealthQuantity: any Error] = [:]
    /// `bucketStatistics` 按量抛出的错误（优先于不分量的 `bucketStatisticsError`）。
    var bucketStatisticsErrors: [HealthQuantity: any Error] = [:]
    var workoutRecords: [WorkoutRecord]
    /// `menstrualFlowDays` 的返回值（阶段 3 Task 2）；调用参数记在 `lastFlowDaysRange`。
    var flowDays: [Date] = []
    /// `latestSampleEnd` 的返回值（阶段 3 Task 11）；调用参数记在 `lastCategory` / `lastCategorySources`。
    var latestCategoryEnd: Date?
    /// `samples` 的返回值（阶段 3 Task 11）；调用参数记在 `lastSamplesQuantity` / `lastSamplesRange` / `lastSamplesSources`。
    var sampleList: [(date: Date, value: Double)] = []
    /// `reproductiveStatusSamples` 的返回值（阶段 7 Task 34）；调用参数记在 `lastReproductiveRange`，设了 `reproductiveError` 就抛它。
    var reproductiveSamples: [ReproductiveStatusSample] = []
    var reproductiveError: (any Error)?
    /// `earliestAuthorizedDate` 的返回值（有限历史，iOS 27，裁定 R-P7-I17）；设了 `earliestAuthorizedError` 就抛它。调用次数记在
    /// `earliestAuthorizedCallCount`。
    var earliestAuthorized: Date?
    var earliestAuthorizedError: (any Error)?
    private(set) var earliestAuthorizedCallCount = 0
    /// `rmssdSamples` 的返回值（nil = 本系统没有这个类型，缺省）；设了 `rmssdError` 就抛它（白天 RMSSD，2026-10-08）。
    var rmssd: [(date: Date, value: Double)]?
    var rmssdError: (any Error)?

    private(set) var lastAllowedSources: [SourceDescriptor] = []
    /// 每个量最近一次被查询时收到的来源列表。`lastAllowedSources` 会被后续调用覆盖，
    /// 一次 `appleDaily` 查五个量，必须按量分开记。
    private(set) var allowedSourcesByQuantity: [HealthQuantity: [SourceDescriptor]] = [:]
    /// `sources(forQuantity:)` 被调用的次数：来源只在 `refreshSourceCache()` 时枚举，查询不再枚举。
    private(set) var sourcesCallCount = 0
    /// Awaited by every `sources(forQuantity:)` (`holdSources(_:)`): a refresh that has begun and not ended.
    private var sourcesHold: (@Sendable () async -> Void)?
    private(set) var sumCallCount = 0
    /// `sum` 每个量最近一次收到的区间。
    private(set) var sumRangeByQuantity: [HealthQuantity: Range<Date>] = [:]
    private(set) var lastAverageRange: Range<Date>?
    private(set) var lastLatestDay: Date?
    private(set) var lastFlowDaysRange: Range<Date>?
    private(set) var lastReproductiveRange: Range<Date>?
    private(set) var lastCategory: HealthCategory?
    private(set) var lastCategorySources: [SourceDescriptor]?
    private(set) var latestSampleEndCallCount = 0
    private(set) var lastSamplesQuantity: HealthQuantity?
    private(set) var lastSamplesRange: Range<Date>?
    private(set) var lastSamplesSources: [SourceDescriptor]?
    /// `bucketStatistics` 的返回值（阶段 3 Task 12），按量分别设；调用参数记在 `bucketStatisticsCalls`。
    /// 心率桶数（`AppleDailyRecord.heartSampleCount`）就是心率这张表的条数。
    var bucketStatisticsByQuantity: [HealthQuantity: [Date: Double]] = [:]
    /// 非 nil 时 `bucketStatistics` 记下参数后抛出它（模拟未授权、查询失败）。
    var bucketStatisticsError: (any Error)?
    private(set) var bucketStatisticsCalls: [(quantity: HealthQuantity, range: Range<Date>, bucketLength: TimeInterval, sources: [SourceDescriptor])] = []

    /// 便利初始化器：所有量返回同一份来源列表，兼容修复前就有的测试写法。
    init(
        availableSources: [SourceDescriptor],
        latest: Double? = nil,
        workoutRecords: [WorkoutRecord] = []
    ) {
        self.sourcesByQuantity = Dictionary(
            uniqueKeysWithValues: HealthQuantity.allCases.map { ($0, availableSources) }
        )
        self.latest = latest
        self.workoutRecords = workoutRecords
    }

    /// 按量返回不同来源，用于覆盖「某量有 WHOOP、另一个量没有」这类场景。
    init(
        sourcesByQuantity: [HealthQuantity: [SourceDescriptor]],
        latest: Double? = nil,
        workoutRecords: [WorkoutRecord] = []
    ) {
        self.sourcesByQuantity = sourcesByQuantity
        self.latest = latest
        self.workoutRecords = workoutRecords
    }

    func setSum(_ value: Double?, for quantity: HealthQuantity) {
        sums[quantity] = value
    }

    func setSumError(_ error: (any Error)?, for quantity: HealthQuantity) {
        sumErrors[quantity] = error
    }

    func setAverage(_ value: Double?, for quantity: HealthQuantity) {
        averages[quantity] = value
    }

    func setAverageError(_ error: (any Error)?, for quantity: HealthQuantity) {
        averageErrors[quantity] = error
    }

    func setSourcesError(_ error: (any Error)?, for quantity: HealthQuantity) {
        sourcesErrors[quantity] = error
    }

    func setBucketStatisticsError(_ error: (any Error)?, for quantity: HealthQuantity) {
        bucketStatisticsErrors[quantity] = error
    }

    /// 心率桶数 `count`：在 `[start, start + count × 5 min)` 上铺 `count` 个有样本的 5 分钟心率桶。
    func setHeartBucketCount(_ count: Int, from start: Date) {
        bucketStatisticsByQuantity[.heartRate] = Dictionary(uniqueKeysWithValues: (0..<count).map {
            (start.addingTimeInterval(Double($0) * HealthKitSource.heartRateBucketLength), 60.0)
        })
    }

    func setBucketStatisticsError(_ error: (any Error)?) {
        bucketStatisticsError = error
    }

    func setReproductiveSamples(_ samples: [ReproductiveStatusSample], error: (any Error)? = nil) {
        reproductiveSamples = samples
        reproductiveError = error
    }

    func setFlowDays(_ days: [Date]) {
        flowDays = days
    }

    func setRMSSD(_ samples: [(date: Date, value: Double)]?, error: (any Error)? = nil) {
        rmssd = samples
        rmssdError = error
    }

    func rmssdSamples(from: Date, to: Date) async throws -> [(date: Date, value: Double)]? {
        if let rmssdError { throw rmssdError }
        return rmssd?.filter { $0.date >= from && $0.date < to }
    }

    func setEarliestAuthorized(_ date: Date?, error: (any Error)? = nil) {
        earliestAuthorized = date
        earliestAuthorizedError = error
    }

    func earliestAuthorizedDate() async throws -> Date? {
        earliestAuthorizedCallCount += 1
        if let earliestAuthorizedError { throw earliestAuthorizedError }
        return earliestAuthorized
    }

    func setLatestCategoryEnd(_ end: Date?) {
        latestCategoryEnd = end
    }

    func setSamples(_ samples: [(date: Date, value: Double)]) {
        sampleList = samples
    }

    func setBucketStatistics(_ values: [Date: Double], for quantity: HealthQuantity) {
        bucketStatisticsByQuantity[quantity] = values
    }

    func holdSources(_ hold: @escaping @Sendable () async -> Void) {
        sourcesHold = hold
    }

    func sources(forQuantity quantity: HealthQuantity) async throws -> [SourceDescriptor] {
        sourcesCallCount += 1
        await sourcesHold?()
        if let error = sourcesErrors[quantity] { throw error }
        return sourcesByQuantity[quantity] ?? []
    }

    func sum(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> Double? {
        lastAllowedSources = allowedSources
        allowedSourcesByQuantity[quantity] = allowedSources
        sumCallCount += 1
        sumRangeByQuantity[quantity] = from..<to
        if let error = sumErrors[quantity] { throw error }
        return sums[quantity]
    }

    func latestSample(
        quantity: HealthQuantity, on day: Date, allowedSources: [SourceDescriptor]
    ) async throws -> Double? {
        lastAllowedSources = allowedSources
        allowedSourcesByQuantity[quantity] = allowedSources
        lastLatestDay = day
        return latest
    }

    func workouts(
        from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> [WorkoutRecord] {
        lastAllowedSources = allowedSources
        return workoutRecords
    }

    func average(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> Double? {
        lastAllowedSources = allowedSources
        allowedSourcesByQuantity[quantity] = allowedSources
        lastAverageRange = from..<to
        if let error = averageErrors[quantity] { throw error }
        return averages[quantity]
    }

    func bucketStatistics(
        quantity: HealthQuantity, from: Date, to: Date, bucketLength: TimeInterval,
        allowedSources: [SourceDescriptor]
    ) async throws -> [Date: Double] {
        allowedSourcesByQuantity[quantity] = allowedSources
        bucketStatisticsCalls.append((quantity, from..<to, bucketLength, allowedSources))
        if let error = bucketStatisticsErrors[quantity] { throw error }
        if let bucketStatisticsError { throw bucketStatisticsError }
        return bucketStatisticsByQuantity[quantity] ?? [:]
    }

    func reproductiveStatusSamples(from: Date, to: Date) async throws -> [ReproductiveStatusSample] {
        lastReproductiveRange = from..<to
        if let reproductiveError { throw reproductiveError }
        return reproductiveSamples
    }

    func menstrualFlowDays(from: Date, to: Date) async throws -> [Date] {
        lastFlowDaysRange = from..<to
        return flowDays
    }

    func latestSampleEnd(category: HealthCategory, allowedSources: [SourceDescriptor]) async throws -> Date? {
        latestSampleEndCallCount += 1
        lastCategory = category
        lastCategorySources = allowedSources
        return latestCategoryEnd
    }

    func samples(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> [(date: Date, value: Double)] {
        lastSamplesQuantity = quantity
        lastSamplesRange = from..<to
        lastSamplesSources = allowedSources
        return sampleList
    }
}
