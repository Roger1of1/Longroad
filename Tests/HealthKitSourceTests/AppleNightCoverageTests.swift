import Foundation
import Testing
import VitalsCore
@testable import HealthKitSource

/// `appleNightRead` (29 October 2026): what an Apple-night read covered, so the reader can tell a night deleted in Apple
/// Health from one the read could not see.
@Suite("Apple night read coverage")
struct AppleNightCoverageTests {

    private static let watch = SourceDescriptor(
        bundleIdentifier: "com.apple.health.A1B2C3D4", name: "Apple Watch", productType: "Watch7,1", deviceModel: "Watch"
    )
    private static let whoop = SourceDescriptor(bundleIdentifier: "com.whoop.iphone", name: "WHOOP")

    private static func h(_ hours: Double) -> Date { Date(timeIntervalSince1970: hours * 3600) }

    /// Night `k`: 23:00 + 24k → 07:00 the next day, four stages. Written as an explicitly typed table (see `AppleNightReadTests`).
    private static func night(_ k: Int) -> [SleepStageSample] {
        let spans: [(stage: SleepStageSample.Stage, start: Double, end: Double)] = [
            (.asleepCore, 23, 24.5), (.asleepDeep, 24.5, 25.5), (.asleepREM, 25.5, 27), (.asleepCore, 27, 31),
        ]
        var samples: [SleepStageSample] = []
        for span in spans {
            let start: Date = h(span.start + 24 * Double(k))
            let end: Date = h(span.end + 24 * Double(k))
            samples.append(SleepStageSample(stage: span.stage, start: start, end: end, timezoneOffset: 0, sourceProductType: "Watch7,1"))
        }
        return samples
    }

    /// Watch heart rate every 5 minutes over `[from, to)` hours.
    private static func heartRate(from: Double, to: Double) -> [Date: Double] {
        var buckets: [Date: Double] = [:]
        var at = h(from)
        while at < h(to) {
            buckets[at] = 55
            at = at.addingTimeInterval(HealthKitSource.heartRateBucketLength)
        }
        return buckets
    }

    /// Heart rate through the main sleep of each of `nights` (23:00 + 24k → 07:00).
    private static func heartRate(nights: [Int]) -> [Date: Double] {
        var buckets: [Date: Double] = [:]
        for k in nights {
            buckets.merge(heartRate(from: 23 + 24 * Double(k), to: 31 + 24 * Double(k))) { kept, _ in kept }
        }
        return buckets
    }

    /// `heartRate`: the Watch heart rate HealthKit holds; by default through nights 0–3, as after a sleep session is deleted
    /// in Apple Health (the heart rate recorded during it stays).
    private static func source(
        stages: [SleepStageSample], sleepSources: [SourceDescriptor] = [watch],
        heartRate: [Date: Double] = AppleNightCoverageTests.heartRate(nights: [0, 1, 2, 3])
    ) async throws -> (HealthKitSource, NightFakeQuerying) {
        let fake = NightFakeQuerying(
            quantitySources: [watch], sleepSources: sleepSources, stages: stages, buckets: heartRate, samplesByQuantity: [:],
            rmssd: nil
        )
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        return (source, fake)
    }

    private static func stored(_ k: Int, cycleID: String? = nil) -> AppleNightRecord {
        let start = h(23 + 24 * Double(k))
        let anchor = SleepSessionBuilder.anchorDay(start: start, offset: 0)
        return AppleNightRecord(
            cycleID: CycleID(cycleID ?? AppleNightRecord.cycleIDPrefix + anchor),
            main: SleepSession(
                start: start, end: start.addingTimeInterval(8 * 3600), timezoneOffset: 0, asleepTime: 8 * 3600,
                remTime: 5400, deepTime: 3600, awakeTime: 0, anchorDay: anchor
            ),
            naps: [], sleepRHR: nil, heartBucketCount: 0, hrvRMSSD: nil, rmssdSampleCount: 0, hrvSDNN: nil, sdnnSampleCount: 0,
            respiratoryRate: nil, wristTemperatureCelsius: nil, spo2Percentage: nil, watchProductType: "Watch7,1",
            isSyncedAfterWake: true, fetchedAt: start.addingTimeInterval(9 * 3600)
        )
    }

    @Test("Full history: coverage spans the window, samples reach `now`, and every formed night is listed, the one still in progress too")
    func coverageListsFormedNights() async throws {
        let (source, _) = try await Self.source(stages: Self.night(0) + Self.night(1) + Self.night(2))
        // `now` = 03:00 in night 2 (onset 71, waking at 79): formed, not returned.
        let read = try await source.appleNightRead(from: Self.h(0), to: Self.h(96), now: Self.h(74))
        #expect(read.nights.map(\.main.start) == [Self.h(23), Self.h(47)])
        let coverage = try #require(read.coverage)
        #expect(coverage.onsetsFrom == Self.h(0) && coverage.onsetsTo == Self.h(96) && coverage.samplesTo == Self.h(74))
        #expect(coverage.formedCycleIDs == Set([0, 1, 2].map { Self.stored($0).cycleID }))
        #expect(try await source.appleNights(from: Self.h(0), to: Self.h(96), now: Self.h(74)) == read.nights)
    }

    @Test("showsDeleted: only a stored night inside the coverage that the samples no longer form")
    func showsDeleted() async throws {
        // Night 1 was deleted in Apple Health.
        let (source, _) = try await Self.source(stages: Self.night(0) + Self.night(2))
        let coverage = try #require(try await source.appleNightRead(from: Self.h(0), to: Self.h(96), now: Self.h(90)).coverage)
        #expect(coverage.showsDeleted(Self.stored(1)))
        #expect(!coverage.showsDeleted(Self.stored(0)) && !coverage.showsDeleted(Self.stored(2)))
        // Before the window, after it, or ending after the samples: not vouched for.
        let narrow = try #require(try await source.appleNightRead(from: Self.h(30), to: Self.h(60), now: Self.h(90)).coverage)
        #expect(!narrow.showsDeleted(Self.stored(0)))
        #expect(narrow.showsDeleted(Self.stored(1)))
        let short = try #require(try await source.appleNightRead(from: Self.h(0), to: Self.h(52), now: Self.h(90)).coverage)
        #expect(short.samplesTo == Self.h(52))
        #expect(!short.showsDeleted(Self.stored(1)), "night 1 ends at 55, after the samples (52)")
    }

    @Test("A restored night this HealthKit never held is not shown deleted: no Watch heart rate in it (a new iPhone), or heart rate only until an older device backup cut it off (31 October 2026)")
    func nightsThisHealthKitNeverHeld() async throws {
        // A new iPhone: the Watch was paired again on day 2, so HealthKit holds sleep and heart rate from night 2 on; the
        // backup brought back nights 0 and 1.
        let (source, _) = try await Self.source(stages: Self.night(2) + Self.night(3), heartRate: Self.heartRate(nights: [2, 3]))
        let coverage = try #require(try await source.appleNightRead(from: Self.h(0), to: Self.h(100), now: Self.h(100)).coverage)
        #expect(coverage.formedCycleIDs == Set([2, 3].map { Self.stored($0).cycleID }))
        #expect(!coverage.showsDeleted(Self.stored(0)) && !coverage.showsDeleted(Self.stored(1)))

        // An older device backup made at 01:30 in night 1 (onset 47) restored too: HealthKit holds the night's first two and
        // a half hours, too little sleep to form a night, and heart rate up to then, not its end.
        let cutOffStages = Self.night(1).filter { $0.end <= Self.h(49.5) }
        let cutOff = Self.heartRate(nights: [2, 3]).merging(Self.heartRate(from: 47, to: 49.5)) { kept, _ in kept }
        let (partial, _) = try await Self.source(stages: cutOffStages + Self.night(2) + Self.night(3), heartRate: cutOff)
        let partialCoverage = try #require(
            try await partial.appleNightRead(from: Self.h(0), to: Self.h(100), now: Self.h(100)).coverage
        )
        #expect(!partialCoverage.formedCycleIDs.contains(Self.stored(1).cycleID))
        #expect(!partialCoverage.showsDeleted(Self.stored(1)), "no heart rate in the last hour of the stored night")

        // The same two nights deleted in Apple Health, their heart rate kept: shown deleted.
        let (deleted, _) = try await Self.source(stages: Self.night(2) + Self.night(3))
        let deletedCoverage = try #require(
            try await deleted.appleNightRead(from: Self.h(0), to: Self.h(100), now: Self.h(100)).coverage
        )
        #expect(deletedCoverage.showsDeleted(Self.stored(0)) && deletedCoverage.showsDeleted(Self.stored(1)))
    }

    @Test("Heart-rate evidence: buckets join into spans; a night needs heart rate in its first and its last hour; no Watch heart-rate source shows nothing deleted")
    func heartRateEvidence() async throws {
        let length = HealthKitSource.heartRateBucketLength
        let spans = AppleNightRead.Coverage.spans(
            bucketStarts: [Self.h(1), Self.h(0), Self.h(0).addingTimeInterval(length), Self.h(0)], length: length
        )
        #expect(spans == [Self.h(0)..<Self.h(0).addingTimeInterval(2 * length), Self.h(1)..<Self.h(1).addingTimeInterval(length)])

        func coverage(_ spans: [Range<Date>]) -> AppleNightRead.Coverage {
            AppleNightRead.Coverage(
                onsetsFrom: Self.h(0), onsetsTo: Self.h(48), samplesTo: Self.h(48), formedCycleIDs: [], heartRateSpans: spans
            )
        }
        let main = Self.stored(0).main  // 23:00 → 07:00
        let firstHour = Self.h(23.5)..<Self.h(23.5).addingTimeInterval(length)
        let lastHour = Self.h(30.9)..<Self.h(31)
        #expect(coverage([firstHour, lastHour]).holdsHeartRate(across: main))
        #expect(!coverage([firstHour]).holdsHeartRate(across: main), "the end of the night is missing")
        #expect(!coverage([lastHour]).holdsHeartRate(across: main), "the start of the night is missing")
        #expect(!coverage([Self.h(26)..<Self.h(28)]).holdsHeartRate(across: main), "only the middle of the night")
        #expect(!coverage([Self.h(22)..<Self.h(23), Self.h(31)..<Self.h(32)]).holdsHeartRate(across: main), "only before and after it")
        #expect(coverage([Self.h(22)..<Self.h(32)]).showsDeleted(Self.stored(0)))
        #expect(!coverage([]).showsDeleted(Self.stored(0)))

        // HealthKit lists a Watch sleep source but no Watch heart-rate source: no spans, nothing shown deleted.
        let fake = NightFakeQuerying(
            quantitySources: [], sleepSources: [Self.watch], stages: Self.night(1), buckets: Self.heartRate(nights: [0]),
            samplesByQuantity: [:], rmssd: nil
        )
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        let read = try #require(try await source.appleNightRead(from: Self.h(0), to: Self.h(48), now: Self.h(48)).coverage)
        #expect(read.heartRateSpans.isEmpty && !read.showsDeleted(Self.stored(0)))
    }

    @Test("No coverage without an Apple Watch sleep source (never worn, or sleep access off) or when the limited-history bound cannot be queried")
    func noCoverage() async throws {
        let (none, _) = try await Self.source(stages: Self.night(0), sleepSources: [Self.whoop])
        #expect(try await none.appleNightRead(from: Self.h(0), to: Self.h(48), now: Self.h(40)).coverage == nil)

        let (failing, fake) = try await Self.source(stages: Self.night(0))
        await fake.setEarliestAuthorizedFailure(FakeQueryFailure(message: "boom"))
        let read = try await failing.appleNightRead(from: Self.h(0), to: Self.h(48), now: Self.h(40))
        #expect(read.nights.count == 1, "the nights are still read as full history")
        #expect(read.coverage == nil)
    }

    @Test("Limited history: the coverage starts at the bound plus the merge gap; a window wholly before it has none")
    func limitedHistory() async throws {
        let (source, fake) = try await Self.source(stages: Self.night(0) + Self.night(1))
        await fake.setEarliestAuthorized(Self.h(26))
        let coverage = try #require(try await source.appleNightRead(from: Self.h(0), to: Self.h(72), now: Self.h(60)).coverage)
        #expect(coverage.onsetsFrom == Self.h(26).addingTimeInterval(HealthKitSource.authorizedHistoryNightMargin))
        #expect(!coverage.showsDeleted(Self.stored(0)), "night 0 starts before the bound: not vouched for")
        await fake.setEarliestAuthorized(Self.h(71))
        #expect(try await source.appleNightRead(from: Self.h(0), to: Self.h(72), now: Self.h(60)).coverage == nil)
    }
}
