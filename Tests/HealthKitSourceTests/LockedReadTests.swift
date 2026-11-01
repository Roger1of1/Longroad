import Foundation
import Testing
import VitalsCore
@testable import HealthKitSource

/// Research HK-1 (1 November 2026): HealthKit encrypts its store when the phone locks, and a read then fails with
/// `errorDatabaseInaccessible`, which the query layer turns into `HealthSourceError.protectedDataUnavailable`
/// (`HealthKitQuerying.normalized`, tested in `HealthKitQueryingOutcomeTests`). The `isProtectedDataAvailable` check before a
/// pipeline can race with a lock in the middle of it, so every reader must pass the lock on wherever it meets it: never an
/// empty result, a missing night or a field read as absent, which a settlement would store. These tests lock one query at a
/// time (`LockableHealthQuerying`) and expect each public reader of `HealthKitSource` to throw, after checking that the same
/// read unlocked returns data from that query.
@Suite("Locked HealthKit reads throw protectedDataUnavailable, never an empty or partial result (research HK-1)")
struct LockedReadTests {

    typealias Point = LockableHealthQuerying.Point

    static func h(_ hours: Double) -> Date { Date(timeIntervalSince1970: hours * 3600) }

    static var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }

    /// A source with its lists refreshed (the readers' precondition) over a fresh double.
    static func readySource() async throws -> (source: HealthKitSource, fake: LockableHealthQuerying) {
        let fake = LockableHealthQuerying()
        let source = HealthKitSource(querying: fake, calendar: utc)
        try await source.refreshSourceCache()
        return (source, fake)
    }

    // MARK: - The daytime aggregate (settlement, catch-up, backfill)

    /// The day after night 0 (07:00–23:00 on 1 January 1970), read the next morning.
    static let daytime = h(31)..<h(47)
    static let dailyFetchedAt = h(55)

    /// Every query `appleDaily` sends, the supplementary fields' included (their other errors are tolerated, the lock is not).
    static let dailyPoints: [Point] = [
        Point(.earliestAuthorizedDate),
        Point(.sum, .stepCount), Point(.sum, .appleStandTime), Point(.average, .walkingSpeed), Point(.latestSample, .vo2Max),
        Point(.bucketStatistics, .heartRate), Point(.samples, .restingHeartRate), Point(.bucketStatistics, .stepCount),
        Point(.average, .walkingHeartRateAverage), Point(.average, .heartRateRecoveryOneMinute), Point(.sum, .pushCount),
        Point(.workouts), Point(.sum, .activeEnergyBurned), Point(.rmssdSamples),
    ]

    @Test("The daytime aggregate: a lock at any one of its queries throws for the whole record", arguments: LockedReadTests.dailyPoints)
    func dailyAggregate(_ point: Point) async throws {
        let (source, fake) = try await Self.readySource()
        let unlocked = try await source.appleDaily(for: CycleID("c"), window: Self.daytime, fetchedAt: Self.dailyFetchedAt)
        #expect(unlocked.steps != nil && unlocked.heartSampleCount == 1 && unlocked.restingHeartRate != nil)
        #expect(unlocked.walkingHeartRateAverage != nil && unlocked.pushCount != nil && unlocked.daytimeLoad != nil)
        #expect(unlocked.maxWorkoutTemperatureCelsius != nil && unlocked.daytimeRMSSD != nil && unlocked.zeroStepBucketCount != nil)
        #expect(await fake.calls(point) > 0, "premise: the read sends \(point)")

        await fake.lock(point)
        await #expect(throws: HealthSourceError.protectedDataUnavailable) {
            try await source.appleDaily(for: CycleID("c"), window: Self.daytime, fetchedAt: Self.dailyFetchedAt)
        }
    }

    // MARK: - Apple nights (the Apple Watch night source)

    /// Every query a night read sends: the sleep sources, the limited-history bound, the stages, then per night the heart-rate
    /// buckets of the main sleep, SDNN, RMSSD, respiratory rate, wrist temperature and SpO₂, the heart rate after the wake
    /// (the second heart-rate call), and the coverage's heart-rate spans (the third, after every night is formed).
    static let nightPoints: [Point] = [
        Point(.categorySources), Point(.earliestAuthorizedDate), Point(.sleepStageSamples),
        Point(.bucketStatistics, .heartRate), Point(.samples, .heartRateVariabilitySDNN), Point(.rmssdSamples),
        Point(.samples, .respiratoryRate), Point(.samples, .appleSleepingWristTemperature), Point(.samples, .oxygenSaturation),
        Point(.bucketStatistics, .heartRate, after: 1), Point(.bucketStatistics, .heartRate, after: 2),
    ]

    @Test("A night read: a lock at any of its queries throws, so no night is returned without its physiology or its coverage", arguments: LockedReadTests.nightPoints)
    func nightRead(_ point: Point) async throws {
        let (source, fake) = try await Self.readySource()
        let unlocked = try await source.appleNightRead(from: Self.h(0), to: Self.h(48), now: Self.h(40))
        let night = try #require(unlocked.nights.first)
        #expect(unlocked.nights.count == 1 && unlocked.coverage != nil)
        #expect(night.heartBucketCount > 0 && night.sdnnSampleCount > 0 && night.rmssdSampleCount > 0)
        #expect(night.respiratoryRate != nil && night.wristTemperatureCelsius != nil && night.spo2Percentage != nil)
        #expect(night.isSyncedAfterWake)
        #expect(await fake.calls(point.unlimited) > point.after, "premise: the read sends \(point)")

        await fake.resetCalls()
        await fake.lock(point)
        await #expect(throws: HealthSourceError.protectedDataUnavailable) {
            try await source.appleNightRead(from: Self.h(0), to: Self.h(48), now: Self.h(40))
        }
        await #expect(throws: HealthSourceError.protectedDataUnavailable) {
            try await source.appleNights(from: Self.h(0), to: Self.h(48), now: Self.h(40))
        }
    }

    // MARK: - The sleep observer's filter

    @Test("The sleep observer's filter: a locked read throws for both night sources, never 'no recent sleep'")
    func sleepObserverFilter() async throws {
        for (nightSource, points) in [
            (NightSource.whoop, [Point(.latestSampleEnd)]),
            (NightSource.appleWatch, [Point(.categorySources), Point(.latestSampleEnd)]),
        ] {
            for point in points {
                let (source, fake) = try await Self.readySource()
                #expect(try await source.hasRecentSleepWrite(nightSource: nightSource, within: 12 * 3600, now: Self.h(32)))
                await fake.lock(point)
                await #expect(throws: HealthSourceError.protectedDataUnavailable, "\(nightSource) \(point)") {
                    try await source.hasRecentSleepWrite(nightSource: nightSource, within: 12 * 3600, now: Self.h(32))
                }
            }
        }
    }

    // MARK: - The other readers

    /// Each other public reader with the query it sends (scene refresh, focus sessions, experiments, actions, age, the cycle
    /// model, the composition root).
    enum Reader: String, CaseIterable, Sendable {
        case intradayBucketsSteps, intradayBucketsHeartRate, heartRateBuckets, appleWorkouts, workoutsEndedAfter, vo2MaxSamples,
             total, menstrualPeriodStarts, reproductiveStatus, systolicBloodPressure, hypertensionEvents, earliestAuthorizedDate

        var point: Point {
            switch self {
            case .intradayBucketsSteps: Point(.bucketStatistics, .stepCount)
            case .intradayBucketsHeartRate, .heartRateBuckets: Point(.bucketStatistics, .heartRate)
            case .appleWorkouts, .workoutsEndedAfter: Point(.workouts)
            case .vo2MaxSamples: Point(.samples, .vo2Max)
            case .total: Point(.sum, .stepCount)
            case .menstrualPeriodStarts: Point(.menstrualFlowDays)
            case .reproductiveStatus: Point(.reproductiveStatusSamples)
            case .systolicBloodPressure: Point(.systolicBloodPressureSamples)
            case .hypertensionEvents: Point(.hypertensionEventDates)
            case .earliestAuthorizedDate: Point(.earliestAuthorizedDate)
            }
        }

        /// Reads, and returns how many items (buckets with a value, records, samples) the read gave.
        func read(_ source: HealthKitSource) async throws -> Int {
            let from = LockedReadTests.h(9)
            let to = LockedReadTests.h(10)
            switch self {
            case .intradayBucketsSteps:
                return try await source.intradayBuckets(from: from, to: to).filter { $0.steps != nil }.count
            case .intradayBucketsHeartRate:
                return try await source.intradayBuckets(from: from, to: to).filter { $0.heartRate != nil }.count
            case .heartRateBuckets:
                return try await source.heartRateBuckets(from: from, to: to).filter { $0.meanHR != nil }.count
            case .appleWorkouts:
                return try await source.appleWorkouts(from: from, to: to).count
            case .workoutsEndedAfter:
                return try await source.workoutsEndedAfter(from, until: to).count
            case .vo2MaxSamples:
                return try await source.vo2MaxSamples(from: from, to: to).count
            case .total:
                return try await source.total(.stepCount, from: from, to: to) == nil ? 0 : 1
            case .menstrualPeriodStarts:
                return try await source.menstrualPeriodStarts(from: from, to: to).count
            case .reproductiveStatus:
                return try await source.reproductiveStatus(from: from, to: to).count
            case .systolicBloodPressure:
                return try await source.systolicBloodPressureSamples(from: from, to: to).count
            case .hypertensionEvents:
                return try await source.hypertensionEventDates(from: from, to: to).count
            case .earliestAuthorizedDate:
                return try await source.earliestAuthorizedDate() == nil ? 0 : 1
            }
        }
    }

    @Test("Every other reader throws protectedDataUnavailable on a locked query, and reads data from it when unlocked", arguments: LockedReadTests.Reader.allCases)
    func otherReaders(_ reader: Reader) async throws {
        let (source, fake) = try await Self.readySource()
        #expect(try await reader.read(source) > 0, "premise: unlocked, the read gives data")
        #expect(await fake.calls(reader.point) > 0)
        await fake.lock(reader.point)
        await #expect(throws: HealthSourceError.protectedDataUnavailable) { try await reader.read(source) }
    }

    // MARK: - The source lists

    @Test("Refreshing the source lists: a lock at any quantity's list throws, tolerated quantities included, and the old lists stay", arguments: HealthQuantity.allCases)
    func sourceListRefresh(_ quantity: HealthQuantity) async throws {
        let (source, fake) = try await Self.readySource()
        await fake.lock(Point(.quantitySources, quantity))
        await #expect(throws: HealthSourceError.protectedDataUnavailable) { try await source.refreshSourceCache() }
        await fake.unlockAll()
        let day = try await source.appleDaily(for: CycleID("c"), window: Self.daytime, fetchedAt: Self.dailyFetchedAt)
        #expect(day.steps != nil && day.heartSampleCount == 1, "the lists of the last refresh are kept")
    }

    @Test("The diagnostics source report shows a locked count as unknown (nil), never as zero days")
    func sourceReportShowsLockedCountsAsUnknown() async throws {
        let (source, fake) = try await Self.readySource()
        #expect(try await source.sourceReport(now: Self.h(40)).allSatisfy { $0.daysWithSamples == 1 })
        await fake.lock(Point(.bucketStatistics, .heartRate))
        let rows = try await source.sourceReport(now: Self.h(40))
        #expect(rows.filter { $0.quantity == .heartRate }.allSatisfy { $0.daysWithSamples == nil })
        #expect(rows.filter { $0.quantity != .heartRate }.allSatisfy { $0.daysWithSamples == 1 })
    }
}

/// A query layer with data for every query, any of which can be locked: from its `after`-th call on (0 = every call) it throws
/// `HealthSourceError.protectedDataUnavailable`, as `HealthKitQuerying` does on a locked device. The data: an Apple Watch and an
/// iPhone write every quantity; the Watch wrote one night (1 January 1970, 23:00–07:00); each other query answers with one
/// value or one item at the start of the asked range.
actor LockableHealthQuerying: HealthQuerying {

    enum Query: String, Sendable {
        case quantitySources, categorySources, sum, latestSample, workouts, average, latestSampleEnd, samples, bucketStatistics,
             menstrualFlowDays, sleepStageSamples, rmssdSamples, reproductiveStatusSamples, systolicBloodPressureSamples,
             hypertensionEventDates, earliestAuthorizedDate
    }

    /// A query, for one quantity or any, locked from its `after`-th call on.
    struct Point: Hashable, Sendable, CustomStringConvertible {
        let query: Query
        let quantity: HealthQuantity?
        let after: Int

        init(_ query: Query, _ quantity: HealthQuantity? = nil, after: Int = 0) {
            self.query = query
            self.quantity = quantity
            self.after = after
        }

        /// The same query counted from its first call.
        var unlimited: Point { Point(query, quantity) }

        var description: String {
            let name = quantity.map { "\(query.rawValue)(\($0.rawValue))" } ?? query.rawValue
            return after == 0 ? name : "\(name) from call \(after + 1)"
        }
    }

    static let watch = SourceDescriptor(
        bundleIdentifier: "com.apple.health.A1B2C3D4", name: "Apple Watch", productType: "Watch7,1", deviceModel: "Watch"
    )
    static let phone = SourceDescriptor(
        bundleIdentifier: "com.apple.health.E5F6", name: "iPhone", productType: "iPhone17,1", deviceModel: "iPhone"
    )

    private static func h(_ hours: Double) -> Date { Date(timeIntervalSince1970: hours * 3600) }

    private static let stages: [SleepStageSample] = [
        SleepStageSample(stage: .asleepCore, start: h(23), end: h(25), timezoneOffset: 0, sourceProductType: "Watch7,1"),
        SleepStageSample(stage: .asleepDeep, start: h(25), end: h(26), timezoneOffset: 0, sourceProductType: "Watch7,1"),
        SleepStageSample(stage: .asleepREM, start: h(26), end: h(28), timezoneOffset: 0, sourceProductType: "Watch7,1"),
        SleepStageSample(stage: .asleepCore, start: h(28), end: h(31), timezoneOffset: 0, sourceProductType: "Watch7,1"),
    ]

    private var locks: [Point: Int] = [:]
    private var callCounts: [Point: Int] = [:]

    func lock(_ point: Point) { locks[point.unlimited] = point.after }
    func unlockAll() { locks = [:] }
    func resetCalls() { callCounts = [:] }
    /// Calls of `point`'s query (for its quantity) so far.
    func calls(_ point: Point) -> Int { callCounts[point.unlimited, default: 0] }

    /// Counts the call (for its quantity and for the query as a whole) and throws when the query is locked, for this quantity
    /// or for any.
    private func pass(_ query: Query, _ quantity: HealthQuantity? = nil) throws {
        let point = Point(query, quantity)
        let whole = Point(query)
        let count = callCounts[point, default: 0]
        callCounts[point] = count + 1
        let wholeCount = quantity == nil ? count : callCounts[whole, default: 0]
        if quantity != nil { callCounts[whole] = wholeCount + 1 }
        if let after = locks[point], count >= after { throw HealthSourceError.protectedDataUnavailable }
        if quantity != nil, let after = locks[whole], wholeCount >= after { throw HealthSourceError.protectedDataUnavailable }
    }

    func sources(forQuantity quantity: HealthQuantity) async throws -> [SourceDescriptor] {
        try pass(.quantitySources, quantity)
        return [Self.watch, Self.phone]
    }

    func sources(forCategory category: HealthCategory) async throws -> [SourceDescriptor] {
        try pass(.categorySources)
        return [Self.watch]
    }

    func sum(quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]) async throws -> Double? {
        try pass(.sum, quantity)
        return 1_000
    }

    func latestSample(quantity: HealthQuantity, on day: Date, allowedSources: [SourceDescriptor]) async throws -> Double? {
        try pass(.latestSample, quantity)
        return 45
    }

    func workouts(from: Date, to: Date, allowedSources: [SourceDescriptor]) async throws -> [WorkoutRecord] {
        try pass(.workouts)
        return [WorkoutRecord(
            workoutID: WorkoutID("apple:run"), start: from.addingTimeInterval(600), end: from.addingTimeInterval(1_800), sport: "running",
            strain: nil, zoneDurations: [], source: .appleWatch, weatherTemperatureCelsius: 21
        )]
    }

    func average(quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]) async throws -> Double? {
        try pass(.average, quantity)
        return 1.2
    }

    func latestSampleEnd(category: HealthCategory, allowedSources: [SourceDescriptor]) async throws -> Date? {
        try pass(.latestSampleEnd)
        return Self.h(31)
    }

    func samples(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> [(date: Date, value: Double)] {
        try pass(.samples, quantity)
        let value: Double = switch quantity {
        case .oxygenSaturation: 0.96
        case .appleSleepingWristTemperature: 34.2
        case .respiratoryRate: 14.5
        default: 50
        }
        return [(date: from.addingTimeInterval(60), value: value)]
    }

    func bucketStatistics(
        quantity: HealthQuantity, from: Date, to: Date, bucketLength: TimeInterval, allowedSources: [SourceDescriptor]
    ) async throws -> [Date: Double] {
        try pass(.bucketStatistics, quantity)
        return [from: quantity == .heartRate ? 60 : 120]
    }

    func menstrualFlowDays(from: Date, to: Date) async throws -> [Date] {
        try pass(.menstrualFlowDays)
        return [from]
    }

    func sleepStageSamples(from: Date, to: Date, allowedSources: [SourceDescriptor]) async throws -> [SleepStageSample] {
        try pass(.sleepStageSamples)
        return Self.stages.filter { $0.end > from && $0.start < to }
    }

    func rmssdSamples(from: Date, to: Date) async throws -> [(date: Date, value: Double)]? {
        try pass(.rmssdSamples)
        return [(date: from.addingTimeInterval(60), value: 40)]
    }

    func reproductiveStatusSamples(from: Date, to: Date) async throws -> [ReproductiveStatusSample] {
        try pass(.reproductiveStatusSamples)
        return [ReproductiveStatusSample(category: .contraceptive, start: from, end: to, value: 1)]
    }

    func systolicBloodPressureSamples(from: Date, to: Date) async throws -> [(date: Date, value: Double)] {
        try pass(.systolicBloodPressureSamples)
        return [(date: from, value: 120)]
    }

    func hypertensionEventDates(from: Date, to: Date) async throws -> [Date] {
        try pass(.hypertensionEventDates)
        return [from]
    }

    func earliestAuthorizedDate() async throws -> Date? {
        try pass(.earliestAuthorizedDate)
        return Self.h(-24 * 365)
    }
}
