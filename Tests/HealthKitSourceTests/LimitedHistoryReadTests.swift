import Foundation
import Testing
import VitalsCore
@testable import HealthKitSource

/// 有限历史（iOS 27，裁定 R-P7-I17）在 HealthKit 一侧：窗起点早于界的日聚合不读、抛 `beforeAuthorizedHistory`；Apple 夜只出入睡在
/// 「界 + 并段间隙」之后的，跨界的那一夜不出；界的查询出错按完整历史读（锁屏照抛），公开的查询原样抛给回填。
@Suite("HealthKit：有限历史（iOS 27，R-P7-I17）")
struct LimitedHistoryReadTests {

    private static let watch = SourceDescriptor(
        bundleIdentifier: "com.apple.health.A1B2C3D4", name: "Apple Watch", productType: "Watch7,1", deviceModel: "Watch"
    )
    private static let phone = SourceDescriptor(
        bundleIdentifier: "com.apple.health.E5F6", name: "iPhone", productType: "iPhone17,1", deviceModel: "iPhone"
    )

    private static func h(_ hours: Double) -> Date { Date(timeIntervalSince1970: hours * 3600) }

    /// 06:30 起床到 23:00 入睡的白天窗口。
    private static let window = h(6.5)..<h(23)

    private func dailySource(limit: Date?, error: (any Error)? = nil) async throws -> (HealthKitSource, FakeHealthQuerying) {
        let fake = FakeHealthQuerying(availableSources: [Self.watch, Self.phone])
        await fake.setSum(8_123, for: .stepCount)
        await fake.setEarliestAuthorized(limit, error: error)
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        return (source, fake)
    }

    @Test("日聚合：窗起点早于界（含跨着界的窗）→ 不发任何查询、抛 beforeAuthorizedHistory——半截的白天不当数")
    func dailyBeforeLimitIsRefused() async throws {
        for limit in [Self.h(12), Self.h(30)] {
            let (source, fake) = try await dailySource(limit: limit)
            await #expect(throws: HealthSourceError.beforeAuthorizedHistory) {
                _ = try await source.appleDaily(for: CycleID("1"), window: Self.window, fetchedAt: Self.h(31))
            }
            #expect(await fake.sumCallCount == 0)
            #expect(await fake.bucketStatisticsCalls.isEmpty)
        }
    }

    @Test("日聚合：窗起点正好在界上、在界之后、或完整历史（nil）→ 照常读，每次读先查一次界")
    func dailyAtOrAfterLimitReads() async throws {
        for limit in [Self.h(6.5), Self.h(0), nil] as [Date?] {
            let (source, fake) = try await dailySource(limit: limit)
            let record = try await source.appleDaily(for: CycleID("1"), window: Self.window, fetchedAt: Self.h(31))
            #expect(record.steps == 8_123)
            #expect(await fake.earliestAuthorizedCallCount == 1)
        }
    }

    @Test("界的查询出错：日聚合遇锁屏照抛（整条留到下次），遇别的错误按完整历史读（不让每天的日聚合跟着失败）；公开的查询原样抛（回填据此分开「放开了」与「这次没查到」）")
    func limitQueryErrors() async throws {
        let (locked, _) = try await dailySource(limit: nil, error: HealthSourceError.protectedDataUnavailable)
        await #expect(throws: HealthSourceError.protectedDataUnavailable) {
            _ = try await locked.appleDaily(for: CycleID("1"), window: Self.window, fetchedAt: Self.h(31))
        }

        let (failing, _) = try await dailySource(limit: nil, error: FakeQueryFailure(message: "boom"))
        let record = try await failing.appleDaily(for: CycleID("1"), window: Self.window, fetchedAt: Self.h(31))
        #expect(record.steps == 8_123)
        await #expect(throws: FakeQueryFailure(message: "boom")) {
            _ = try await failing.earliestAuthorizedDate()
        }

        let (limited, _) = try await dailySource(limit: Self.h(3))
        #expect(try await limited.earliestAuthorizedDate() == Self.h(3))
    }

    /// 两夜：第 0 夜 1970-01-01 23:00 → 次日 07:00，第 1 夜同形、晚 24 小时。
    private static let twoNights: [SleepStageSample] = [0.0, 24.0].flatMap { shift in
        [
            SleepStageSample(stage: .asleepCore, start: h(23 + shift), end: h(24.5 + shift), timezoneOffset: 0, sourceProductType: "Watch7,1"),
            SleepStageSample(stage: .asleepDeep, start: h(24.5 + shift), end: h(25.5 + shift), timezoneOffset: 0, sourceProductType: "Watch7,1"),
            SleepStageSample(stage: .asleepREM, start: h(25.5 + shift), end: h(27 + shift), timezoneOffset: 0, sourceProductType: "Watch7,1"),
            SleepStageSample(stage: .asleepCore, start: h(27 + shift), end: h(31 + shift), timezoneOffset: 0, sourceProductType: "Watch7,1"),
        ]
    }

    @Test("Apple 夜：界落在第 0 夜里 → 那一夜不出（读得到的只是后半夜，不当成一夜短觉）；「从现在起」授权（界在白天）→ 当晚的夜照出；入睡在「界 + 并段间隙」之内的夜不出；界晚于整个区间 → 一夜不出、不报错")
    func nightsBeforeLimitPlusGapAreDropped() async throws {
        let fake = NightFakeQuerying(
            quantitySources: [Self.watch], sleepSources: [Self.watch], stages: Self.twoNights,
            buckets: [:], samplesByQuantity: [:], rmssd: nil
        )
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        func onsets() async throws -> [Date] {
            try await source.appleNights(from: Self.h(0), to: Self.h(72), now: Self.h(60)).map(\.main.start)
        }

        #expect(try await onsets() == [Self.h(23), Self.h(47)], "完整历史：两夜都出")

        // 界 = 第 0 夜 02:00：读得到的是 01:30 之后的 5.5 小时（REM + Core），不挡掉就会被合成一夜。
        await fake.setEarliestAuthorized(Self.h(26))
        #expect(try await onsets() == [Self.h(47)])
        #expect(try #require(await fake.lastSleepRange).from == Self.h(-18), "分期照旧往前多读一个回看长度（界之前的 HealthKit 自己挡掉）")

        // 「从现在起」：界 = 第 0 天 15:00，当晚 23:00 入睡的夜每个样本都在界后。
        await fake.setEarliestAuthorized(Self.h(15))
        #expect(try await onsets() == [Self.h(23), Self.h(47)])

        // 界 = 第 0 天 22:00：入睡在界后 90 分钟之内（23:00），之前可能还有被挡掉、本该并进来的样本 → 不出。
        await fake.setEarliestAuthorized(Self.h(22))
        #expect(HealthKitSource.authorizedHistoryNightMargin == SleepSessionBuilder.maximumGap)
        #expect(try await onsets() == [Self.h(47)])

        await fake.setEarliestAuthorized(Self.h(70))
        #expect(try await onsets().isEmpty)
    }
}

#if canImport(HealthKit)
/// iOS 27 的心率区间（`HKWorkout.zoneGroupsByType[heartRate]`）→ `WorkoutRecord.zoneDurations` 的下标口径（规格 8.2 动作 D）。
/// 读区间本身要 Xcode 27 的 SDK；下标换算是纯函数，现在就钉住。
@Suite("HealthKit：iOS 27 心率区间的下标口径")
struct AppleZoneDurationTests {

    @Test("Apple 的第 k 区（index k − 1）进下标 k，下标 0（WHOOP 的「低于区间 1」）记 0；输入顺序无关")
    func appleZonesMapToWhoopIndices() {
        let zones = [(index: 4, seconds: 50.0), (index: 0, seconds: 900.0), (index: 2, seconds: 600.0),
                     (index: 1, seconds: 700.0), (index: 3, seconds: 250.0)]
        #expect(HealthKitQuerying.appleZoneDurations(zones) == [0, 900, 700, 600, 250, 50])
    }

    @Test("对不上口径就当没有区间（动作 D 回退 WHOOP）：不是恰好 5 个、编号重复或越界、时长为负或非有限")
    func malformedZoneGroupsAreDropped() {
        let five = (0..<5).map { (index: $0, seconds: 60.0) }
        #expect(HealthKitQuerying.appleZoneDurations(five) == [0, 60, 60, 60, 60, 60])
        #expect(HealthKitQuerying.appleZoneDurations(Array(five.prefix(4))).isEmpty)
        #expect(HealthKitQuerying.appleZoneDurations(five + [(index: 5, seconds: 60)]).isEmpty)
        #expect(HealthKitQuerying.appleZoneDurations(five.map { (index: $0.index == 4 ? 3 : $0.index, seconds: $0.seconds) }).isEmpty)
        #expect(HealthKitQuerying.appleZoneDurations(five.map { (index: $0.index + 1, seconds: $0.seconds) }).isEmpty)
        #expect(HealthKitQuerying.appleZoneDurations(five.map { (index: $0.index, seconds: $0.index == 2 ? -1 : $0.seconds) }).isEmpty)
        #expect(HealthKitQuerying.appleZoneDurations(five.map { (index: $0.index, seconds: $0.index == 2 ? .nan : $0.seconds) }).isEmpty)
        #expect(HealthKitQuerying.appleZoneDurations([]).isEmpty)
    }
}
#endif
