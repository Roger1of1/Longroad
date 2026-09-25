import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import HealthKitSource

/// 阶段 3 Task 12：`HealthKitSource.intradayBuckets`——步数与心率各自带来源谓词、铺成完整 5 分钟栅格。
@Suite("日内桶（规格 10.4 输入）")
struct IntradayBucketTests {
    private let watch = SourceDescriptor(bundleIdentifier: "com.apple.health.ABC", name: "Apple Watch", productType: "Watch7,5", deviceModel: "Watch")
    private let phone = SourceDescriptor(
        bundleIdentifier: "com.apple.health.F0E1D2C3-4444-5555-6666-777788889999", name: "Roger 的 iPhone",
        productType: "iPhone17,1", deviceModel: "iPhone"
    )
    private let whoop = SourceDescriptor(bundleIdentifier: "com.whoop.iphone", name: "WHOOP")
    private let from = Date(timeIntervalSince1970: 1_772_320_000)   // 任意整 5 分钟锚点

    @Test("步数只放行手表与手机、心率只放行手表，WHOOP 两边都被过滤")
    func sourcePredicatesPerQuantity() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone, whoop])
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()

        _ = try await source.intradayBuckets(from: from, to: from.addingTimeInterval(15 * 60))

        let calls = await fake.bucketStatisticsCalls
        #expect(calls.count == 2)
        let steps = try #require(calls.first { $0.quantity == .stepCount })
        let heartRate = try #require(calls.first { $0.quantity == .heartRate })
        #expect(Set(steps.sources) == Set([watch, phone]))
        #expect(heartRate.sources == [watch])
        #expect(steps.bucketLength == 300)
        #expect(heartRate.range == from..<from.addingTimeInterval(15 * 60))
    }

    @Test("完整栅格：没样本的桶也在，steps / heartRate 为 nil 而不是 0")
    func fullGridWithNilForEmptyBuckets() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone])
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        await fake.setBucketStatistics([from: 120, from.addingTimeInterval(600): 0], for: .stepCount)
        await fake.setBucketStatistics([from.addingTimeInterval(600): 72.5], for: .heartRate)

        let buckets = try await source.intradayBuckets(from: from, to: from.addingTimeInterval(15 * 60))

        #expect(buckets.count == 3)
        #expect(buckets[0] == ActivityBucket(start: from, steps: 120, heartRate: nil))
        #expect(buckets[1] == ActivityBucket(start: from.addingTimeInterval(300), steps: nil, heartRate: nil))
        #expect(buckets[2] == ActivityBucket(start: from.addingTimeInterval(600), steps: 0, heartRate: 72.5))
    }

    @Test("心率没有手表来源时整列 nil、步数照常；区间倒置给空")
    func noWatchSourceLeavesHeartRateEmpty() async throws {
        let fake = FakeHealthQuerying(availableSources: [phone])
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        await fake.setBucketStatistics([from: 40], for: .stepCount)
        await fake.setBucketStatistics([from: 80], for: .heartRate)

        let buckets = try await source.intradayBuckets(from: from, to: from.addingTimeInterval(300))
        #expect(buckets == [ActivityBucket(start: from, steps: 40, heartRate: nil)])
        // 心率没来源：查询层根本不该被问。
        let calls = await fake.bucketStatisticsCalls
        #expect(calls.map(\.quantity) == [.stepCount])

        let empty = try await source.intradayBuckets(from: from, to: from)
        #expect(empty.isEmpty)
    }

    @Test("来源缓存未就绪照抛")
    func cacheNotReadyThrows() async {
        let source = HealthKitSource(querying: FakeHealthQuerying(availableSources: [watch]))
        await #expect(throws: HealthSourceError.sourceCacheNotReady) {
            _ = try await source.intradayBuckets(from: from, to: from.addingTimeInterval(300))
        }
    }

    @Test("统计表起点有亚秒抖动时仍按栅格归桶")
    func jitteredStartsSnapToGrid() {
        let buckets = HealthKitSource.assembleBuckets(
            from: from, to: from.addingTimeInterval(600), bucketLength: 300,
            steps: [from.addingTimeInterval(0.4): 10, from.addingTimeInterval(300.2): 20],
            heartRate: [from.addingTimeInterval(299.9): 60]
        )
        #expect(buckets == [
            ActivityBucket(start: from, steps: 10, heartRate: 60),
            ActivityBucket(start: from.addingTimeInterval(300), steps: 20, heartRate: nil),
        ])
    }
}
