import Foundation
import Ingestion
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// A time-zone change with the process alive (29 October 2026): the composition root adopts the new calendar inside the pipeline
/// gate's exclusive section (`AppEnvironment+TimeZone.swift`); the scene and its reload budget follow it from then on.
@Suite("Time-zone change: the scene and the reload budget adopt the new calendar", .serialized)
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
}
