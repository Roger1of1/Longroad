import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import HealthKitSource

/// `HealthKitSource.heartRateBuckets`：只查心率一列（成本四量用），栅格与 `intradayBuckets` 的心率列逐项相同。
@Suite("心率桶（只查心率一列）")
struct HeartRateBucketTests {
    private let watch = SourceDescriptor(bundleIdentifier: "com.apple.health.ABC", name: "Apple Watch", productType: "Watch7,5", deviceModel: "Watch")
    private let phone = SourceDescriptor(
        bundleIdentifier: "com.apple.health.F0E1D2C3-4444-5555-6666-777788889999", name: "Roger 的 iPhone",
        productType: "iPhone17,1", deviceModel: "iPhone"
    )
    private let whoop = SourceDescriptor(bundleIdentifier: "com.whoop.iphone", name: "WHOOP")
    /// 会话开始时刻：故意不在整 5 分钟上（栅格锚在 `from`，不锚在钟面）。
    private let from = Date(timeIntervalSince1970: 1_772_320_000 + 137)

    @Test("只问心率一列、只放行手表来源、桶长 5 分钟、区间原样")
    func queriesHeartRateOnly() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone, whoop])
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()

        _ = try await source.heartRateBuckets(from: from, to: from.addingTimeInterval(50 * 60))

        let calls = await fake.bucketStatisticsCalls
        #expect(calls.map(\.quantity) == [.heartRate])
        #expect(calls.first?.sources == [watch])
        #expect(calls.first?.bucketLength == HealthBuckets.length)
        #expect(calls.first?.range == from..<from.addingTimeInterval(50 * 60))
    }

    @Test("同一区间与数据：逐桶等于 intradayBuckets 的心率列（起点、个数、空桶 nil、末桶不足 5 分钟、起点抖动归桶）")
    func matchesIntradayHeartRateColumn() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone])
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        // 42.5 分钟 → 9 个桶（末桶 2.5 分钟）；第 1、4、8 桶有心率，其中第 4 桶起点带亚秒抖动；步数另成一列、与心率错开。
        let to = from.addingTimeInterval(42.5 * 60)
        await fake.setBucketStatistics([
            from.addingTimeInterval(300): 71.25,
            from.addingTimeInterval(1_200.4): 88,
            from.addingTimeInterval(2_400): 64.5,
        ], for: .heartRate)
        await fake.setBucketStatistics([from: 30, from.addingTimeInterval(600): 250], for: .stepCount)

        let heartOnly = try await source.heartRateBuckets(from: from, to: to)
        let intraday = try await source.intradayBuckets(from: from, to: to)

        #expect(heartOnly.count == 9)
        #expect(heartOnly == intraday.map { HeartRateBucket(start: $0.start, meanHR: $0.heartRate) })
        #expect(heartOnly.map(\.start) == (0..<9).map { from.addingTimeInterval(Double($0) * 300) })
        #expect(heartOnly.compactMap(\.meanHR) == [71.25, 88, 64.5])
        #expect(heartOnly[4].meanHR == 88)
    }

    @Test("纯函数：与 assembleBuckets 的心率列逐项相同（含起点抖动）")
    func assemblyMatchesActivityGrid() {
        let heartRate: [Date: Double] = [
            from.addingTimeInterval(0.3): 60, from.addingTimeInterval(599.8): 75, from.addingTimeInterval(900): 90,
        ]
        let to = from.addingTimeInterval(1_000)
        let heartOnly = HealthKitSource.assembleHeartRateBuckets(from: from, to: to, bucketLength: 300, heartRate: heartRate)
        let activity = HealthKitSource.assembleBuckets(from: from, to: to, bucketLength: 300, steps: [:], heartRate: heartRate)
        #expect(heartOnly == activity.map { HeartRateBucket(start: $0.start, meanHR: $0.heartRate) })
        #expect(heartOnly.map(\.meanHR) == [60, 75, nil, 90])
    }

    @Test("没有手表来源时整列 nil、不问查询层；区间倒置给空；来源缓存未就绪照抛")
    func edgeCases() async throws {
        let fake = FakeHealthQuerying(availableSources: [phone])
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        await fake.setBucketStatistics([from: 80], for: .heartRate)

        let buckets = try await source.heartRateBuckets(from: from, to: from.addingTimeInterval(600))
        #expect(buckets == [HeartRateBucket(start: from, meanHR: nil), HeartRateBucket(start: from.addingTimeInterval(300), meanHR: nil)])
        #expect(await fake.bucketStatisticsCalls.isEmpty)
        #expect(try await source.heartRateBuckets(from: from, to: from).isEmpty)

        let notReady = HealthKitSource(querying: FakeHealthQuerying(availableSources: [watch]))
        await #expect(throws: HealthSourceError.sourceCacheNotReady) {
            _ = try await notReady.heartRateBuckets(from: from, to: from.addingTimeInterval(300))
        }
    }
}
