import Foundation
import Testing
import VitalsCore
@testable import HealthKitSource

/// 规格 11.4 触发 1 的两道过滤（阶段 3 Task 11，承接清单第一节第 7 条）与年龄引擎的两个读数入口。
@Suite("睡眠观察者过滤与年龄输入读数")
struct WhoopSleepWriteTests {

    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let watch = SourceDescriptor(
        bundleIdentifier: "com.apple.health.A1B2C3D4-0000-1111-2222-333344445555", name: "Apple Watch",
        productType: "Watch7,5", deviceModel: "Watch"
    )
    private let whoop = SourceDescriptor(bundleIdentifier: SourceAllowlist.whoopBundle, name: "WHOOP")

    @Test("hasRecentWhoopSleepWrite：谓词只带 WHOOP 来源（sleepAnalysis 类别），不走来源缓存")
    func predicateOnlyAllowsWhoopSource() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, whoop])
        await fake.setLatestCategoryEnd(now.addingTimeInterval(-3600))
        let source = HealthKitSource(querying: fake)   // 不调 refreshSourceCache()

        #expect(try await source.hasRecentWhoopSleepWrite(within: 12 * 3600, now: now) == true)
        #expect(await fake.lastCategory == .sleepAnalysis)
        #expect(await fake.lastCategorySources?.map(\.bundleIdentifier) == ["com.whoop.iphone"])
        #expect(await fake.latestSampleEndCallCount == 1)
    }

    @Test("13 小时前的样本为 false；恰好 12 小时为 true；没有样本为 false")
    func endDateMustBeWithinWindow() async throws {
        let fake = FakeHealthQuerying(availableSources: [whoop])
        let source = HealthKitSource(querying: fake)

        await fake.setLatestCategoryEnd(now.addingTimeInterval(-13 * 3600))
        #expect(try await source.hasRecentWhoopSleepWrite(within: 12 * 3600, now: now) == false)
        await fake.setLatestCategoryEnd(now.addingTimeInterval(-12 * 3600))
        #expect(try await source.hasRecentWhoopSleepWrite(within: 12 * 3600, now: now) == true)
        await fake.setLatestCategoryEnd(nil)
        #expect(try await source.hasRecentWhoopSleepWrite(within: 12 * 3600, now: now) == false)
    }

    @Test("Apple Watch 来源的小睡不算：查询层只在 WHOOP 谓词下找样本，只有手表来源时查询层给 nil → false")
    func appleWatchNapDoesNotCount() async throws {
        // 真实 HealthKit 下谓词只匹配 WHOOP 写的样本；假查询层模拟「只有手表写过睡眠」= WHOOP 谓词下没有样本。
        let fake = FakeHealthQuerying(availableSources: [watch])
        await fake.setLatestCategoryEnd(nil)
        let source = HealthKitSource(querying: fake)
        #expect(try await source.hasRecentWhoopSleepWrite(within: 12 * 3600, now: now) == false)
        #expect(await fake.lastCategorySources?.map(\.bundleIdentifier) == ["com.whoop.iphone"])
    }

    @Test("vo2MaxSamples：只查手表来源、区间原样传给查询层；没有手表来源时空数组且不查")
    func vo2MaxSamplesUseWatchSourcesAndRange() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, whoop])
        let samples = [(date: now.addingTimeInterval(-86_400), value: 44.5), (date: now, value: 45.0)]
        await fake.setSamples(samples)
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()

        let from = now.addingTimeInterval(-60 * 86_400)
        let result = try await source.vo2MaxSamples(from: from, to: now)
        #expect(result.map(\.value) == [44.5, 45.0])
        #expect(await fake.lastSamplesQuantity == .vo2Max)
        #expect(await fake.lastSamplesRange == from..<now)
        #expect(await fake.lastSamplesSources == [watch])

        let phoneOnly = FakeHealthQuerying(availableSources: [SourceDescriptor(
            bundleIdentifier: "com.apple.health.PHONE", name: "iPhone", productType: "iPhone17,1", deviceModel: "iPhone"
        )])
        await phoneOnly.setSamples(samples)
        let noWatch = HealthKitSource(querying: phoneOnly)
        try await noWatch.refreshSourceCache()
        #expect(try await noWatch.vo2MaxSamples(from: from, to: now).isEmpty)
        #expect(await phoneOnly.lastSamplesQuantity == nil)
    }

    @Test("workoutsEndedAfter：只给 end ∈ (date, now] 的已结束锻炼，按结束时刻升序")
    func workoutsEndedAfterFiltersByEnd() async throws {
        func workout(_ id: String, endOffset: TimeInterval) -> WorkoutRecord {
            WorkoutRecord(
                workoutID: WorkoutID(id), start: now.addingTimeInterval(endOffset - 1800), end: now.addingTimeInterval(endOffset),
                sport: "running", strain: nil, zoneDurations: [], source: .appleWatch
            )
        }
        let fake = FakeHealthQuerying(
            availableSources: [watch],
            workoutRecords: [workout("late", endOffset: -600), workout("early", endOffset: -7_200), workout("boundary", endOffset: -10_800), workout("future", endOffset: 60)]
        )
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        let ended = try await source.workoutsEndedAfter(now.addingTimeInterval(-10_800), until: now)
        #expect(ended.map(\.workoutID.rawValue) == ["early", "late"])
    }
}
