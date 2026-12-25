import Foundation
import HealthKitSource
import Storage
import Testing
import VitalsCore
@testable import Ingestion

/// Health allowed late (D-UI-25, 25 December 2026; `BackfillService` type doc): a person refuses Apple's sheet, the backfill ends with
/// nothing in it, and they allow Health in the Health app a minute or a week later. The nights from before that day come, and the
/// person who has none pays with a look. The rule itself: `BackfillLateAccessPlannerTests`.
///
/// The synthetic history is the one of `BackfillServiceTests`: 100 days, 90 cycles in the window, 89 of them closed. `AppleNightlyReader`
/// itself is under test in `throughTheAppleReader`.
@Suite("Backfill: Health allowed late", .serialized)
struct BackfillLateAccessTests {

    static let now = BackfillServiceTests.now

    struct Fixture {
        let store: VitalsStore
        let clock: GapClock
        let whoop: FakeBackfillWhoop
        let health: FakeBackfillHealth
        let engine: FakeEngine
        let service: BackfillService

        func events() async throws -> Int {
            try await store.events(kind: BackfillService.eventKind).count
        }

        func row() async throws -> Data? {
            try await store.loadState(featureKey: BackfillService.featureKey)?.data
        }
    }

    private func fixture(_ dataset: BackfillDataset, readsHealthKit: Bool = true) async throws -> Fixture {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let clock = GapClock(Self.now)
        let whoop = FakeBackfillWhoop(dataset)
        await whoop.setReadsHealthKit(readsHealthKit)
        let health = FakeBackfillHealth()
        let service = BackfillService(whoop: whoop, store: store, health: health, now: { clock.now })
        return Fixture(store: store, clock: clock, whoop: whoop, health: health, engine: FakeEngine(), service: service)
    }

    /// Everything refused: the first read ends with nothing, and the run after it has the one-off revisions behind it.
    private func refused(_ f: Fixture) async throws {
        guard case .completed(let event) = await f.service.run(engine: nil) else {
            Issue.record("a read that finds nothing ends at once, without an engine")
            return
        }
        #expect(event.recoveries == 0 && !event.historyChanged)
        #expect(await f.service.run(engine: f.engine) == .alreadyCompleted)
        #expect(await f.engine.calls.isEmpty)
    }

    /// The same history with every night's score still pending: sleep allowed, the heart rate that scores a night not.
    private static func unscored(_ dataset: BackfillDataset) -> BackfillDataset {
        var set = dataset
        set.recoveries = dataset.recoveries.map { night in
            RecoveryRecord(
                cycleID: night.cycleID, sleepID: night.sleepID, scoreState: .pendingScore, userCalibrating: false,
                restingHeartRate: nil, hrvRMSSD: nil, spo2Percentage: nil, skinTempCelsius: nil, updatedAt: .distantPast
            )
        }
        return set
    }

    @Test("Still no night: every run says already completed after one look over the 90 days that end now; the row, the events and the engine are untouched")
    func stillNothing() async throws {
        let f = try await fixture(BackfillDataset())
        try await refused(f)
        let row = try await f.row()
        let days: [Double] = [0.04, 1, 40]
        for day in days {
            f.clock.set(Self.now.addingTimeInterval(day * 86_400))
            let before = await f.whoop.calls.count
            #expect(await f.service.run(engine: f.engine) == .alreadyCompleted)
            let look = await f.whoop.calls.dropFirst(before)
            #expect(look.map(\.resource) == [.recoveries], "one look, no other page")
            #expect(look.first?.start == BackfillPlanner.window(endingAt: f.clock.now).lowerBound && look.first?.end == f.clock.now)
            #expect(await f.service.blocksCatchUp() == false)
        }
        #expect(try await f.row() == row)
        #expect(try await f.events() == 1)
        #expect(await f.engine.calls.isEmpty)
    }

    @Test("Nights now: the whole history in that same run, one full replay, a second summary and the resettlement; after it no look any more")
    func nightsAppear() async throws {
        let f = try await fixture(BackfillDataset())
        try await refused(f)
        await f.whoop.set(.days(0..<100))
        guard case .completed(let event) = await f.service.run(engine: f.engine) else {
            Issue.record("the history is read in the run that finds it")
            return
        }
        #expect(event.cycles == 90 && event.recoveries == 90 && event.appleDailies == 89)
        #expect(BackfillRunResult.completed(event).requiresResettlement)
        #expect(await f.engine.calls == [FakeEngine.Call(cycleID: CycleID("99"), forceReplay: true)])
        #expect(try await f.store.cycles(from: .distantPast, to: .distantFuture).count == 90)
        #expect(try await f.events() == 2)
        #expect(await f.service.progress()?.recoveries.scored == 90)

        let looks = await f.whoop.widenedCalls
        let pages = await f.whoop.calls.count
        _ = await f.service.run(engine: f.engine)
        #expect(await f.whoop.widenedCalls == looks, "a night counted: the read is the last word")
        #expect(await f.whoop.calls.count == pages)
    }

    @Test("Without an engine (the birthday comes later) the history is read and waits for its replay; catch-up waits with it")
    func waitsForTheEngine() async throws {
        let f = try await fixture(BackfillDataset())
        try await refused(f)
        #expect(await f.service.blocksCatchUp() == false)
        await f.whoop.set(.days(0..<100))
        guard case .inProgress(let progress) = await f.service.run(engine: nil) else {
            Issue.record("it stops at the replay")
            return
        }
        #expect(progress.phase == .replay && progress.issue == .engineUnavailable)
        #expect(await f.service.blocksCatchUp())
        guard case .completed = await f.service.run(engine: f.engine) else {
            Issue.record("and goes on from there")
            return
        }
        #expect(await f.engine.calls.count == 1)
    }

    @Test("Nights that come from WHOOP are not Health's to refuse: no look, however empty the read was")
    func whoopNeverLooks() async throws {
        let f = try await fixture(BackfillDataset(), readsHealthKit: false)
        try await refused(f)
        await f.whoop.set(.days(0..<100))
        let pages = await f.whoop.calls.count
        #expect(await f.service.run(engine: f.engine) == .alreadyCompleted)
        #expect(await f.whoop.calls.count == pages)
    }

    @Test("Sleep without heart rate: nights are there and none counts. The look takes three days; once one counts, all are read again, and so are the days")
    func heartRateAllowedLater() async throws {
        let history = BackfillDataset.days(0..<100)
        let f = try await fixture(Self.unscored(history))
        await f.health.setWalkingSpeed(nil)
        guard case .completed(let first) = await f.service.run(engine: f.engine) else {
            Issue.record("nights without a score are read like others")
            return
        }
        #expect(first.recoveries == 90)
        #expect(await f.service.progress()?.recoveries.scored == 0)
        // The run after it does the revisions a new backfill still owes; then it only looks.
        _ = await f.service.run(engine: f.engine)
        var before = await f.whoop.calls.count
        #expect(await f.service.run(engine: f.engine) == .alreadyCompleted)
        let look = await f.whoop.calls.dropFirst(before)
        #expect(look.map(\.resource) == [.recoveries])
        #expect(look.first?.start == Self.now.addingTimeInterval(-BackfillPlanner.lateAccessLookback))

        // The heart rate and the steps are allowed: the records carry a later stamp, as a night HealthKit now answers in full does.
        await f.whoop.set(history)
        await f.health.setWalkingSpeed(1.3)
        await f.health.setFetchStamp(Self.now.addingTimeInterval(60))
        before = await f.engine.calls.count
        guard case .completed(let second) = await f.service.run(engine: f.engine) else {
            Issue.record("the history is read again")
            return
        }
        #expect(second.recoveries == 90 && second.historyChanged)
        #expect(await f.engine.calls.count == before + 1)
        #expect(await f.service.progress()?.recoveries.scored == 90)
        guard case .revisedDailies(_, _, let sources) = await f.service.run(engine: f.engine) else {
            Issue.record("the daytime figures stored without access are read again")
            return
        }
        #expect(sources == 89)
        #expect(await f.service.run(engine: f.engine) == .alreadyCompleted)
    }

    @Test("Through the Apple Watch reader itself: refused, locked, allowed. A locked look changes nothing; the unlocked one reads HealthKit again")
    func throughTheAppleReader() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let nights = AppleNightlyReaderTests.FakeAppleNights([])
        let now = Date(timeIntervalSince1970: 105 * 3_600)
        let service = BackfillService(
            whoop: AppleNightlyReader(health: nights, store: store, now: { now }), store: store,
            health: FakeHealthSummary(fetchStamp: now), now: { now }
        )
        guard case .completed = await service.run(engine: nil) else {
            Issue.record("a read that finds nothing ends at once")
            return
        }
        #expect(await service.run(engine: FakeEngine()) == .alreadyCompleted)

        await nights.set((0..<4).map { AppleNightlyReaderTests.night($0) })
        await nights.setFailure(HealthSourceError.protectedDataUnavailable)
        #expect(await service.run(engine: FakeEngine()) == .alreadyCompleted, "a locked phone: as before, and the next run looks again")
        #expect(try await store.appleNights(from: .distantPast, to: .distantFuture).isEmpty)
        #expect(await service.blocksCatchUp() == false)

        await nights.setFailure(nil)
        let engine = FakeEngine()
        guard case .completed(let event) = await service.run(engine: engine) else {
            Issue.record("unlocked, the nights are found and read")
            return
        }
        #expect(event.recoveries == 4 && event.historyChanged)
        #expect(await engine.calls.count == 1)
        #expect(try await store.appleNights(from: .distantPast, to: .distantFuture).count == 4)
        let reads = await nights.calls.count
        _ = await service.run(engine: engine)
        #expect(await nights.calls.count == reads, "found: HealthKit is not asked again")
    }

    @Test("Watch nights without heart rate after waking do not count, through the same reader; allowed later, they do")
    func unsyncedNightsThroughTheAppleReader() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let nights = AppleNightlyReaderTests.FakeAppleNights((0..<4).map { AppleNightlyReaderTests.night($0, synced: false, sleepRHR: nil) })
        let clock = GapClock(Date(timeIntervalSince1970: 105 * 3_600))
        let service = BackfillService(
            whoop: AppleNightlyReader(health: nights, store: store, now: { clock.now }), store: store,
            health: FakeHealthSummary(fetchStamp: clock.now), now: { clock.now }
        )
        guard case .completed(let event) = await service.run(engine: FakeEngine()) else {
            Issue.record("four nights without a score")
            return
        }
        #expect(event.recoveries == 4)
        #expect(await service.progress()?.recoveries.scored == 0)

        clock.set(clock.now.addingTimeInterval(600))
        await nights.set((0..<4).map { AppleNightlyReaderTests.night($0, fetchedAt: 105.1) })
        guard case .completed = await service.run(engine: FakeEngine()) else {
            Issue.record("the nights count now")
            return
        }
        #expect(await service.progress()?.recoveries.scored == 4)
    }
}
