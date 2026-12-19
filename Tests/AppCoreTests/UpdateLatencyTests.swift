import Foundation
import Ingestion
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// How fast the picture follows the body (30 October 2026, `docs/research/2026-10-30-update-latency.md`): widget reloads only for
/// visible changes and free in the foreground, the live refresh while the app is open, and the refreshes after a sleep write and
/// a check-in.
@Suite("Update latency", .serialized)
struct UpdateLatencyTests {

    // MARK: - Fixtures

    /// Sitting all morning: 0 steps and HR 60 in every bucket from 07:00 for `count` buckets, with `extraSteps` added to the
    /// first nine (07:00–07:40, long final: they move the position only).
    private static func sitting(_ harness: SceneServiceTests.Harness, count: Int = 60, extraSteps: Double = 0) async {
        var steps: [Date: Double] = [:]
        var heartRate: [Date: Double] = [:]
        for index in 0..<count {
            let start = Fixture.at(day: 0, hour: 7).addingTimeInterval(Double(index) * 300)
            steps[start] = index < 9 ? extraSteps : 0
            heartRate[start] = 60
        }
        await harness.querying.setBucketStatistics(steps, for: .stepCount)
        await harness.querying.setBucketStatistics(heartRate, for: .heartRate)
    }

    private static func reloadReasons(_ harness: SceneServiceTests.Harness) async throws -> [String] {
        try await harness.store.events(kind: AppCoreConstants.Events.sceneReloadKind).map { event in
            try JSONDecoder().decode(SceneReloadEvent.self, from: event.detail).reason
        }
    }

    // MARK: - Widget reloads

    @Test("A posture / position refresh that changes nothing visible sends no reload, spends no budget and records no degradation")
    func noOpRefreshSendsNoReload() async throws {
        let harness = try await SceneServiceTests.Harness()
        try await harness.seedNormalDay()
        await Self.sitting(harness)

        try await harness.service.refreshPosition(reason: .postureOrPosition)
        #expect(await harness.reloader.reloadCount == 1, "the first refresh has no earlier reload to compare with")
        harness.clock.advance(by: 11 * 60)
        try await harness.service.refreshPosition(reason: .postureOrPosition)

        #expect(await harness.reloader.reloadCount == 1)
        #expect(await harness.budget.countsToday() == [.postureOrPosition: 1])
        #expect(try await harness.degradedCount(key: AppCoreConstants.Events.reloadBudgetExceededKey) == 0)
        let (row, _) = try await harness.latestSnapshot()
        #expect(row.generatedAt == Fixture.at(day: 0, hour: 10).addingTimeInterval(11 * 60), "the snapshot is written all the same")
    }

    @Test("Position moves below the visible threshold add up against the last reload until they show")
    func smallMovesAddUp() async throws {
        let harness = try await SceneServiceTests.Harness()
        try await harness.seedNormalDay()
        await Self.sitting(harness)
        try await harness.service.refreshPosition(reason: .postureOrPosition)

        // 288 steps more each time. On the fixture ladder a step below 4,000 moves the figure 0.2133/4000 ÷ 2.0181 ≈ 2.64e-5 of the
        // road, so the moves are 0.0076, 0.0152 and 0.0228 against the last reload: only the third passes 0.02.
        for round in 1...3 {
            harness.clock.advance(by: 11 * 60)
            await Self.sitting(harness, extraSteps: 32 * Double(round))
            try await harness.service.refreshPosition(reason: .postureOrPosition)
            #expect(await harness.reloader.reloadCount == (round < 3 ? 1 : 2), "round \(round)")
        }
    }

    @Test("The last reload's timeline has ended (past 04:00): the widget shows the placeholder, so the same picture reloads")
    func endedTimelineCountsAsChanged() throws {
        let record = WidgetReloadRecord(defaults: makeDefaults())
        let base = SceneParameters(
            slopeTier: .steady, position: 0.4, projectedPosition: nil, weather: .clear, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .reading, keyframePhase: 0, sketch: [], figureOpacity: 1,
            subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
        func snapshot(at date: Date) -> SceneSnapshot {
            SceneSnapshot(
                base: base, generatedAt: date, weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil,
                eveningSubtitle: nil
            )
        }
        #expect(record.changes(to: snapshot(at: Fixture.at(day: 0, hour: 10)), at: Fixture.at(day: 0, hour: 10), calendar: Fixture.calendar))
        record.save(snapshot(at: Fixture.at(day: 0, hour: 10)))
        let later = Fixture.at(day: 0, hour: 23)
        #expect(!record.changes(to: snapshot(at: later), at: later, calendar: Fixture.calendar))
        let nextMorning = Fixture.at(day: 1, hour: 4.5)
        #expect(record.changes(to: snapshot(at: nextMorning), at: nextMorning, calendar: Fixture.calendar))
        #expect(
            WidgetReloadRecord.widgetHorizon(after: Fixture.at(day: 0, hour: 10), calendar: Fixture.calendar) == Fixture.at(day: 1, hour: 4)
        )
    }

    @Test("In the foreground posture / position and settlement reloads go as .foreground: no 10-minute spacing, no daily caps")
    func foregroundReloadsAreFree() async throws {
        let harness = try await SceneServiceTests.Harness(appInForeground: { true })
        try await harness.seedNormalDay()
        await Self.sitting(harness)

        try await harness.service.refreshAfterSettlement()
        for round in 1...4 {
            harness.clock.advance(by: 120)
            // 1,080 steps more each time: 0.0285 of the road on the fixture ladder (≈ 2.64e-5 a step below 4,000), visible.
            await Self.sitting(harness, extraSteps: 120 * Double(round))
            try await harness.service.refreshPosition(reason: .postureOrPosition)
        }

        #expect(await harness.reloader.reloadCount == 5)
        #expect(await harness.budget.countsToday() == [.foreground: 5])
        let reasons = try await Self.reloadReasons(harness)
        #expect(reasons == ["settlement.foreground"] + Array(repeating: "postureOrPosition.foreground", count: 4))
        #expect(try await harness.degradedCount(key: AppCoreConstants.Events.reloadBudgetExceededKey) == 0)
    }

    @Test("Sessions, exercise ends and the age line keep their own reasons in the foreground")
    func eventReasonsStayTheirOwn() {
        for reason in [ReloadBudget.Reason.sessionStart, .sessionEnd, .exerciseEnd, .ageLine] {
            #expect(SceneService.budgetReason(for: reason, appInForeground: true) == reason)
        }
        #expect(SceneService.budgetReason(for: .settlement, appInForeground: false) == .settlement)
        #expect(SceneService.budgetReason(for: .postureOrPosition, appInForeground: false) == .postureOrPosition)
    }

    @Test("The .foreground budget reason is always permitted and counted, outside the daily total target")
    func foregroundBudgetReason() async {
        let clock = TestClock(Fixture.at(day: 0, hour: 8))
        let budget = ReloadBudget(defaults: makeDefaults(), now: clock.closure, calendar: Fixture.calendar)
        for _ in 0..<40 {
            #expect(await budget.permit(.foreground) != nil)
        }
        #expect(await budget.permit(.postureOrPosition) != nil, "the background slots are untouched")
        #expect(await budget.countsToday() == [.foreground: 40, .postureOrPosition: 1])
    }

    // MARK: - Poses that change with time (SceneEngine 3.9.0)

    @Test("A snapshot carries the pose's own changes: sitting all morning, resting from bedtime − 30 minutes to the widget's horizon")
    func snapshotCarriesBasePostureTimeline() async throws {
        let harness = try await SceneServiceTests.Harness()
        try await harness.seedNormalDay()
        await Self.sitting(harness)
        try await harness.service.refreshPosition(reason: .postureOrPosition)

        let (_, snapshot) = try await harness.latestSnapshot()
        #expect(snapshot.base.posture == .reading)
        #expect(snapshot.basePostureTimeline == [
            PostureInterval(start: Fixture.at(day: 0, hour: 22.5), end: Fixture.at(day: 1, hour: 4), posture: .resting, positionDelta: 0),
        ])
        #expect(SceneTimelineBuilder.parameters(at: Fixture.at(day: 0, hour: 22.5), snapshot: snapshot).posture == .resting)
        #expect(SceneTimelineBuilder.parameters(at: Fixture.at(day: 0, hour: 22), snapshot: snapshot).posture == .reading)
    }

    @Test("A session snapshot carries no pose schedule: the session's timeline is the pose")
    func sessionSnapshotHasNoSchedule() async throws {
        let harness = try await FocusSessionServiceTests.Harness()
        _ = try await harness.service.start(kind: .reading)
        let (_, snapshot) = try await harness.scene.latestSnapshot()
        #expect(!snapshot.postureTimeline.isEmpty)
        #expect(snapshot.basePostureTimeline == nil)
    }

    // MARK: - Live refresh

    @Test("Live refresh schedule: 20 s after each 5-minute bucket ends; due when no refresh started since")
    func liveRefreshSchedule() {
        let ten = Fixture.at(day: 0, hour: 10)
        #expect(LiveSceneRefresh.latestDue(atOrBefore: ten) == ten.addingTimeInterval(-280))
        #expect(LiveSceneRefresh.nextDue(after: ten) == ten.addingTimeInterval(20))
        #expect(LiveSceneRefresh.nextDue(after: ten.addingTimeInterval(20)) == ten.addingTimeInterval(320))
        #expect(LiveSceneRefresh.isDue(lastRefreshAt: nil, now: ten))
        #expect(!LiveSceneRefresh.isDue(lastRefreshAt: ten.addingTimeInterval(-100), now: ten))
        #expect(LiveSceneRefresh.isDue(lastRefreshAt: ten, now: ten.addingTimeInterval(20)))
        #expect(!LiveSceneRefresh.isDue(lastRefreshAt: ten.addingTimeInterval(20), now: ten.addingTimeInterval(300)))
    }

    @Test("TriggerHub.liveRefresh refreshes the position once per bucket, not again until the next bucket has ended")
    func liveRefreshRunsOncePerBucket() async throws {
        let harness = try await TriggerHubTests.Harness()
        #expect(await harness.hub.liveRefresh() == true)
        let first = try #require(try await harness.scene.store.latestSceneSnapshot())
        #expect(first.reason == "postureOrPosition")
        #expect(await harness.coordinator.triggers.isEmpty, "the live refresh never settles")

        harness.scene.clock.advance(by: 15)
        #expect(await harness.hub.liveRefresh() == false, "an earlier refresh already read this bucket")
        harness.scene.clock.advance(by: 5)   // 10:00:20: the 09:55 bucket's end plus the delay
        #expect(await harness.hub.liveRefresh() == true)
        harness.scene.clock.advance(by: 200)
        #expect(await harness.hub.liveRefresh() == false)
        harness.scene.clock.advance(by: 100)   // 10:05:20
        #expect(await harness.hub.liveRefresh() == true)
        #expect(try await harness.scene.store.latestSceneSnapshot()?.generatedAt == Fixture.at(day: 0, hour: 10).addingTimeInterval(320))
    }

    // MARK: - Sleep writes and check-ins

    @Test("A sleep delivery without a new settlement (a nap, a wake still waiting for its score) refreshes the position")
    func sleepDeliveryWithoutNewSettlementRefreshes() async throws {
        for result in [SettlementResult.alreadySettled(CycleID("cycle-0")), .pending(nextAttempt: nil)] {
            let harness = try await TriggerHubTests.Harness(result: result)
            await harness.scene.querying.setLatestCategoryEnd(Fixture.at(day: 0, hour: 9.5))

            await harness.hub.healthObserverFired(identifier: "sleepAnalysis")

            #expect(await harness.coordinator.triggers == [.healthKitSleepObserver])
            let row = try #require(try await harness.scene.store.latestSceneSnapshot(), "\(result)")
            #expect(row.reason == "postureOrPosition")
            #expect(await harness.scene.budget.countsToday()[.settlement] == nil)
        }
    }

    @Test("A check-in refreshes the scene at once; with a refresh in flight it refreshes again after it (a fresh read)")
    func checkInRefreshesFreshly() async throws {
        let harness = try await TriggerHubTests.Harness()
        await harness.hub.checkInRecorded()
        #expect(try await harness.scene.store.latestSceneSnapshot()?.reason == "postureOrPosition")
        #expect(await Self.intradayQueries(harness) == 2)

        // A position refresh hangs on its workout query; the check-in lands meanwhile.
        await harness.scene.querying.setWorkoutDelays([.milliseconds(600)])
        harness.scene.clock.advance(by: 60)
        async let delivery: Void = harness.hub.healthObserverFired(identifier: "stepCount")
        try await Task.sleep(for: .milliseconds(150))
        await harness.hub.checkInRecorded()
        await delivery
        #expect(await Self.intradayQueries(harness) == 6, "the check-in did not settle for the refresh that read before it")
    }

    /// Intraday bucket queries (steps and heart rate: two per refresh); the 14-day baseline query is not counted.
    private static func intradayQueries(_ harness: TriggerHubTests.Harness) async -> Int {
        await harness.scene.querying.bucketStatisticsCalls.filter { $0.range.lowerBound >= Fixture.at(day: 0, hour: 0) }.count
    }
}
