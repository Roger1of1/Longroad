import Foundation
import Testing
import VitalsCore
@testable import HealthKitSource

/// 假查询层 `FakeHealthQuerying` 在同目录的 `FakeHealthQuerying.swift`（Task 16 提到文件级，与 `AppleDailyTests` 共用）。
@Suite("日聚合与来源过滤")
struct DailyAggregateTests {

    private let watch = SourceDescriptor(
        bundleIdentifier: "com.apple.health.A1B2C3D4-0000-1111-2222-333344445555",
        name: "Roger 的 Apple Watch"
    )
    private let phone = SourceDescriptor(bundleIdentifier: "com.apple.Health", name: "iPhone")
    private let whoop = SourceDescriptor(bundleIdentifier: "com.whoop.iphone", name: "WHOOP")

    @Test("步数查询把 WHOOP 排除在允许来源之外")
    func stepsExcludeWhoopSource() async throws {
        let fake = FakeHealthQuerying(
            availableSources: [watch, phone, whoop],
            dailyValues: [Date(timeIntervalSince1970: 0): 8123]
        )
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        _ = try await source.dailySteps(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 86400)
        )

        let allowed = await fake.lastAllowedSources
        #expect(allowed.contains(watch))
        #expect(allowed.contains(phone))
        #expect(!allowed.contains(whoop))
    }

    @Test("步速查询只允许 iPhone")
    func walkingSpeedOnlyFromPhone() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone, whoop], latest: 1.32)
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        _ = try await source.latestWalkingSpeed(on: Date(timeIntervalSince1970: 0))

        let allowed = await fake.lastAllowedSources
        #expect(allowed == [phone])
    }

    @Test("检测到 WHOOP 写步数时返回 true，供 UI 提示用户关闭")
    func detectsWhoopStepWrites() async throws {
        // 正例明确构造成「WHOOP 只出现在步数来源里」，与下面的负例区分开，
        // 避免退化成「随便哪个量出现 WHOOP 都算」。
        var withWhoopSources: [HealthQuantity: [SourceDescriptor]] = [:]
        for quantity in HealthQuantity.allCases {
            withWhoopSources[quantity] = quantity == .stepCount ? [watch, phone, whoop] : [watch, phone]
        }
        let withWhoop = FakeHealthQuerying(sourcesByQuantity: withWhoopSources)
        let sourceA = HealthKitSource(querying: withWhoop)
        try await sourceA.refreshSourceCache()
        #expect(try await sourceA.hasWhoopStepWrites())

        let withoutWhoop = FakeHealthQuerying(availableSources: [watch, phone])
        let sourceB = HealthKitSource(querying: withoutWhoop)
        try await sourceB.refreshSourceCache()
        #expect(!(try await sourceB.hasWhoopStepWrites()))
    }

    @Test("WHOOP 只写静息心率、没写步数时，不应被误判为步数写入（修复轮次 1）")
    func doesNotFlagWhoopStepWritesWhenWhoopOnlyInOtherQuantity() async throws {
        // 规格 4.5：WHOOP 本来就每天写一条睡眠期静息心率。这份来源集合只在
        // .restingHeartRate 里放 whoop，.stepCount（以及其它量）里完全没有它 ——
        // 如果实现仍然用「全部量的并集」判断，这里会被误报成 true。
        var sourcesByQuantity: [HealthQuantity: [SourceDescriptor]] = [:]
        for quantity in HealthQuantity.allCases {
            sourcesByQuantity[quantity] = quantity == .restingHeartRate ? [watch, whoop] : [watch, phone]
        }
        let fake = FakeHealthQuerying(sourcesByQuantity: sourcesByQuantity)
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        #expect(!(try await source.hasWhoopStepWrites()))
    }

    @Test("来源缓存刷新后才查询，避免每次查都枚举一遍")
    func cachesSources() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone], dailyValues: [:])
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        _ = try await source.dailySteps(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 86400)
        )
        _ = try await source.dailySteps(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 86400)
        )
        #expect(await fake.dailySumCallCount == 2)
    }

    @Test("未刷新缓存就查询会抛出，防止悄悄拿到未过滤的数据")
    func requiresCacheBeforeQuery() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone])
        let source = HealthKitSource(querying: fake)
        await #expect(throws: HealthSourceError.sourceCacheNotReady) {
            _ = try await source.dailySteps(
                from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 86400)
            )
        }
    }

    @Test("锻炼查询只允许 Apple Watch 来源")
    func workoutsOnlyFromWatch() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone, whoop], workoutRecords: [])
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        _ = try await source.appleWorkouts(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 86400)
        )
        let allowed = await fake.lastAllowedSources
        #expect(allowed == [watch])
    }

    @Test("没有任何允许的来源时返回空结果而不是崩")
    func noAllowedSourcesYieldsEmpty() async throws {
        let fake = FakeHealthQuerying(
            availableSources: [whoop], dailyValues: [Date(timeIntervalSince1970: 0): 9999]
        )
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        let steps = try await source.dailySteps(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 86400)
        )
        #expect(steps.isEmpty)
        #expect(await fake.dailySumCallCount == 0)
    }
}
