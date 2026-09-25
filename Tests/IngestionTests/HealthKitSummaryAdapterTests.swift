import Foundation
import Testing
import VitalsCore
import HealthKitSource
@testable import Ingestion

/// 只够 `HealthKitSummaryAdapter` 用的最小假查询层：记录心率桶查询收到的参数。
/// `HealthKitSourceTests` 里那个功能更全的 `FakeHealthQuerying` 不跨测试 target 可见。
/// 心率桶数 = `bucketStatistics(.heartRate, …)` 的条数（第二波 D 组删了单独的 `occupiedBucketCount`）。
private actor StubHealthQuerying: HealthQuerying {
    let availableSources: [SourceDescriptor]
    let heartBuckets: Int
    /// `samples(.restingHeartRate, …)` 的返回值（阶段 4 Task 6：日间 RHR 终值）。
    let restingHeartRates: [(date: Date, value: Double)]
    private(set) var lastBucketQuantity: HealthQuantity?
    private(set) var lastBucketRange: Range<Date>?
    private(set) var lastBucketLength: TimeInterval?
    private(set) var lastBucketSources: [SourceDescriptor] = []

    init(availableSources: [SourceDescriptor], heartBuckets: Int = 0, restingHeartRates: [(date: Date, value: Double)] = []) {
        self.availableSources = availableSources
        self.heartBuckets = heartBuckets
        self.restingHeartRates = restingHeartRates
    }

    func sources(forQuantity quantity: HealthQuantity) async throws -> [SourceDescriptor] {
        availableSources
    }

    func sum(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> Double? { nil }

    func latestSample(
        quantity: HealthQuantity, on day: Date, allowedSources: [SourceDescriptor]
    ) async throws -> Double? { nil }

    func workouts(
        from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> [WorkoutRecord] { [] }

    func average(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> Double? { nil }

    func menstrualFlowDays(from: Date, to: Date) async throws -> [Date] { [] }

    func bucketStatistics(
        quantity: HealthQuantity, from: Date, to: Date, bucketLength: TimeInterval,
        allowedSources: [SourceDescriptor]
    ) async throws -> [Date: Double] {
        lastBucketQuantity = quantity
        lastBucketRange = from..<to
        lastBucketLength = bucketLength
        lastBucketSources = allowedSources
        guard quantity == .heartRate else { return [:] }
        return Dictionary(uniqueKeysWithValues: (0..<heartBuckets).map {
            (from.addingTimeInterval(Double($0) * bucketLength), 60.0)
        })
    }

    func latestSampleEnd(category: HealthCategory, allowedSources: [SourceDescriptor]) async throws -> Date? { nil }

    func samples(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> [(date: Date, value: Double)] {
        quantity == .restingHeartRate ? restingHeartRates.filter { $0.date >= from && $0.date < to } : []
    }
}

@Suite("HealthKit 摘要适配器")
struct HealthKitSummaryAdapterTests {

    private let watch = SourceDescriptor(
        bundleIdentifier: "com.apple.health.A1B2C3D4-0000-1111-2222-333344445555",
        name: "Roger 的 Apple Watch", productType: "Watch7,5", deviceModel: "Watch"
    )
    private let phone = SourceDescriptor(
        bundleIdentifier: "com.apple.health.F0E1D2C3-4444-5555-6666-777788889999", name: "Roger 的 iPhone",
        productType: "iPhone17,1", deviceModel: "iPhone"
    )
    private let window = Date(timeIntervalSince1970: 31 * 3600)..<Date(timeIntervalSince1970: 47 * 3600)

    private func makeAdapter(
        querying: StubHealthQuerying, now: Date
    ) async throws -> HealthKitSummaryAdapter {
        let source = HealthKitSource(querying: querying)
        try await source.refreshSourceCache()
        return HealthKitSummaryAdapter(source: source, now: { now })
    }

    @Test("原样透传周期号与窗口，fetchedAt 取自注入的时钟，心率桶数来自手表来源的 5 分钟桶计数")
    func passesThroughAndStampsFetchedAtFromClock() async throws {
        let stub = StubHealthQuerying(availableSources: [watch, phone], heartBuckets: 132)
        let now = Date(timeIntervalSince1970: 55 * 3600)
        let adapter = try await makeAdapter(querying: stub, now: now)

        let record = try await adapter.appleDaily(for: CycleID("P"), window: window)

        #expect(record.cycleID == CycleID("P"))
        #expect(record.windowStart == window.lowerBound)
        #expect(record.windowEnd == window.upperBound)
        #expect(record.fetchedAt == now)
        #expect(record.heartSampleCount == 132)
        #expect(await stub.lastBucketQuantity == .heartRate)
        #expect(await stub.lastBucketRange == window)
        #expect(await stub.lastBucketLength == HealthKitSource.heartRateBucketLength)
        #expect(await stub.lastBucketSources == [watch])
    }

    @Test("没有 Apple Watch 来源时心率桶数是 nil、不抛：读不到由编排器落 degraded 事件")
    func missingWatchYieldsNilHeartBuckets() async throws {
        // 承接清单第一节第 3 条的失败场景：阶段 1 这里会被压成 0 → 恒判「部分」。
        let stub = StubHealthQuerying(availableSources: [phone], heartBuckets: 132)
        let adapter = try await makeAdapter(querying: stub, now: Date(timeIntervalSince1970: 55 * 3600))

        let record = try await adapter.appleDaily(for: CycleID("P"), window: window)

        #expect(record.heartSampleCount == nil)
        #expect(await stub.lastBucketQuantity == nil)
    }

    @Test("来源缓存未就绪时原样抛出 sourceCacheNotReady")
    func propagatesCacheNotReady() async throws {
        let stub = StubHealthQuerying(availableSources: [watch, phone], heartBuckets: 132)
        let source = HealthKitSource(querying: stub)
        let adapter = HealthKitSummaryAdapter(source: source, now: { Date(timeIntervalSince1970: 55 * 3600) })

        await #expect(throws: HealthSourceError.sourceCacheNotReady) {
            _ = try await adapter.appleDaily(for: CycleID("P"), window: window)
        }
    }

    @Test("日间 RHR 终值经适配器落进记录：回填与日常结算共用这一个入口，两条落库路径都带上它")
    func carriesFinalRestingHeartRate() async throws {
        // window.lowerBound = 1970-01-02 07:00Z，D = 1970-01-02（UTC）；定稿时刻 = 1970-01-03 04:00 = 第 52 小时。
        let stub = StubHealthQuerying(
            availableSources: [watch, phone], heartBuckets: 132,
            restingHeartRates: [
                (Date(timeIntervalSince1970: 33 * 3600), 58), (Date(timeIntervalSince1970: 44 * 3600), 55),
            ]
        )
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        let source = HealthKitSource(querying: stub, calendar: utc)
        try await source.refreshSourceCache()
        let settledNextMorning = HealthKitSummaryAdapter(source: source, now: { Date(timeIntervalSince1970: 55 * 3600) })
        let tooEarly = HealthKitSummaryAdapter(source: source, now: { Date(timeIntervalSince1970: 51 * 3600) })

        #expect(try await settledNextMorning.appleDaily(for: CycleID("P"), window: window).restingHeartRate == 55)
        #expect(try await tooEarly.appleDaily(for: CycleID("P"), window: window).restingHeartRate == nil)
    }
}
