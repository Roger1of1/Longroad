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
    /// 未按量单独设置时，`dailySums` 对所有累计量返回它（兼容修复前就有的测试写法）。
    var dailyValues: [Date: Double]
    /// 按量分别设置的日桶，优先于 `dailyValues`。
    var dailyValuesByQuantity: [HealthQuantity: [Date: Double]] = [:]
    var latest: Double?
    var averages: [HealthQuantity: Double] = [:]
    var bucketCounts: [HealthQuantity: Int] = [:]
    var bucketCountError: (any Error)?
    var workoutRecords: [WorkoutRecord]
    /// `menstrualFlowDays` 的返回值（阶段 3 Task 2）；调用参数记在 `lastFlowDaysRange`。
    var flowDays: [Date] = []
    /// `latestSampleEnd` 的返回值（阶段 3 Task 11）；调用参数记在 `lastCategory` / `lastCategorySources`。
    var latestCategoryEnd: Date?
    /// `samples` 的返回值（阶段 3 Task 11）；调用参数记在 `lastSamplesQuantity` / `lastSamplesRange` / `lastSamplesSources`。
    var sampleList: [(date: Date, value: Double)] = []

    private(set) var lastAllowedSources: [SourceDescriptor] = []
    /// 每个量最近一次被查询时收到的来源列表。`lastAllowedSources` 会被后续调用覆盖，
    /// 一次 `appleDaily` 查五个量，必须按量分开记。
    private(set) var allowedSourcesByQuantity: [HealthQuantity: [SourceDescriptor]] = [:]
    private(set) var dailySumCallCount = 0
    private(set) var bucketCountCallCount = 0
    private(set) var lastBucketCountRange: Range<Date>?
    private(set) var lastBucketLength: TimeInterval?
    private(set) var lastAverageRange: Range<Date>?
    private(set) var lastLatestDay: Date?
    private(set) var lastFlowDaysRange: Range<Date>?
    private(set) var lastCategory: HealthCategory?
    private(set) var lastCategorySources: [SourceDescriptor]?
    private(set) var latestSampleEndCallCount = 0
    private(set) var lastSamplesQuantity: HealthQuantity?
    private(set) var lastSamplesRange: Range<Date>?
    private(set) var lastSamplesSources: [SourceDescriptor]?
    /// `bucketStatistics` 的返回值（阶段 3 Task 12），按量分别设；调用参数记在 `bucketStatisticsCalls`。
    var bucketStatisticsByQuantity: [HealthQuantity: [Date: Double]] = [:]
    private(set) var bucketStatisticsCalls: [(quantity: HealthQuantity, range: Range<Date>, bucketLength: TimeInterval, sources: [SourceDescriptor])] = []

    /// 便利初始化器：所有量返回同一份来源列表，兼容修复前就有的测试写法。
    init(
        availableSources: [SourceDescriptor],
        dailyValues: [Date: Double] = [:],
        latest: Double? = nil,
        workoutRecords: [WorkoutRecord] = []
    ) {
        self.sourcesByQuantity = Dictionary(
            uniqueKeysWithValues: HealthQuantity.allCases.map { ($0, availableSources) }
        )
        self.dailyValues = dailyValues
        self.latest = latest
        self.workoutRecords = workoutRecords
    }

    /// 按量返回不同来源，用于覆盖「某量有 WHOOP、另一个量没有」这类场景。
    init(
        sourcesByQuantity: [HealthQuantity: [SourceDescriptor]],
        dailyValues: [Date: Double] = [:],
        latest: Double? = nil,
        workoutRecords: [WorkoutRecord] = []
    ) {
        self.sourcesByQuantity = sourcesByQuantity
        self.dailyValues = dailyValues
        self.latest = latest
        self.workoutRecords = workoutRecords
    }

    func setDailyValues(_ values: [Date: Double], for quantity: HealthQuantity) {
        dailyValuesByQuantity[quantity] = values
    }

    func setAverage(_ value: Double?, for quantity: HealthQuantity) {
        averages[quantity] = value
    }

    func setBucketCount(_ count: Int, for quantity: HealthQuantity) {
        bucketCounts[quantity] = count
    }

    func setBucketCountError(_ error: (any Error)?) {
        bucketCountError = error
    }

    func setFlowDays(_ days: [Date]) {
        flowDays = days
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

    func sources(forQuantity quantity: HealthQuantity) async throws -> [SourceDescriptor] {
        sourcesByQuantity[quantity] ?? []
    }

    func dailySums(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> [Date: Double] {
        lastAllowedSources = allowedSources
        allowedSourcesByQuantity[quantity] = allowedSources
        dailySumCallCount += 1
        return dailyValuesByQuantity[quantity] ?? dailyValues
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

    func occupiedBucketCount(
        quantity: HealthQuantity, from: Date, to: Date, bucketLength: TimeInterval,
        allowedSources: [SourceDescriptor]
    ) async throws -> Int {
        lastAllowedSources = allowedSources
        allowedSourcesByQuantity[quantity] = allowedSources
        bucketCountCallCount += 1
        lastBucketCountRange = from..<to
        lastBucketLength = bucketLength
        if let bucketCountError { throw bucketCountError }
        return bucketCounts[quantity] ?? 0
    }

    func average(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> Double? {
        lastAllowedSources = allowedSources
        allowedSourcesByQuantity[quantity] = allowedSources
        lastAverageRange = from..<to
        return averages[quantity]
    }

    func bucketStatistics(
        quantity: HealthQuantity, from: Date, to: Date, bucketLength: TimeInterval,
        allowedSources: [SourceDescriptor]
    ) async throws -> [Date: Double] {
        allowedSourcesByQuantity[quantity] = allowedSources
        bucketStatisticsCalls.append((quantity, from..<to, bucketLength, allowedSources))
        return bucketStatisticsByQuantity[quantity] ?? [:]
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
