import Foundation
import Testing
import VitalsCore
@testable import HealthKitSource

/// `HealthKitSource.forgetSources()` (25 December 2026, D-UI-25): after "Delete all data" and "Look around first" nothing reads Health
/// through the source lists of before, a focus session begun from the widget included.
@Suite("Source lists: forgotten with the consent")
struct ForgetSourcesTests {

    private static let from = Date(timeIntervalSince1970: 1_772_320_000)
    private static let to = from.addingTimeInterval(15 * 60)
    private let watch = SourceDescriptor(bundleIdentifier: "com.apple.health.ABC", name: "Apple Watch", productType: "Watch7,5", deviceModel: "Watch")

    /// What a focus session reads at its start and at its end: the buckets, the workouts, the heart rate alone. How many of them answer.
    private func readsAnswered(by source: HealthKitSource) async throws -> Int {
        var answered = 0
        do {
            _ = try await source.intradayBuckets(from: Self.from, to: Self.to)
            answered += 1
        } catch HealthSourceError.sourceCacheNotReady {}
        do {
            _ = try await source.appleWorkouts(from: Self.from, to: Self.to)
            answered += 1
        } catch HealthSourceError.sourceCacheNotReady {}
        do {
            _ = try await source.heartRateBuckets(from: Self.from, to: Self.to)
            answered += 1
        } catch HealthSourceError.sourceCacheNotReady {}
        return answered
    }

    @Test("What a focus session reads stops at once, without a query, and works again after the next refresh")
    func readsStopUntilTheNextRefresh() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch])
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        #expect(try await readsAnswered(by: source) == 3)
        let queries = await fake.bucketStatisticsCalls.count

        await source.forgetSources()

        #expect(try await readsAnswered(by: source) == 0)
        #expect(await fake.bucketStatisticsCalls.count == queries)
        await #expect(throws: HealthSourceError.sourceCacheNotReady) { try await source.hasWhoopStepWrites() }
        try await source.refreshSourceCache()
        #expect(try await readsAnswered(by: source) == 3)
    }

    @Test("A refresh in flight brings nothing back, and one begun after it is a new one")
    func refreshInFlightWritesNothing() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch])
        let source = HealthKitSource(querying: fake)
        let entered = AsyncStream.makeStream(of: Void.self)
        let released = AsyncStream.makeStream(of: Void.self)
        await fake.holdSources {
            entered.continuation.yield()
            for await _ in released.stream {}
        }
        let refresh = Task { try await source.refreshSourceCache() }
        for await _ in entered.stream { break }

        await source.forgetSources()
        released.continuation.finish()

        await #expect(throws: HealthSourceError.sourceCacheNotReady) { try await refresh.value }
        #expect(try await readsAnswered(by: source) == 0)
        try await source.refreshSourceCache()
        #expect(try await readsAnswered(by: source) == 3)
    }
}
