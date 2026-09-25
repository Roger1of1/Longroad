import Foundation
import Testing
import VitalsCore
@testable import HealthKitSource

/// `HealthKitSource.appleDaily(for:window:fetchedAt:)`（含它内部的心率桶计数 `heartSampleBucketCount(from:to:)`）。
///
/// 每条测试都对着假查询层**实际收到的参数**断言（量、区间、桶长、来源），而不是只看返回值——
/// 五个量各走不同的来源白名单与不同的查询方法，传错任何一个都必须红。
@Suite("Apple 日聚合")
struct AppleDailyTests {

    private let watch = SourceDescriptor(
        bundleIdentifier: "com.apple.health.A1B2C3D4-0000-1111-2222-333344445555",
        name: "Roger 的 Apple Watch", productType: "Watch7,5", deviceModel: "Watch"
    )
    private let phone = SourceDescriptor(
        bundleIdentifier: "com.apple.health.F0E1D2C3-4444-5555-6666-777788889999", name: "Roger 的 iPhone",
        productType: "iPhone17,1", deviceModel: "iPhone"
    )
    private let whoop = SourceDescriptor(bundleIdentifier: "com.whoop.iphone", name: "WHOOP")

    /// 06:30 起床到 23:00 入睡的白天窗口（epoch 小时数，UTC）。
    private let window = Date(timeIntervalSince1970: 6.5 * 3600)..<Date(timeIntervalSince1970: 23 * 3600)
    private let fetchedAt = Date(timeIntervalSince1970: 31 * 3600)

    @Test("五个量各自走各自的来源白名单：心率与 VO2 max 只有手表，步速只有手机，步数手表加手机")
    func eachQuantityUsesItsOwnAllowlist() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone, whoop])
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()

        _ = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: fetchedAt)

        let bySource = await fake.allowedSourcesByQuantity
        #expect(bySource[.heartRate] == [watch])
        #expect(bySource[.vo2Max] == [watch])
        #expect(bySource[.walkingSpeed] == [phone])
        #expect(bySource[.appleStandTime] == [watch])
        let stepSources = try #require(bySource[.stepCount])
        #expect(stepSources.contains(watch))
        #expect(stepSources.contains(phone))
        #expect(!stepSources.contains(whoop))
    }

    @Test("心率按窗口区间、5 分钟桶计数；步速均值按窗口区间；VO2 max 按窗口起点那一天")
    func heartBucketsUseWindowAndFiveMinuteBuckets() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone])
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()

        _ = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: fetchedAt)

        let heartCalls = await fake.bucketStatisticsCalls.filter { $0.quantity == .heartRate }
        try #require(heartCalls.count == 1)
        #expect(heartCalls[0].range == window)
        // 规格 4.5：白天心率一律按 5 分钟桶聚合；R-16-1：120 桶 = 10 小时。
        #expect(HealthKitSource.heartRateBucketLength == 5 * 60)
        #expect(heartCalls[0].bucketLength == HealthKitSource.heartRateBucketLength)
        #expect(await fake.lastAverageRange == window)
        #expect(await fake.lastLatestDay == window.lowerBound)
        // 步数与站立的总和也按窗口区间求。
        #expect(await fake.sumRangeByQuantity[.stepCount] == window)
        #expect(await fake.sumRangeByQuantity[.appleStandTime] == window)
    }

    @Test("五个字段分别来自五个查询：步数与站立取窗口总和、站立分钟换算成小时、步速取均值、VO2 max 取当日最新、心率取桶数")
    func aggregatesEachFieldFromItsOwnQuery() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone], latest: 41.5)
        // 窗口总和：步数 8123，站立 450 分钟。
        await fake.setSum(8123, for: .stepCount)
        await fake.setSum(450, for: .appleStandTime)
        await fake.setAverage(1.32, for: .walkingSpeed)
        await fake.setHeartBucketCount(132, from: window.lowerBound)
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()

        let record = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: fetchedAt)

        #expect(record.cycleID == CycleID("1"))
        #expect(record.windowStart == window.lowerBound)
        #expect(record.windowEnd == window.upperBound)
        #expect(record.fetchedAt == fetchedAt)
        #expect(record.steps == 8123)
        // R-16-2：450 分钟 = 7.5 小时的连续值。把站立错拿成步数桶会得到 8123 / 60，把分钟当小时会得到 450。
        #expect(record.standHours == 7.5)
        #expect(record.walkingSpeed == 1.32)
        #expect(record.vo2Max == 41.5)
        #expect(record.heartSampleCount == 132)
    }

    @Test("没有 Apple Watch 来源时心率桶数是 nil 而不是 0，且不发起计数查询")
    func missingWatchSourceYieldsNilHeartBucketsNotZero() async throws {
        // 承接清单第二节隐患 1：nil = 读不到，0 = 读到了但没有。假对象对 .heartRate 的默认
        // 桶表是空的（0 个桶），所以「压成 0」的实现会返回 0 而不是 nil，这条会红。
        let fake = FakeHealthQuerying(availableSources: [phone, whoop])
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()

        let record = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: fetchedAt)

        #expect(record.heartSampleCount == nil)
        #expect(await fake.bucketStatisticsCalls.isEmpty)
    }

    @Test("有手表来源但窗口内一个桶都没有时心率桶数是 0，不是 nil")
    func watchPresentButNoSamplesYieldsZero() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone])
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()

        let record = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: fetchedAt)

        #expect(record.heartSampleCount == 0)
        #expect(await fake.bucketStatisticsCalls.filter { $0.quantity == .heartRate }.count == 1)
    }

    @Test("步数、站立、步速、VO2 max 没有任何数据时字段是 nil，不是 0")
    func emptyBucketsYieldNilNotZero() async throws {
        // 规格 4.4：缺失不插值。HealthKit 分不出「0 步」与「没数据」，按缺失处理。
        let fake = FakeHealthQuerying(availableSources: [watch, phone])
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()

        let record = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: fetchedAt)

        #expect(record.steps == nil)
        #expect(record.standHours == nil)
        #expect(record.walkingSpeed == nil)
        #expect(record.vo2Max == nil)
    }

    @Test("底层查询抛错时整体抛出，不吞成 nil —— 「读不到」要让编排器落 degraded 事件")
    func queryErrorsPropagate() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone])
        await fake.setBucketStatisticsError(FakeQueryFailure(message: "authorizationDenied"))
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()

        await #expect(throws: FakeQueryFailure(message: "authorizationDenied")) {
            _ = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: fetchedAt)
        }
    }

    @Test("几个查询同时抛错时浮出的是串行顺序里排最前的那个（步数先于站立、心率桶），并发不改变落进 degraded 事件的原因")
    func firstErrorInSerialOrderSurfaces() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone])
        await fake.setBucketStatisticsError(FakeQueryFailure(message: "heart"))
        await fake.setSumError(FakeQueryFailure(message: "stand"), for: .appleStandTime)
        await fake.setSumError(FakeQueryFailure(message: "steps"), for: .stepCount)
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()

        await #expect(throws: FakeQueryFailure(message: "steps")) {
            _ = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: fetchedAt)
        }
    }

    @Test("未刷新来源缓存就聚合会抛出，不会悄悄拿到未过滤的数据，也不发起任何查询")
    func requiresSourceCache() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone])
        let source = HealthKitSource(querying: fake)
        await #expect(throws: HealthSourceError.sourceCacheNotReady) {
            _ = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: fetchedAt)
        }
        #expect(await fake.sumCallCount == 0)
        #expect(await fake.bucketStatisticsCalls.isEmpty)
    }
}
