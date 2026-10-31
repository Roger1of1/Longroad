import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// The engine's inputs between runs (30 October 2026, `EngineService` type doc "Inputs between runs"): kept with the store's
/// `observationRevision`, read again only when it moved. Kept inputs must equal a fresh read after every write path that changes
/// cycles, sleeps, recoveries or Apple dailies. Serialized (in-memory SwiftData containers).
@Suite("Engine inputs between runs", .serialized)
struct EngineInputsCacheTests {

    private let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private func ingest(_ set: EngineFixtures.DaySet, into store: VitalsStore) async throws {
        let fetchedAt = EngineFixtures.date(day: 400)
        for cycle in set.cycles { _ = try await store.ingest(cycle: cycle, fetchedAt: fetchedAt) }
        for sleep in set.sleeps { _ = try await store.ingest(sleep: sleep, fetchedAt: fetchedAt) }
        for recovery in set.recoveries.values.sorted(by: { $0.cycleID.rawValue < $1.cycleID.rawValue }) {
            _ = try await store.ingest(recovery: recovery, fetchedAt: fetchedAt)
        }
    }

    private func makeService(_ store: VitalsStore) -> EngineService {
        EngineService(store: store, profile: profile, seed: 20_260_918, now: { EngineFixtures.date(day: 60) }, engine: FakeEngineDriver())
    }

    @Test("A run with nothing new reads nothing; the kept inputs equal a fresh read, and the run's result is the same")
    func runWithNothingNewReadsNothing() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(10), into: store)
        _ = try await store.ingest(appleDaily: EngineFixtures.appleDaily(day: 4), fetchedAt: EngineFixtures.date(day: 400))
        let service = makeService(store)
        let first = try await service.run(upTo: CycleID("10"), forceReplay: false)
        #expect(await service.inputsReads == 1)

        // The same day again (a rerun), with nothing written in between: no read, the same output.
        let again = try await service.run(upTo: CycleID("10"), forceReplay: false)
        #expect(await service.inputsReads == 1)
        #expect(again == first)
        #expect(try await service.loadInputs() == (try await service.readInputs()))
        // An ingest that changes nothing does not count either.
        _ = try await store.ingest(cycle: EngineFixtures.cycle(day: 3), fetchedAt: EngineFixtures.date(day: 401))
        _ = try await service.loadInputs()
        #expect(await service.inputsReads == 1)
    }

    @Test("Every write path that changes cycles, sleeps, recoveries or Apple dailies makes the next run read again, and the inputs equal a fresh read")
    func everyWritePathInvalidates() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(10), into: store)
        let service = makeService(store)
        _ = try await service.loadInputs()
        var reads = await service.inputsReads
        func expectReadAgain(_ comment: Comment, after write: () async throws -> Void) async throws {
            try await write()
            let kept = try await service.loadInputs()
            reads += 1
            #expect(await service.inputsReads == reads, comment)
            #expect(kept == (try await service.readInputs()), comment)
        }
        let later = EngineFixtures.date(day: 401)

        try await expectReadAgain("a new cycle") { _ = try await store.ingest(cycle: EngineFixtures.cycle(day: 10), fetchedAt: later) }
        try await expectReadAgain("a replaced cycle") {
            _ = try await store.ingest(cycle: EngineFixtures.cycle(day: 9, strain: 15, updatedAt: 500), fetchedAt: later)
        }
        try await expectReadAgain("a new sleep") { _ = try await store.ingest(sleep: EngineFixtures.sleep(day: 10), fetchedAt: later) }
        try await expectReadAgain("a replaced sleep") {
            _ = try await store.ingest(sleep: EngineFixtures.sleep(day: 3, durationHours: 7, updatedAt: 500), fetchedAt: later)
        }
        try await expectReadAgain("a new recovery") {
            _ = try await store.ingest(recovery: EngineFixtures.recovery(day: 10), fetchedAt: later)
        }
        try await expectReadAgain("a replaced recovery") {
            _ = try await store.ingest(recovery: EngineFixtures.recovery(day: 2, hrv: 40, updatedAt: 500), fetchedAt: later)
        }
        try await expectReadAgain("a new Apple daily") {
            _ = try await store.ingest(appleDaily: EngineFixtures.appleDaily(day: 4), fetchedAt: later)
        }
        try await expectReadAgain("a changed Apple daily") {
            // A re-read daily carries the time of that read (`AppleDailyRecord.fetchedAt`), and the store keeps a changed one only
            // under a newer stamp (`applyObservation`): the fixture's fixed stamp would be refused as stale, with nothing written.
            let first = EngineFixtures.appleDaily(day: 4)
            let changed = AppleDailyRecord(
                cycleID: first.cycleID, windowStart: first.windowStart, windowEnd: first.windowEnd,
                steps: 9_500, walkingSpeed: first.walkingSpeed, vo2Max: first.vo2Max, standHours: first.standHours,
                heartSampleCount: first.heartSampleCount, fetchedAt: later
            )
            _ = try await store.ingest(appleDaily: changed, fetchedAt: later)
        }
        try await expectReadAgain("a night-source switch (the timeline filters cycles and sleeps)") {
            _ = try await store.recordNightSourceSwitch(to: .appleWatch, at: later)
        }
        let source = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(3, from: 20), into: source)
        try await expectReadAgain("an import") { _ = try await store.importEnvelope(try await source.exportEnvelope()) }
        try await expectReadAgain("disconnecting WHOOP and deleting its data") {
            try await store.purgeWhoopData(retainingEventKinds: [])
        }
        try await ingest(EngineFixtures.consecutiveDays(2), into: store)
        _ = try await service.loadInputs()
        reads += 1
        try await expectReadAgain("deleting all data") { try await store.deleteAllRows() }
        #expect(try await service.loadInputs().cycles.isEmpty)
    }
}
