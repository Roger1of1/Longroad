import Experiment
import Foundation
import Ingestion
import Insights
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// A time-zone change with the process alive (29 October 2026): the composition root adopts the new calendar inside the pipeline
/// gate's exclusive section (`AppEnvironment+TimeZone.swift`); the scene and its reload budget follow it from then on, and since
/// 30 October 2026 the services of the user's own entries (experiment units, check-ins, unwell tags).
@Suite("Time-zone change: the scene, the reload budget and the user's entries adopt the new calendar", .serialized)
struct TimeZoneChangeTests {

    /// Five hours west of UTC: day 0 10:00 at +08:00 (02:00Z on 1 March) is 21:00 on 28 February there.
    private static let west = Calendar.deterministic(offset: -5 * 3_600)

    @Test("After adopt(calendar:) the evening entry and the day's reload counts follow the new zone")
    func sceneAndBudgetFollowTheAdoptedCalendar() async throws {
        let harness = try await SceneServiceTests.Harness()
        try await harness.seedNormalDay()
        try await harness.service.refreshAfterSettlement()
        #expect(try await harness.latestSnapshot().snapshot.eveningEntryAt == Fixture.at(day: 0, hour: 20))
        #expect(await harness.budget.countsToday() == [.settlement: 1])

        await harness.budget.adopt(calendar: Self.west)
        await harness.service.adopt(calendar: Self.west)
        #expect(await harness.budget.countsToday().isEmpty, "another local day: the counts start over")
        harness.clock.advance(by: 60)
        try await harness.service.refreshAfterSettlement()
        // 20:00 on 28 February at −05:00 = 01:00Z on 1 March = day 0 09:00 at +08:00.
        #expect(try await harness.latestSnapshot().snapshot.eveningEntryAt == Fixture.at(day: 0, hour: 9))
        #expect(await harness.budget.countsToday() == [.settlement: 1])
    }

    @Test("A calendar adopted in the gate's exclusive section waits for the pipeline in flight: that run keeps one zone", .timeLimit(.minutes(1)))
    func adoptionWaitsForThePipelineInFlight() async throws {
        let scene = try await SceneServiceTests.Harness()
        try await scene.seedNormalDay()
        await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        let gate = PipelineGate()
        let coordinator = FakeSettlementPerformer(result: .settled(CycleID("cycle-0")), delay: .milliseconds(300))
        let hub = TriggerHub(coordinator: coordinator, scene: scene.service, health: scene.health, now: scene.clock.closure, gate: gate)

        // A foreground pipeline holds its pass (the settlement takes 0.3 s) when the zone changes.
        async let foreground: Void = hub.appBecameActive()
        try await Task.sleep(for: .milliseconds(100))
        let service = scene.service
        let budget = scene.budget
        try await gate.performLocalMaintenance {
            await budget.adopt(calendar: Self.west)
            await service.adopt(calendar: Self.west)
        }
        await foreground
        let (row, snapshot) = try await scene.latestSnapshot()
        #expect(row.reason == "settlement")
        #expect(snapshot.eveningEntryAt == Fixture.at(day: 0, hour: 20), "the run in flight finished in the zone it started in")

        // The next pipeline runs in the new zone.
        await coordinator.setResult(.provisional(CycleID("cycle-0")))
        await coordinator.setDelay(nil)
        scene.clock.advance(by: 60)
        await hub.protectedDataAvailable()
        #expect(try await scene.latestSnapshot().snapshot.eveningEntryAt == Fixture.at(day: 0, hour: 9))
    }

    @Test(
        "A swap waits for a pipeline in flight only up to its own limit, not the gate's 30 s (31 October 2026); the deferred swap's wait for an idle gate refuses no entry",
        .timeLimit(.minutes(1))
    )
    func swapWaitIsBoundedAndDeferred() async throws {
        let gate = PipelineGate(handoverTimeout: 30)
        let generation = gate.issueGeneration()
        // A pipeline that kept its pass across a suspension.
        let held = try #require(await gate.enter(generation: generation))
        let swapped = TestFlag(false)
        let clock = ContinuousClock()
        let started = clock.now
        await #expect(throws: PipelineMaintenanceRefusal.pipelinesBusy) {
            try await gate.performLocalMaintenance(waitingAtMost: 0.2) { swapped.set(true) }
        }
        #expect(clock.now - started < .seconds(10), "refused at its own limit")
        await #expect(throws: PipelineMaintenanceRefusal.pipelinesBusy) {
            try await gate.performLocalMaintenance(waitingAtMost: 0) { swapped.set(true) }
        }
        #expect(!swapped.isOn)
        #expect(await gate.admits(generation: generation), "a refused swap holds nothing: pipelines are admitted again")

        // The retry waits for the gate to be idle (`drain`) while pipelines keep entering, then swaps without waiting.
        let idle = Task { await gate.drain(timeout: 5) }
        try await Task.sleep(for: .milliseconds(50))
        let entered = await gate.enter(generation: generation)
        #expect(entered != nil, "waiting for an idle gate refuses no entry")
        if let entered { gate.release(entered) }
        gate.release(held)
        #expect(await idle.value)
        try await gate.performLocalMaintenance(waitingAtMost: 0) { swapped.set(true) }
        #expect(swapped.isOn)
        #expect(AppCoreConstants.Pipeline.timeZoneSwapWait < AppCoreConstants.Pipeline.handoverTimeout)
    }

    @Test("A check-in after adopt(calendar:) takes its slot and zone offset from the new zone; earlier ones keep theirs")
    func checkInFollowsTheAdoptedCalendar() async throws {
        let store = try Fixture.makeStore()
        let service = FeelCheckInService(store: store, labels: nil, calendar: Fixture.calendar)
        // 21:00 at +08:00 is the evening; the same instant is 08:00 at −05:00, the morning.
        let before = try await service.record(feel: 3, energy: nil, entry: .app, exposure: nil, at: Fixture.at(day: 1, hour: 21))
        #expect(before.slot == .evening && before.timezoneOffset == Fixture.offset)

        await service.adopt(calendar: Self.west)
        let after = try await service.record(feel: 4, energy: nil, entry: .app, exposure: nil, at: Fixture.at(day: 1, hour: 21.5))
        #expect(after.slot == .morning && after.timezoneOffset == -5 * 3_600)
        let stored = try await store.events(kind: FeelCheckIn.eventKind).map { try CanonicalJSON.decode(FeelCheckIn.self, from: $0.detail) }
        #expect(stored == [before, after])
    }

    @Test("An unwell tag begun or ended after adopt(calendar:) is dated by the new zone's local day")
    func unwellTagFollowsTheAdoptedCalendar() async throws {
        let store = try Fixture.makeStore()
        let service = UserStateTagService(store: store, calendar: Fixture.calendar, now: { Fixture.at(day: 3, hour: 9) })
        // Day 2 03:00 at +08:00 is 14:00 the day before at −05:00, whose local midnight is day 1 13:00 at +08:00.
        await service.adopt(calendar: Self.west)
        let tag = try await service.begin(kind: .feelingUnwell, on: Fixture.at(day: 2, hour: 3))
        #expect(tag.firstDay == Fixture.at(day: 1, hour: 13))
        let ended = try await service.end(id: tag.id, on: Fixture.at(day: 3, hour: 3))
        #expect(ended.lastDay == Fixture.at(day: 2, hour: 13))
    }

    @Test("A session planned after ExperimentWiring.adopt records the new zone's offset and rest day in its units")
    func experimentUnitsFollowTheAdoptedCalendar() async throws {
        let harness = try await ExperimentUnitServiceTests.Harness()
        await ExperimentWiring.adopt(
            calendar: Self.west, in: harness.experiment, defaults: harness.scene.defaults, locale: Locale(identifier: "en_US_POSIX")
        )
        _ = try await harness.service.start(kind: .reading)
        let units = try await harness.units()
        #expect(!units.isEmpty)
        #expect(units.allSatisfy { $0.timezoneOffset == -5 * 3_600 }, "the offset of the zone in use when the session started")
        // Day 0 10:00 at +08:00 is Saturday 21:00 at −05:00: a rest day by the weekday rule (the harness's own closure says no).
        #expect(units.allSatisfy { $0.isRestDay == true })
    }
}
