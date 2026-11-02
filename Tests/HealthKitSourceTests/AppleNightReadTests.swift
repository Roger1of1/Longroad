import Foundation
import Testing
import VitalsCore
@testable import HealthKitSource

/// 阶段 7 车道 I Task 30：HealthKit 的 Apple 夜间读项——只读手表写的睡眠、夜间生理按主睡眠区间汇总、同步与换表的判定、
/// 来源白名单、来源枚举出错不拖垮刷新。
@Suite("Apple 夜间读项（车道 I Task 30）")
struct AppleNightReadTests {

    private static let watch = SourceDescriptor(
        bundleIdentifier: "com.apple.health.A1B2C3D4", name: "Apple Watch", productType: "Watch7,1", deviceModel: "Watch"
    )
    private static let phone = SourceDescriptor(
        bundleIdentifier: "com.apple.health.E5F6", name: "iPhone", productType: "iPhone17,1", deviceModel: "iPhone"
    )
    private static let whoop = SourceDescriptor(bundleIdentifier: "com.whoop.iphone", name: "WHOOP")

    private static func h(_ hours: Double) -> Date { Date(timeIntervalSince1970: hours * 3600) }

    /// 1970-01-01 23:00 入睡、次日 07:00 醒（与 `SleepSessionBuilderTests` 的典型夜同形）。
    private static let nightSamples: [SleepStageSample] = [
        SleepStageSample(stage: .asleepCore, start: h(23), end: h(24.5), timezoneOffset: 0, sourceProductType: "Watch7,1"),
        SleepStageSample(stage: .asleepDeep, start: h(24.5), end: h(25.5), timezoneOffset: 0, sourceProductType: "Watch7,1"),
        SleepStageSample(stage: .asleepREM, start: h(25.5), end: h(27), timezoneOffset: 0, sourceProductType: "Watch7,1"),
        SleepStageSample(stage: .awake, start: h(27), end: h(27.5), timezoneOffset: 0, sourceProductType: "Watch7,1"),
        SleepStageSample(stage: .asleepCore, start: h(27.5), end: h(31), timezoneOffset: 0, sourceProductType: "Watch7,1"),
    ]

    /// 睡眠区间里 20 个心率桶（每 20 分钟一个，50…69，都在 23:00–07:00 之内）+ 起床后 3 个桶（手表已同步）。
    private static func heartBuckets(synced: Bool) -> [Date: Double] {
        var buckets: [Date: Double] = [:]
        for index in 0..<20 { buckets[h(23).addingTimeInterval(Double(index) * 1_200)] = 50 + Double(index) }
        if synced {
            for index in 0..<3 { buckets[h(31.5).addingTimeInterval(Double(index) * 300)] = 80 }
        }
        return buckets
    }

    /// `rmssd` puts its values on the hours from 00:00; `rmssdSamples` gives the samples with their own times instead.
    private static func fake(
        synced: Bool = true, rmssd: [Double]? = nil, rmssdSamples: [(date: Date, value: Double)]? = nil
    ) -> NightFakeQuerying {
        NightFakeQuerying(
            quantitySources: [watch, phone, whoop],
            sleepSources: [watch, phone, whoop],
            stages: nightSamples,
            buckets: heartBuckets(synced: synced),
            samplesByQuantity: [
                .heartRateVariabilitySDNN: [(h(24), 40), (h(26), 60), (h(29), 50)],
                .respiratoryRate: [(h(24), 14), (h(28), 15)],
                .appleSleepingWristTemperature: [(h(31.2), 34.2)],
                .oxygenSaturation: [(h(25), 0.95), (h(29), 0.97)],
            ],
            rmssd: rmssdSamples ?? rmssd.map { values in values.enumerated().map { (date: h(24 + Double($0.offset)), value: $0.element) } }
        )
    }

    @Test("一夜：睡眠 RHR 取最低 2 个桶、SDNN 与呼吸率取中位、腕温前后放宽、SpO2 换百分数；周期号 aw-<锚点日>；手表型号入记录")
    func assemblesNight() async throws {
        let source = HealthKitSource(querying: Self.fake())
        try await source.refreshSourceCache()
        let nights = try await source.appleNights(from: Self.h(0), to: Self.h(48), now: Self.h(40))
        let night = try #require(nights.first)
        #expect(nights.count == 1)
        #expect(night.cycleID.rawValue == "aw-1970-01-01")
        #expect(night.main.start == Self.h(23) && night.main.end == Self.h(31))
        #expect(night.sleepRHR == 50.5)
        #expect(night.heartBucketCount == 20)
        #expect(night.hrvSDNN == 50 && night.sdnnSampleCount == 3)
        #expect(night.hrvRMSSD == nil && night.rmssdSampleCount == 0)
        #expect(night.respiratoryRate == 14.5)
        #expect(night.wristTemperatureCelsius == 34.2)
        #expect(night.spo2Percentage == 96)
        #expect(night.watchProductType == "Watch7,1")
        #expect(night.isSyncedAfterWake)
        #expect(night.fetchedAt == Self.h(40))
    }

    @Test("睡眠分期只收手表写的：iPhone 与 WHOOP 写的睡眠不进查询谓词")
    func sleepSourcesAreWatchOnly() async throws {
        let fake = Self.fake()
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        _ = try await source.appleNights(from: Self.h(0), to: Self.h(48), now: Self.h(40))
        #expect(await fake.lastSleepAllowedSources == [Self.watch])
        // 各夜间量走来源缓存（白名单：只收手表）。
        #expect(await fake.samplesSources[.heartRateVariabilitySDNN] == [Self.watch])
        #expect(await fake.samplesSources[.oxygenSaturation] == [Self.watch])
    }

    @Test("起床后没有手表心率（还没同步）→ isSyncedAfterWake 为 false；还没醒的夜不出")
    func pendingAndOngoing() async throws {
        let source = HealthKitSource(querying: Self.fake(synced: false))
        try await source.refreshSourceCache()
        let nights = try await source.appleNights(from: Self.h(0), to: Self.h(48), now: Self.h(33))
        #expect(nights.first?.isSyncedAfterWake == false)
        let early = try await source.appleNights(from: Self.h(0), to: Self.h(48), now: Self.h(30))
        #expect(early.isEmpty)
    }

    @Test("有 RMSSD（Series 12）：取中位、记样本数；RMSSD 与 SDNN 分开")
    func rmssdWhenAvailable() async throws {
        let source = HealthKitSource(querying: Self.fake(rmssd: [30, 42, 36]))
        try await source.refreshSourceCache()
        let night = try #require(try await source.appleNights(from: Self.h(0), to: Self.h(48), now: Self.h(40)).first)
        #expect(night.hrvRMSSD == 36 && night.rmssdSampleCount == 3)
        #expect(night.hrvSDNN == 50)
        // DQ-1: the three samples (00:00, 01:00, 02:00) lie in core, deep and REM stages.
        #expect(night.quality?.asleepRMSSD == AppleNightQuality.AsleepRMSSD(median: 36, sampleCount: 3))
    }

    @Test("DQ-1: the read records the RMSSD over asleep stages, by each sample's midpoint, from the same RMSSD query; hrvRMSSD and its count stay the whole main sleep's")
    func recordsAsleepRMSSD() async throws {
        let minute: TimeInterval = 60
        let intervals: [(start: Date, end: Date, value: Double)] = [
            (Self.h(23.5), Self.h(23.5) + minute, 40),            // core
            (Self.h(25), Self.h(25) + minute, 50),                // deep
            (Self.h(27.1), Self.h(27.1) + minute, 20),            // the awake stage 03:00–03:30: left out
            (Self.h(27.5) - minute, Self.h(27.5) + 3 * minute, 70), // starts awake, midpoint 03:31 in core: counted
            (Self.h(29), Self.h(29) + minute, 30),                // core
        ]
        let fake = Self.fake()
        await fake.setRMSSDIntervals(intervals)
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        let night = try #require(try await source.appleNights(from: Self.h(0), to: Self.h(48), now: Self.h(40)).first)
        #expect(night.hrvRMSSD == 40 && night.rmssdSampleCount == 5, "production: the median of all five")
        #expect(night.quality?.asleepRMSSD == AppleNightQuality.AsleepRMSSD(median: 45, sampleCount: 4))
        #expect(await fake.rmssdQueries == 1, "one RMSSD query, as before DQ-1")

        // The same samples read without their end dates: every measurement is the same, only the shadow input differs.
        let plain = Self.fake(rmssdSamples: intervals.map { (date: $0.start, value: $0.value) })
        let plainSource = HealthKitSource(querying: plain)
        try await plainSource.refreshSourceCache()
        let plainNight = try #require(try await plainSource.appleNights(from: Self.h(0), to: Self.h(48), now: Self.h(40)).first)
        #expect(plainNight.hasSameMeasurements(as: night))
        #expect(
            plainNight.quality?.asleepRMSSD == AppleNightQuality.AsleepRMSSD(median: 40, sampleCount: 3),
            "without its end, the sample from 03:29 counts at its start, in the awake stage"
        )
        #expect(plainNight.quality?.heartRateCoverage == night.quality?.heartRateCoverage)
    }

    @Test("DQ-1: a query layer that answers only rmssdSamples gives the same samples as instants; nil stays nil and errors pass through")
    func rmssdIntervalsDefault() async throws {
        let fake = FakeHealthQuerying(availableSources: [])
        #expect(try await fake.rmssdSampleIntervals(from: Self.h(0), to: Self.h(48)) == nil)
        await fake.setRMSSD([(date: Self.h(1), value: 30), (date: Self.h(50), value: 40)])
        let intervals = try #require(try await fake.rmssdSampleIntervals(from: Self.h(0), to: Self.h(48)))
        #expect(intervals.map(\.start) == [Self.h(1)] && intervals.map(\.end) == [Self.h(1)] && intervals.map(\.value) == [30])
        await fake.setRMSSD([], error: HealthSourceError.protectedDataUnavailable)
        await #expect(throws: HealthSourceError.protectedDataUnavailable) {
            _ = try await fake.rmssdSampleIntervals(from: Self.h(0), to: Self.h(48))
        }
    }

    @Test("没有手表写的睡眠 → 空数组（WHOOP 用户、没戴表睡觉）")
    func noWatchSleep() async throws {
        let fake = NightFakeQuerying(
            quantitySources: [Self.watch], sleepSources: [Self.whoop], stages: Self.nightSamples, buckets: [:],
            samplesByQuantity: [:], rmssd: nil
        )
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        #expect(try await source.appleNights(from: Self.h(0), to: Self.h(48), now: Self.h(40)).isEmpty)
    }

    @Test("白名单：六个 Apple 夜间量只收手表（iPhone、健康 app、WHOOP、第三方都不收）")
    func allowlistWatchOnly() {
        for quantity in HealthQuantity.allCases where quantity.isAppleNight {
            for category in SourceCategory.allCases {
                #expect(SourceAllowlist.isAllowed(category, for: quantity) == (category == .appleWatch), "\(quantity) \(category)")
            }
            #expect(quantity.toleratesSourceErrors)
        }
    }

    @Test("Apple 夜间量的来源枚举出错（WHOOP 用户没授权这些类型）：按没有来源，来源缓存照常刷新；锁屏照抛")
    func sourceEnumerationErrorsAreTolerated() async throws {
        let fake = FakeHealthQuerying(availableSources: [Self.watch, Self.phone])
        for quantity in HealthQuantity.allCases where quantity.isAppleNight {
            await fake.setSourcesError(FakeQueryFailure(message: "notDetermined"), for: quantity)
        }
        try await HealthKitSource(querying: fake).refreshSourceCache()

        let locked = FakeHealthQuerying(availableSources: [Self.watch])
        await locked.setSourcesError(HealthSourceError.protectedDataUnavailable, for: .respiratoryRate)
        await #expect(throws: HealthSourceError.protectedDataUnavailable) {
            try await HealthKitSource(querying: locked).refreshSourceCache()
        }
    }

    @Test("A Watch paired after the first refresh: the next refresh lets its heart rate, HRV, SpO₂, respiratory rate and temperature into the night (29 October 2026)")
    func watchPairedAfterFirstRefresh() async throws {
        // The new Watch has written its sleep (sleep sources are listed at every read), its other samples are not listed yet.
        let fake = Self.fake()
        await fake.setQuantitySources([Self.phone, Self.whoop])
        let source = HealthKitSource(querying: fake)
        #expect(try await source.refreshSourceCache() == false, "the first refresh has nothing to compare with")
        let before = try #require(try await source.appleNights(from: Self.h(0), to: Self.h(48), now: Self.h(40)).first)
        #expect(before.heartBucketCount == 0 && before.sleepRHR == nil && before.sdnnSampleCount == 0)
        #expect(before.respiratoryRate == nil && before.spo2Percentage == nil && before.wristTemperatureCelsius == nil)

        await fake.setQuantitySources([Self.watch, Self.phone, Self.whoop])
        #expect(try await source.refreshSourceCache(), "the allowed lists changed")
        let after = try #require(try await source.appleNights(from: Self.h(0), to: Self.h(48), now: Self.h(40)).first)
        #expect(after.heartBucketCount == 20 && after.sleepRHR == 50.5)
        #expect(after.hrvSDNN == 50 && after.respiratoryRate == 14.5)
        #expect(after.spo2Percentage == 96 && after.wristTemperatureCelsius == 34.2)
        #expect(try await source.refreshSourceCache() == false, "same lists")
    }

    @Test("A failed refresh keeps the old lists: a throw changes nothing; a tolerated failure keeps that quantity's last list (29 October 2026)")
    func failedRefreshKeepsOldLists() async throws {
        let fake = Self.fake()
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()

        // The heart-rate list cannot be read (not tolerated): the refresh throws and every list stays.
        await fake.setQuantitySources([Self.phone])
        await fake.setSourcesError(FakeQueryFailure(message: "heartRate"), for: .heartRate)
        await #expect(throws: FakeQueryFailure(message: "heartRate")) { try await source.refreshSourceCache() }
        let afterThrow = try #require(try await source.appleNights(from: Self.h(0), to: Self.h(48), now: Self.h(40)).first)
        #expect(afterThrow.heartBucketCount == 20 && afterThrow.respiratoryRate == 14.5)

        // Only the respiratory-rate list fails (tolerated): that list stays, the others follow HealthKit.
        await fake.setSourcesError(nil, for: .heartRate)
        await fake.setSourcesError(FakeQueryFailure(message: "respiratoryRate"), for: .respiratoryRate)
        #expect(try await source.refreshSourceCache())
        let afterTolerated = try #require(try await source.appleNights(from: Self.h(0), to: Self.h(48), now: Self.h(40)).first)
        #expect(afterTolerated.respiratoryRate == 14.5, "the last respiratory-rate list (the Watch) is kept")
        #expect(afterTolerated.heartBucketCount == 0 && afterTolerated.hrvSDNN == nil, "the heart-rate and HRV lists follow HealthKit")
    }

    @Test("HK-4: the night's quality from what the read already has, with no further query: heart-rate coverage of the main sleep and its halves from its buckets, the watchOS version from its sleep samples")
    func recordsQuality() async throws {
        let stages = Self.nightSamples.map {
            SleepStageSample(
                stage: $0.stage, start: $0.start, end: $0.end, timezoneOffset: 0, sourceProductType: "Watch7,1",
                sourceOSVersion: "11.6.1"
            )
        }
        let fake = NightFakeQuerying(
            quantitySources: [Self.watch], sleepSources: [Self.watch], stages: stages, buckets: Self.heartBuckets(synced: true),
            samplesByQuantity: [.heartRateVariabilitySDNN: [(Self.h(24), 40), (Self.h(26), 60)]], rmssd: nil
        )
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        let night = try #require(try await source.appleNights(from: Self.h(0), to: Self.h(48), now: Self.h(40)).first)
        // 20 buckets of 96 in 23:00–07:00; 12 of 48 before the 03:00 midpoint, 8 of 48 after it.
        #expect(night.quality == AppleNightQuality(
            watchOSVersion: "11.6.1",
            heartRateCoverage: AppleNightQuality.HeartRateCoverage(whole: 0.2083, firstHalf: 0.25, secondHalf: 0.1667)
        ))
        #expect(night.quality?.watchOSMajorVersion == 11)
        #expect(night.sdnnSampleCount == 2, "the SDNN sample count was already recorded")
        // The heart-rate queries of before HK-4, none for the quality: the main sleep's buckets, the sync probe after the wake
        // and the read's deletion evidence (`AppleNightRead.Coverage.heartRateSpans`).
        #expect(await fake.heartRateBucketQueries == 3)
    }

    @Test("HK-4: samples written without a system version give no watchOS version; no Watch heart-rate source gives no coverage (unreadable, not absent)")
    func qualityUnknowns() async throws {
        let fake = Self.fake()
        await fake.setQuantitySources([Self.phone, Self.whoop])
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        let night = try #require(try await source.appleNights(from: Self.h(0), to: Self.h(48), now: Self.h(40)).first)
        #expect(night.heartBucketCount == 0)
        #expect(night.quality == AppleNightQuality(watchOSVersion: nil, heartRateCoverage: nil))

        // A Watch heart-rate source with no bucket in the night: coverage 0, not nil.
        let empty = NightFakeQuerying(
            quantitySources: [Self.watch], sleepSources: [Self.watch], stages: Self.nightSamples, buckets: [:],
            samplesByQuantity: [:], rmssd: nil
        )
        let emptySource = HealthKitSource(querying: empty)
        try await emptySource.refreshSourceCache()
        let bare = try #require(try await emptySource.appleNights(from: Self.h(0), to: Self.h(48), now: Self.h(40)).first)
        #expect(bare.quality?.heartRateCoverage == AppleNightQuality.HeartRateCoverage(whole: 0, firstHalf: 0, secondHalf: 0))
    }

    @Test("HK-4: on a night two Watches wrote, the watchOS version is the night's Watch's (the most common product type), not the most common version overall")
    func watchOSVersionFollowsTheNightsWatch() {
        func sample(_ product: String?, _ version: String?) -> SleepStageSample {
            SleepStageSample(
                stage: .asleepCore, start: Self.h(23), end: Self.h(24), timezoneOffset: 0, sourceProductType: product,
                sourceOSVersion: version
            )
        }
        let asleep = [
            sample("Watch7,1", "11.6.1"), sample("Watch7,1", "11.6.1"), sample("Watch7,1", "26.0.0"),
            sample("Watch8,1", "26.0.0"), sample("Watch8,1", "26.0.0"),
        ]
        #expect(HealthKitSource.watchOSVersion(asleep, product: "Watch7,1") == "11.6.1")
        #expect(HealthKitSource.watchOSVersion(asleep, product: "Watch8,1") == "26.0.0")
        #expect(HealthKitSource.watchOSVersion(asleep, product: nil) == "26.0.0", "no product type: the most common of all")
        #expect(HealthKitSource.watchOSVersion([sample("Watch7,1", nil)], product: "Watch7,1") == nil)
    }

    @Test("设备型号取出现最多的；并列取字典序最小的；空为 nil")
    func mostCommonProductType() {
        #expect(HealthKitSource.mostCommon(["Watch8,1", "Watch7,1", "Watch8,1"]) == "Watch8,1")
        #expect(HealthKitSource.mostCommon(["Watch8,1", "Watch7,1"]) == "Watch7,1")
        #expect(HealthKitSource.mostCommon([]) == nil)
    }
}

/// 按量、按时间窗返回数据的假查询层（车道 I Task 30 专用）：`FakeHealthQuerying` 的 `samples` 对所有量返回同一份，测不出夜间汇总。
actor NightFakeQuerying: HealthQuerying {
    private(set) var quantitySources: [SourceDescriptor]
    /// `sources(forQuantity:)` throws these, by quantity (a refresh that fails, 29 October 2026).
    private var sourcesErrors: [HealthQuantity: any Error] = [:]
    let sleepSources: [SourceDescriptor]
    let stages: [SleepStageSample]
    let buckets: [Date: Double]
    let samplesByQuantity: [HealthQuantity: [(date: Date, value: Double)]]
    let rmssd: [(date: Date, value: Double)]?

    private(set) var lastSleepAllowedSources: [SourceDescriptor] = []
    private(set) var samplesSources: [HealthQuantity: [SourceDescriptor]] = [:]
    /// 有限历史的界（iOS 27，裁定 R-P7-I17）：像 HealthKit 一样按样本的**结束**时刻过界——结束早于它的分期样本读不到。
    private(set) var earliestAuthorized: Date?
    /// 最近一次分期查询的区间（起、止原样记下，不构造 Range：起点晚于终点也不崩）。
    private(set) var lastSleepRange: (from: Date, to: Date)?

    /// When set, the limited-history query fails with it (not the locked-device error).
    private(set) var earliestAuthorizedFailure: FakeQueryFailure?

    func setEarliestAuthorized(_ date: Date?) { earliestAuthorized = date }
    func setEarliestAuthorizedFailure(_ failure: FakeQueryFailure?) { earliestAuthorizedFailure = failure }
    func earliestAuthorizedDate() async throws -> Date? {
        if let earliestAuthorizedFailure { throw earliestAuthorizedFailure }
        return earliestAuthorized
    }

    init(
        quantitySources: [SourceDescriptor], sleepSources: [SourceDescriptor], stages: [SleepStageSample],
        buckets: [Date: Double], samplesByQuantity: [HealthQuantity: [(date: Date, value: Double)]],
        rmssd: [(date: Date, value: Double)]?
    ) {
        self.quantitySources = quantitySources
        self.sleepSources = sleepSources
        self.stages = stages
        self.buckets = buckets
        self.samplesByQuantity = samplesByQuantity
        self.rmssd = rmssd
    }

    /// A Watch paired (or unpaired) after launch: HealthKit lists other sources from now on.
    func setQuantitySources(_ sources: [SourceDescriptor]) { quantitySources = sources }
    func setSourcesError(_ error: (any Error)?, for quantity: HealthQuantity) { sourcesErrors[quantity] = error }

    func sources(forQuantity quantity: HealthQuantity) async throws -> [SourceDescriptor] {
        if let error = sourcesErrors[quantity] { throw error }
        return quantitySources
    }
    func sum(quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]) async throws -> Double? { nil }
    func latestSample(quantity: HealthQuantity, on day: Date, allowedSources: [SourceDescriptor]) async throws -> Double? { nil }
    func workouts(from: Date, to: Date, allowedSources: [SourceDescriptor]) async throws -> [WorkoutRecord] { [] }
    func average(quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]) async throws -> Double? { nil }
    func latestSampleEnd(category: HealthCategory, allowedSources: [SourceDescriptor]) async throws -> Date? { nil }
    func menstrualFlowDays(from: Date, to: Date) async throws -> [Date] { [] }

    func samples(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> [(date: Date, value: Double)] {
        samplesSources[quantity] = allowedSources
        return (samplesByQuantity[quantity] ?? []).filter { $0.date >= from && $0.date < to }
    }

    /// How many heart-rate bucket queries were asked.
    private(set) var heartRateBucketQueries = 0

    func bucketStatistics(
        quantity: HealthQuantity, from: Date, to: Date, bucketLength: TimeInterval, allowedSources: [SourceDescriptor]
    ) async throws -> [Date: Double] {
        guard quantity == .heartRate else { return [:] }
        heartRateBucketQueries += 1
        return buckets.filter { $0.key >= from && $0.key < to }
    }

    func sources(forCategory category: HealthCategory) async throws -> [SourceDescriptor] { sleepSources }

    func sleepStageSamples(from: Date, to: Date, allowedSources: [SourceDescriptor]) async throws -> [SleepStageSample] {
        lastSleepAllowedSources = allowedSources
        lastSleepRange = (from, to)
        guard !allowedSources.isEmpty, allowedSources.contains(where: { $0.productType?.hasPrefix("Watch") == true }) else { return [] }
        return stages.filter { $0.end > from && $0.start < to && $0.end >= (earliestAuthorized ?? .distantPast) }
    }

    func rmssdSamples(from: Date, to: Date) async throws -> [(date: Date, value: Double)]? {
        if let rmssdIntervals {
            return rmssdIntervals.filter { $0.start >= from && $0.start < to }.map { (date: $0.start, value: $0.value) }
        }
        return rmssd.map { values in values.filter { $0.date >= from && $0.date < to } }
    }

    /// RMSSD samples with their end dates (DQ-1, 2 November 2026). When set, they answer both RMSSD queries; otherwise
    /// `rmssdSampleIntervals` is the protocol's default, the `rmssd` samples as instants.
    private(set) var rmssdIntervals: [(start: Date, end: Date, value: Double)]?
    /// How many RMSSD queries of either kind were asked.
    private(set) var rmssdQueries = 0

    func setRMSSDIntervals(_ intervals: [(start: Date, end: Date, value: Double)]?) { rmssdIntervals = intervals }

    func rmssdSampleIntervals(from: Date, to: Date) async throws -> [(start: Date, end: Date, value: Double)]? {
        rmssdQueries += 1
        guard let rmssdIntervals else {
            return try await rmssdSamples(from: from, to: to)?.map { (start: $0.date, end: $0.date, value: $0.value) }
        }
        return rmssdIntervals.filter { $0.start >= from && $0.start < to }
    }
}
