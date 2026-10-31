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

    private static func source(stages: [SleepStageSample], sleepSources: [SourceDescriptor] = [watch]) async throws
        -> (HealthKitSource, NightFakeQuerying) {
        let fake = NightFakeQuerying(
            quantitySources: [watch], sleepSources: sleepSources, stages: stages, buckets: [:], samplesByQuantity: [:], rmssd: nil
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
