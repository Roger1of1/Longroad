import Foundation
import Testing
import VitalsCore
@testable import HealthKitSource

/// 阶段 7 Task 4：`appleDaily` 的五个补充字段（只落库、不进引擎）——来源白名单、与心率桶数共用一次查询、出错隔离。
@Suite("Apple 日聚合：补充字段")
struct AppleDailySupplementTests {

    private let watch = SourceDescriptor(
        bundleIdentifier: "com.apple.health.A1B2C3D4-0000-1111-2222-333344445555", name: "Roger 的 Apple Watch",
        productType: "Watch7,5", deviceModel: "Watch"
    )
    private let phone = SourceDescriptor(
        bundleIdentifier: "com.apple.health.F0E1D2C3-4444-5555-6666-777788889999", name: "Roger 的 iPhone",
        productType: "iPhone17,1", deviceModel: "iPhone"
    )
    private let whoop = SourceDescriptor(bundleIdentifier: "com.whoop.iphone", name: "WHOOP")
    private let thirdParty = SourceDescriptor(bundleIdentifier: "com.example.fitness", name: "Some App")
    private let healthApp = SourceDescriptor(bundleIdentifier: "com.apple.Health", name: "Health")

    private let window = Date(timeIntervalSince1970: 7 * 3600)..<Date(timeIntervalSince1970: 23 * 3600)
    private let fetchedAt = Date(timeIntervalSince1970: 31 * 3600)

    private func bucket(_ index: Int) -> Date {
        window.lowerBound.addingTimeInterval(Double(index) * HealthKitSource.heartRateBucketLength)
    }

    @Test("步行心率、心率恢复与推动次数只收手表来源：iPhone、健康 app 手记、第三方 app、WHOOP 都不收")
    func supplementaryQuantitiesAreWatchOnly() async throws {
        for quantity in HealthQuantity.allCases where quantity.isSupplementary {
            for category in SourceCategory.allCases {
                #expect(SourceAllowlist.isAllowed(category, for: quantity) == (category == .appleWatch), "\(quantity) \(category)")
            }
        }
        let fake = FakeHealthQuerying(availableSources: [watch, phone, whoop, thirdParty, healthApp])
        await fake.setAverage(104, for: .walkingHeartRateAverage)
        await fake.setAverage(31, for: .heartRateRecoveryOneMinute)
        await fake.setSum(1_250, for: .pushCount)
        await fake.setSum(520, for: .activeEnergyBurned)
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()

        let record = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: fetchedAt)

        let bySource = await fake.allowedSourcesByQuantity
        #expect(bySource[.walkingHeartRateAverage] == [watch])
        #expect(bySource[.heartRateRecoveryOneMinute] == [watch])
        #expect(bySource[.pushCount] == [watch])
        #expect(await fake.sumRangeByQuantity[.pushCount] == window)
        #expect(record.walkingHeartRateAverage == 104)
        #expect(record.heartRateRecovery == 31)
        #expect(record.pushCount == 1_250)
        // 车道 I T33b（裁定 R-P7-I24）：白天负荷 = 窗内手表来源的活动能量总和。
        #expect(bySource[.activeEnergyBurned] == [watch])
        #expect(await fake.sumRangeByQuantity[.activeEnergyBurned] == window)
        #expect(record.daytimeLoad == 520)
    }

    @Test("零步心率与 heartSampleCount 同一次心率桶查询：心率只查一次，另查一张同窗、同 5 分钟栅格、手表加 iPhone 来源的步数桶表")
    func zeroStepSharesTheHeartRateBucketQuery() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone, whoop])
        // 30 个桶有心率：前 26 个没有步数样本（静坐），后 4 个在走路。
        await fake.setBucketStatistics(
            Dictionary(uniqueKeysWithValues: (0..<30).map { (bucket($0), $0 < 26 ? 61.0 : 105.0) }), for: .heartRate
        )
        await fake.setBucketStatistics(Dictionary(uniqueKeysWithValues: (26..<30).map { (bucket($0), 480.0) }), for: .stepCount)
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()

        let record = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: fetchedAt)

        let calls = await fake.bucketStatisticsCalls
        let heartCalls = calls.filter { $0.quantity == .heartRate }
        let stepCalls = calls.filter { $0.quantity == .stepCount }
        #expect(heartCalls.count == 1, "心率桶表只查一次，桶数与零步心率共用")
        try #require(stepCalls.count == 1)
        #expect(stepCalls[0].range == window)
        #expect(stepCalls[0].bucketLength == HealthKitSource.heartRateBucketLength)
        #expect(stepCalls[0].sources == [watch, phone])
        #expect(record.heartSampleCount == 30)
        #expect(record.zeroStepBucketCount == 26)
        #expect(record.zeroStepHeartRate == 61)
    }

    @Test("没有手表来源：五个补充字段都是 nil（零步桶数也是 nil，不是 0），不查步数桶")
    func noWatchMeansNoSupplement() async throws {
        let fake = FakeHealthQuerying(availableSources: [phone, whoop])
        await fake.setAverage(104, for: .walkingHeartRateAverage)
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()

        let record = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: fetchedAt)

        #expect(record.zeroStepHeartRate == nil)
        #expect(record.zeroStepBucketCount == nil)
        #expect(record.walkingHeartRateAverage == nil)
        #expect(record.heartRateRecovery == nil)
        #expect(record.pushCount == nil)
        #expect(await fake.bucketStatisticsCalls.isEmpty)
    }

    @Test("有手表来源但窗内一个零步桶都没有：零步桶数是 0、中位数 nil（读到了但没有 ≠ 读不到）")
    func watchWithoutRestingBucketsRecordsZero() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone])
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()

        let record = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: fetchedAt)

        #expect(record.zeroStepBucketCount == 0)
        #expect(record.zeroStepHeartRate == nil)
    }

    @Test("补充字段的查询出错只让自己为 nil，原有六个量照常、整条不抛（裁定 R-P7-G3）")
    func supplementaryFailuresAreIsolated() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone], latest: 41.5)
        await fake.setSum(8_123, for: .stepCount)
        await fake.setAverage(1.3, for: .walkingSpeed)
        await fake.setHeartBucketCount(140, from: window.lowerBound)
        await fake.setAverageError(FakeQueryFailure(message: "walking"), for: .walkingHeartRateAverage)
        await fake.setAverageError(FakeQueryFailure(message: "recovery"), for: .heartRateRecoveryOneMinute)
        await fake.setSumError(FakeQueryFailure(message: "push"), for: .pushCount)
        await fake.setSumError(FakeQueryFailure(message: "energy"), for: .activeEnergyBurned)
        await fake.setBucketStatisticsError(FakeQueryFailure(message: "steps buckets"), for: .stepCount)
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()

        let record = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: fetchedAt)

        #expect(record.steps == 8_123)
        #expect(record.walkingSpeed == 1.3)
        #expect(record.vo2Max == 41.5)
        #expect(record.heartSampleCount == 140)
        #expect(record.walkingHeartRateAverage == nil)
        #expect(record.heartRateRecovery == nil)
        #expect(record.daytimeLoad == nil, "活动能量出错同补充字段，只让自己为 nil")
        #expect(record.pushCount == nil)
        #expect(record.zeroStepHeartRate == nil)
        #expect(record.zeroStepBucketCount == nil, "步数桶读不到：分不出零步与没数据")
    }

    @Test("补充字段的查询撞上锁屏照样整条抛 protectedDataUnavailable（整条留到解锁后再读）")
    func lockedSupplementaryQueryPropagates() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone])
        await fake.setAverageError(HealthSourceError.protectedDataUnavailable, for: .heartRateRecoveryOneMinute)
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()

        await #expect(throws: HealthSourceError.protectedDataUnavailable) {
            _ = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: fetchedAt)
        }
    }

    @Test("补充量的来源枚举出错（升级后还没弹过授权页）：按没有来源，来源缓存照常刷新、原有的量照常；原有的量出错照抛")
    func supplementarySourceEnumerationFailureIsIsolated() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone])
        for quantity in HealthQuantity.allCases where quantity.isSupplementary {
            await fake.setSourcesError(FakeQueryFailure(message: "authorizationNotDetermined"), for: quantity)
        }
        await fake.setAverage(104, for: .walkingHeartRateAverage)
        await fake.setSum(8_000, for: .stepCount)
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()

        let record = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: fetchedAt)
        #expect(record.steps == 8_000)
        #expect(record.walkingHeartRateAverage == nil)
        #expect(await fake.allowedSourcesByQuantity[.walkingHeartRateAverage] == nil, "没有来源就不发查询")

        let broken = FakeHealthQuerying(availableSources: [watch, phone])
        await broken.setSourcesError(FakeQueryFailure(message: "steps"), for: .stepCount)
        await #expect(throws: FakeQueryFailure(message: "steps")) {
            try await HealthKitSource(querying: broken).refreshSourceCache()
        }
        let locked = FakeHealthQuerying(availableSources: [watch, phone])
        await locked.setSourcesError(HealthSourceError.protectedDataUnavailable, for: .pushCount)
        await #expect(throws: HealthSourceError.protectedDataUnavailable) {
            try await HealthKitSource(querying: locked).refreshSourceCache()
        }
    }

    @Test("诊断报告的 HealthKit 来源节带上三个新量：只写分类、收不收与有样本的天数，不写数值")
    func sourceReportListsSupplementaryQuantitiesWithoutValues() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone])
        await fake.setBucketStatistics([window.lowerBound: 97], for: .walkingHeartRateAverage)
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()

        let rows = try await source.sourceReport(now: window.upperBound, days: 7)

        for quantity in HealthQuantity.allCases where quantity.isSupplementary {
            let quantityRows = rows.filter { $0.quantity == quantity }
            #expect(quantityRows.map(\.category) == [.appleWatch, .iPhone], "\(quantity)")
            #expect(quantityRows.map(\.isAllowed) == [true, false], "\(quantity)")
        }
        let walking = try #require(rows.first { $0.quantity == .walkingHeartRateAverage && $0.category == .appleWatch })
        #expect(walking.daysWithSamples == 1)
        #expect(!walking.logLine.contains("97"), "只有天数，没有样本值")
    }

    @Test("白天 RMSSD（规格 4.2「日间 HRV 只记录」）：窗内样本的中位数与个数；本系统没有这个类型两者都 nil；有类型没样本个数 0；出错按缺失，锁屏照抛")
    func daytimeRMSSDIsRecorded() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone])
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()

        let unsupported = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: fetchedAt)
        #expect(unsupported.daytimeRMSSD == nil && unsupported.daytimeRMSSDSampleCount == nil)

        var samples: [(date: Date, value: Double)] = []
        for (index, value) in [38.0, 52, 44, 61].enumerated() {
            samples.append((date: bucket(index * 12), value: value))
        }
        samples.append((date: window.upperBound.addingTimeInterval(600), value: 90))
        await fake.setRMSSD(samples)
        let recorded = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: fetchedAt)
        #expect(recorded.daytimeRMSSD == 48, "窗内四个样本的中位数；窗外那个不算")
        #expect(recorded.daytimeRMSSDSampleCount == 4)

        await fake.setRMSSD([])
        let empty = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: fetchedAt)
        #expect(empty.daytimeRMSSD == nil && empty.daytimeRMSSDSampleCount == 0)

        await fake.setRMSSD(samples, error: FakeQueryFailure(message: "boom"))
        let failed = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: fetchedAt)
        #expect(failed.daytimeRMSSD == nil && failed.daytimeRMSSDSampleCount == nil)

        await fake.setRMSSD(samples, error: HealthSourceError.protectedDataUnavailable)
        await #expect(throws: HealthSourceError.protectedDataUnavailable) {
            _ = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: fetchedAt)
        }
    }
}
