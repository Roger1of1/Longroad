import Foundation
import Testing
import VitalsCore
@testable import HealthKitSource

/// 实地核对 1：真机形态的来源（iPhone 与手表都是 `com.apple.health.<UUID>`）走完整条 `HealthKitSource` 路径，以及来源诊断
///（`sourceReport` / `reportRows`）——只给分类与计数，不带设备 UUID、第三方 app 名与健康数值。
@Suite("来源：真机形态与诊断")
struct SourceReportTests {

    private let watch = SourceDescriptor(
        bundleIdentifier: "com.apple.health.A1B2C3D4-0000-1111-2222-333344445555", name: "Roger 的 Apple Watch",
        productType: "Watch7,5", deviceModel: "Watch"
    )
    private let phone = SourceDescriptor(
        bundleIdentifier: "com.apple.health.F0E1D2C3-4444-5555-6666-777788889999", name: "Roger 的 iPhone",
        productType: "iPhone17,1", deviceModel: "iPhone"
    )
    private let whoop = SourceDescriptor(bundleIdentifier: "com.whoop.iphone", name: "WHOOP")
    private let window = Date(timeIntervalSince1970: 7 * 3600)..<Date(timeIntervalSince1970: 23 * 3600)

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

    @Test("真机形态：步速查询收到 iPhone 的来源、日聚合有步速；手表的量只收手表")
    func deviceShapedSourcesReachWalkingSpeed() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone, whoop])
        await fake.setAverage(1.28, for: .walkingSpeed)
        let source = HealthKitSource(querying: fake, calendar: utc)
        try await source.refreshSourceCache()

        let record = try await source.appleDaily(for: CycleID("1"), window: window, fetchedAt: Date(timeIntervalSince1970: 30 * 3600))

        // 修之前：两个来源都被判成手表，步速白名单（只收 iPhone）是空的，这里是 nil、查询收到的来源是 []。
        #expect(record.walkingSpeed == 1.28)
        let bySource = await fake.allowedSourcesByQuantity
        #expect(bySource[.walkingSpeed] == [phone])
        #expect(bySource[.stepCount] == [watch, phone])
        #expect(bySource[.appleStandTime] == [watch])
        #expect(bySource[.heartRate] == [watch])
        #expect(await fake.lastLatestDay != nil)
        #expect(bySource[.vo2Max] == [watch])
    }

    @Test("锻炼只查手表来源：iPhone 与 WHOOP 记录的锻炼都不收")
    func workoutsQueryWatchOnly() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone, whoop])
        let source = HealthKitSource(querying: fake, calendar: utc)
        try await source.refreshSourceCache()

        _ = try await source.appleWorkouts(from: window.lowerBound, to: window.upperBound)

        #expect(await fake.lastAllowedSources == [watch])
    }

    @Test("WHOOP 写步数的检测按来源分类，不看设备字段")
    func whoopStepWritesStillDetected() async throws {
        var byQuantity: [HealthQuantity: [SourceDescriptor]] = [:]
        for quantity in HealthQuantity.allCases {
            byQuantity[quantity] = quantity == .stepCount ? [watch, phone, whoop] : [watch, phone]
        }
        let withWhoop = HealthKitSource(querying: FakeHealthQuerying(sourcesByQuantity: byQuantity), calendar: utc)
        try await withWhoop.refreshSourceCache()
        #expect(try await withWhoop.hasWhoopStepWrites())

        let without = HealthKitSource(querying: FakeHealthQuerying(availableSources: [watch, phone]), calendar: utc)
        try await without.refreshSourceCache()
        let withoutWrites = try await without.hasWhoopStepWrites()
        #expect(!withoutWrites)
    }

    @Test("来源诊断：每量每来源一行，分类、白名单、设备字段与近 7 天有样本的天数；不带 UUID 与第三方 app 名")
    func sourceReportRows() async throws {
        let thirdParty = SourceDescriptor(
            bundleIdentifier: "com.example.fitness", name: "某健身 app", productType: nil, deviceModel: nil
        )
        var byQuantity: [HealthQuantity: [SourceDescriptor]] = [:]
        for quantity in HealthQuantity.allCases {
            byQuantity[quantity] = []
        }
        byQuantity[.walkingSpeed] = [phone, thirdParty]
        byQuantity[.heartRate] = [watch, whoop]
        let fake = FakeHealthQuerying(sourcesByQuantity: byQuantity)
        // 假查询层不按来源分：心率两个来源都读到 3 个有样本的日桶，步速都读到 7 个。
        let day: TimeInterval = 86_400
        await fake.setBucketStatistics(
            [Date(timeIntervalSince1970: 0): 1, Date(timeIntervalSince1970: day): 1, Date(timeIntervalSince1970: 2 * day): 1], for: .heartRate
        )
        await fake.setBucketStatistics(
            Dictionary(uniqueKeysWithValues: (0..<7).map { (Date(timeIntervalSince1970: Double($0) * day), 1.0) }), for: .walkingSpeed
        )
        let source = HealthKitSource(querying: fake, calendar: utc)
        try await source.refreshSourceCache()

        let now = Date(timeIntervalSince1970: 10 * day + 3600)
        let rows = try await source.sourceReport(now: now)

        #expect(rows == [
            HealthSourceReportRow(
                quantity: .walkingSpeed, source: "com.apple.health.<device>", category: .iPhone, isAllowed: true,
                productType: "iPhone17,1", deviceModel: "iPhone", daysWithSamples: 7
            ),
            HealthSourceReportRow(
                quantity: .walkingSpeed, source: "(third-party app)", category: .other, isAllowed: false,
                productType: nil, deviceModel: nil, daysWithSamples: 7
            ),
            HealthSourceReportRow(
                quantity: .heartRate, source: "com.apple.health.<device>", category: .appleWatch, isAllowed: true,
                productType: "Watch7,5", deviceModel: "Watch", daysWithSamples: 3
            ),
            HealthSourceReportRow(
                quantity: .heartRate, source: "com.whoop.iphone", category: .whoop, isAllowed: false,
                productType: nil, deviceModel: nil, daysWithSamples: 3
            ),
        ])
        // 每个来源单独一张日桶表：近 7 个当地日（今天在内）、24 小时一桶、来源只有它自己。
        let calls = await fake.bucketStatisticsCalls
        #expect(calls.count == 4)
        for call in calls {
            #expect(call.bucketLength == 86_400)
            #expect(call.range == Date(timeIntervalSince1970: 4 * day)..<now)
            #expect(call.sources.count == 1)
        }
        #expect(rows.allSatisfy { !$0.logLine.contains("A1B2C3D4") && !$0.logLine.contains("example") })
    }

    @Test("来源诊断：来源缓存没刷新时抛出，不给空表冒充「没有来源」")
    func sourceReportRequiresCache() async {
        let source = HealthKitSource(querying: FakeHealthQuerying(availableSources: [watch]), calendar: utc)
        await #expect(throws: HealthSourceError.sourceCacheNotReady) {
            _ = try await source.sourceReport(now: Date(timeIntervalSince1970: 0))
        }
    }
}
