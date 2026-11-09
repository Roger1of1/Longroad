import Foundation
import HealthKitSource
import ModelEngine
import Storage
import Testing
import VitalsCore
import WhoopClient
@testable import Ingestion

/// A settlement that fails with an unexpected error (D10, 8 November 2026): the result stays `.noData`, and the store gets one
/// `degraded` event per error type and local day (key `settlement.failed`, reason = the type name, no cycle).
@Suite("D10: a failed settlement is recorded, once per error type and local day", .serialized)
struct SettlementFailureTests {

    private struct StoreBroke: Error {}
    private struct DecodingBroke: Error {}

    /// A night source whose page read throws whatever it is set to.
    private actor ThrowingSource: WhoopReading {
        private var error: any Error = StoreBroke()
        func set(_ error: any Error) { self.error = error }
        func recentCycles() async throws -> [CycleRecord] { throw error }
        func recovery(forCycle cycleID: CycleID) async throws -> RecoveryRecord? { nil }
        func sleeps(start: Date, end: Date?) async throws -> [SleepRecord] { [] }
        func cycles(start: Date, end: Date?) async throws -> [CycleRecord] { [] }
        func workouts(start: Date, end: Date?) async throws -> [WhoopWorkoutRecord] { [] }
        nonisolated var countsAgainstRequestBudget: Bool { false }
    }

    private static func failures(_ store: VitalsStore) async throws -> [(cycleID: String, reason: String)] {
        try await store.events(kind: EventLogEntry.degradedKind).compactMap { event in
            guard let detail = try? JSONDecoder().decode(DegradationDetail.self, from: event.detail),
                  detail.key == SettlementDegradation.settlementFailed else { return nil }
            return (event.cycleID, detail.reason)
        }
    }

    @Test("noData as before; one event per error type and day; another day records again; a lock records nothing")
    func failuresAreRecorded() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        let clock = GapClock(Date(timeIntervalSince1970: 1_790_000_000))
        let source = ThrowingSource()
        let coordinator = SettlementCoordinator(
            whoop: source, store: store, health: FakeHealthSummary(), engine: FakeEngine(), now: { clock.now }, calendar: utc
        )

        #expect(await coordinator.settle(trigger: .foreground) == .noData)
        clock.set(clock.now.addingTimeInterval(600))
        #expect(await coordinator.settle(trigger: .backgroundRefresh) == .noData)
        var recorded = try await Self.failures(store)
        #expect(recorded.map(\.reason) == ["StoreBroke"], "the same error the same day: one event")
        #expect(recorded.map(\.cycleID) == [""])

        await source.set(DecodingBroke())
        clock.set(clock.now.addingTimeInterval(600))
        #expect(await coordinator.settle(trigger: .foreground) == .noData)
        await source.set(HealthSourceError.protectedDataUnavailable)
        clock.set(clock.now.addingTimeInterval(600))
        #expect(await coordinator.settle(trigger: .foreground) == .noData)
        recorded = try await Self.failures(store)
        #expect(recorded.map(\.reason) == ["StoreBroke", "DecodingBroke"], "another type is recorded; a locked device is no failure")

        await source.set(StoreBroke())
        clock.set(clock.now.addingTimeInterval(86_400))
        #expect(await coordinator.settle(trigger: .foreground) == .noData)
        #expect(try await Self.failures(store).map(\.reason) == ["StoreBroke", "DecodingBroke", "StoreBroke"], "the next day again")
        #expect(try await store.rowCounts()["DailySettlement"] == 0)
    }
}
