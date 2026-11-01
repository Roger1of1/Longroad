import Foundation
import Ingestion
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// Research BG-1 (1 November 2026): the background refresh's record (`BackgroundRefreshStats`: the grants, their delay after the
/// request, the time used, the expirations, the endings and the steps that lacked time, a bounded window), the hub's result that
/// feeds it (`TriggerHub.backgroundRefreshResult`, with the existing hub harness and fakes), the expiration handed over before
/// the composition root exists (`BackgroundTaskGrant`), and the HealthKit observer deliveries per type and day
/// (`ObserverDeliveryCounts`).
@Suite("Background refresh record and observer deliveries (research BG-1)", .serialized)
struct BackgroundRefreshRecordTests {

    // MARK: - The record

    @Test("The record keeps the latest 50 runs, oldest first; the lifetime counts go on")
    func windowIsBounded() {
        let defaults = makeDefaults()
        let start = Fixture.at(day: 0, hour: 7)
        for day in 0..<60 {
            let startedAt = start.addingTimeInterval(Double(day) * 86_400)
            BackgroundRefreshStats.recordGrant(in: defaults, startedAt: startedAt, calendar: Fixture.calendar)
            BackgroundRefreshStats.recordFinish(
                in: defaults, startedAt: startedAt, at: startedAt.addingTimeInterval(3), result: BackgroundRefreshResult(ending: .succeeded),
                calendar: Fixture.calendar
            )
        }
        let stats = BackgroundRefreshStats.load(from: defaults)
        #expect(AppCoreConstants.Diagnostics.backgroundRunsKept == 50)
        #expect(stats.recent.count == 50)
        #expect(stats.runs == 60 && stats.succeeded == 60 && stats.unfinished == 0)
        #expect(stats.recent.first?.startedAt == start.addingTimeInterval(10 * 86_400), "the ten oldest dropped")
        #expect(stats.recent.last?.startedAt == start.addingTimeInterval(59 * 86_400))
        #expect(stats.recent.allSatisfy { $0.secondsUsed == 3 && $0.ending == "succeeded" })
        // A finish for a run in the window touches only that run.
        let kept = start.addingTimeInterval(30 * 86_400)
        BackgroundRefreshStats.recordExpiration(in: defaults, startedAt: kept, at: kept.addingTimeInterval(29), calendar: Fixture.calendar)
        let after = BackgroundRefreshStats.load(from: defaults)
        #expect(after.recent.count == 50 && after.runs == 60 && after.expired == 1)
        #expect(after.recent.filter(\.expired).map(\.startedAt) == [kept])
    }

    @Test("Encoding: a value written before BG-1 decodes with its counts and an empty window; the record round-trips; unknown endings and steps from a later version still decode")
    func encodingIsAdditive() throws {
        let defaults = makeDefaults()
        let before = Data(#"{"runs":7,"succeeded":5,"failed":1,"lastRunDay":"2026-02-27"}"#.utf8)
        defaults.defaults.set(before, forKey: AppCoreConstants.Diagnostics.backgroundRefreshStatsKey)
        var stats = BackgroundRefreshStats.load(from: defaults)
        #expect(stats.runs == 7 && stats.succeeded == 5 && stats.failed == 1 && stats.unfinished == 1)
        #expect(stats.lastRunDay == "2026-02-27" && stats.expired == 0 && stats.recent.isEmpty && stats.requestedEarliestBegin == nil)

        // The next grant adds to the old counts.
        let startedAt = Fixture.at(day: 0, hour: 7.5)
        BackgroundRefreshStats.recordGrant(in: defaults, startedAt: startedAt, calendar: Fixture.calendar)
        stats = BackgroundRefreshStats.load(from: defaults)
        #expect(stats.runs == 8 && stats.recent.count == 1 && stats.lastRunDay == "2026-03-01")

        // Round trip of a full record.
        var full = BackgroundRefreshStats()
        full.runs = 3
        full.expired = 1
        full.requestedEarliestBegin = Fixture.at(day: 0, hour: 7.2)
        full.recent = [
            BackgroundRefreshRun(
                startedAt: startedAt, day: "2026-03-01", afterRequest: 1_080, secondsUsed: 4.5, ending: "succeeded",
                expiredAfter: nil, skipped: ["lateFill"], pastLimit: ["report"]
            ),
            BackgroundRefreshRun(startedAt: startedAt.addingTimeInterval(86_400), day: "2026-03-02", expiredAfter: 29.9),
        ]
        let data = try JSONEncoder().encode(full)
        #expect(try JSONDecoder().decode(BackgroundRefreshStats.self, from: data) == full)

        // A later version's ending and step are kept as their raw values, not refused.
        let later = Data(#"""
        {"runs":1,"succeeded":0,"failed":1,"expired":0,"recent":[{"startedAt":794000000,"day":"2026-03-01",
         "ending":"someLaterEnding","skipped":["someLaterStep"],"pastLimit":[]}]}
        """#.utf8)
        let decoded = try JSONDecoder().decode(BackgroundRefreshStats.self, from: later)
        #expect(decoded.recent.first?.ending == "someLaterEnding" && decoded.recent.first?.skipped == ["someLaterStep"])
    }

    @Test("A grant measures its delay after the latest request's earliest begin date; none before any request, nor before the request")
    func delayAfterRequest() {
        let defaults = makeDefaults()
        let firstGrant = Fixture.at(day: 0, hour: 7)
        BackgroundRefreshStats.recordGrant(in: defaults, startedAt: firstGrant, calendar: Fixture.calendar)
        BackgroundRefreshStats.recordRequest(in: defaults, earliestBeginDate: Fixture.at(day: 1, hour: 7.2))
        let secondGrant = Fixture.at(day: 1, hour: 7.5)
        BackgroundRefreshStats.recordGrant(in: defaults, startedAt: secondGrant, calendar: Fixture.calendar)
        // A grant before the request it would answer (a request replaced after the system chose to run): no delay.
        BackgroundRefreshStats.recordRequest(in: defaults, earliestBeginDate: Fixture.at(day: 3, hour: 7.2))
        BackgroundRefreshStats.recordGrant(in: defaults, startedAt: Fixture.at(day: 2, hour: 7), calendar: Fixture.calendar)
        let runs = BackgroundRefreshStats.load(from: defaults).recent
        #expect(runs.count == 3)
        #expect(runs[0].afterRequest == nil)
        #expect(abs((runs[1].afterRequest ?? 0) - 0.3 * 3_600) < 0.001)
        #expect(runs[2].afterRequest == nil)
    }

    // MARK: - The hub's result, through the runner

    struct Rig {
        let scene: SceneServiceTests.Harness
        let coordinator: FakeSettlementPerformer
        let hub: TriggerHub
        let runner: BackgroundRefreshRunner
        let stats: SharedDefaults
        let lateFill: CallCounter
        let backfillRuns: CallCounter

        init(delay: Duration? = nil, timeout: TimeInterval = AppCoreConstants.Background.networkTimeout, locked: Bool = false) async throws {
            scene = try await SceneServiceTests.Harness(protectedDataAvailable: { !locked })
            try await scene.seedNormalDay()
            await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
            coordinator = FakeSettlementPerformer(result: .settled(CycleID("cycle-0")), delay: delay)
            let lateFill = CallCounter()
            let backfillRuns = CallCounter()
            self.lateFill = lateFill
            self.backfillRuns = backfillRuns
            hub = TriggerHub(
                coordinator: coordinator, scene: scene.service, health: scene.health, now: scene.clock.closure,
                backfill: {
                    backfillRuns.increment()
                    return .alreadyCompleted
                },
                lateOutcomes: { lateFill.increment() }, followUps: makeDefaults()
            )
            stats = makeDefaults()
            runner = BackgroundRefreshRunner(
                scheduler: FakeBackgroundTaskScheduler(), hub: hub, store: scene.store, now: scene.clock.closure,
                calendar: Fixture.calendar, timeout: timeout, statsDefaults: stats
            )
        }

        var lastRun: BackgroundRefreshRun? { BackgroundRefreshStats.load(from: stats).recent.last }
    }

    @Test("A deadline near: the settlement and the scene run, the late fill and the backfill are skipped, and the run's record names them")
    func nearDeadlineRecordsSkippedSteps() async throws {
        let rig = try await Rig()
        let grantedAt = rig.scene.clock.now.addingTimeInterval(-22)
        // 3 s left (under the 5 s reserve for optional steps).
        #expect(await rig.runner.run(deadline: rig.scene.clock.now.addingTimeInterval(3), grantedAt: grantedAt))
        #expect(rig.lateFill.count == 0 && rig.backfillRuns.count == 0)
        let run = try #require(rig.lastRun)
        #expect(run.startedAt == grantedAt)
        #expect(run.ending == "succeeded")
        #expect(run.skipped == [PipelineStep.lateFill.rawValue, PipelineStep.backfill.rawValue])
        #expect(run.pastLimit.isEmpty)
        #expect(abs((run.secondsUsed ?? 0) - 22) < 0.001, "from the grant to the end, on the test clock")
        #expect(!run.expired)

        // A whole budget: nothing skipped.
        #expect(await rig.runner.run(deadline: rig.scene.clock.now.addingTimeInterval(AppCoreConstants.Background.taskBudget)))
        let whole = try #require(rig.lastRun)
        #expect(whole.skipped.isEmpty && whole.pastLimit.isEmpty && whole.ending == "succeeded")
        let stats = BackgroundRefreshStats.load(from: rig.stats)
        #expect(stats.runs == 2 && stats.succeeded == 2 && stats.recent.count == 2)
        #expect(stats.requestedEarliestBegin != nil, "the runner's resubmission is recorded as the next request")
    }

    @Test("No time left at all: the settlement is skipped and the run ends out of time; a settlement past its limit is recorded past it", .timeLimit(.minutes(1)))
    func outOfTimeEndings() async throws {
        let rig = try await Rig(delay: .milliseconds(300), timeout: 0.05)
        #expect(await rig.runner.run(deadline: rig.scene.clock.now) == false)
        let skipped = try #require(rig.lastRun)
        #expect(skipped.ending == "outOfTime" && skipped.skipped == ["settlement"] && skipped.pastLimit.isEmpty)
        #expect(await rig.coordinator.triggers.isEmpty)

        rig.scene.clock.advance(by: 60)
        #expect(await rig.runner.run() == false)
        let past = try #require(rig.lastRun)
        #expect(past.ending == "outOfTime" && past.pastLimit == ["settlement"] && past.skipped.isEmpty)
        let stats = BackgroundRefreshStats.load(from: rig.stats)
        #expect(stats.runs == 2 && stats.failed == 2 && stats.succeeded == 0)
    }

    @Test("A locked device ends the run as locked; a hub refused by the gate as gateClosed")
    func lockedAndGateEndings() async throws {
        let locked = try await Rig(locked: true)
        #expect(await locked.hub.backgroundRefreshResult() == BackgroundRefreshResult(ending: .locked))
        #expect(await locked.runner.run() == false)
        #expect(locked.lastRun?.ending == "locked")

        let rig = try await Rig()
        let gate = PipelineGate(handoverTimeout: 1)
        let superseded = TriggerHub(
            coordinator: rig.coordinator, scene: rig.scene.service, health: rig.scene.health, now: rig.scene.clock.closure, gate: gate
        )
        _ = gate.issueGeneration()
        #expect(await superseded.backgroundRefreshResult() == BackgroundRefreshResult(ending: .gateClosed))
        #expect(await superseded.backgroundRefresh() == false)
    }

    // MARK: - The expiration handed over

    @Test("BackgroundTaskGrant: an expiration before the recorder attaches is recorded when it does; after, at once; only the first counts")
    func grantHandsOverTheExpiration() {
        let start = Fixture.at(day: 0, hour: 7)
        let early = BackgroundTaskGrant(startedAt: start)
        let earlyCalls = CallCounter()
        early.expire(at: start.addingTimeInterval(29))
        early.expire(at: start.addingTimeInterval(30))
        early.onExpiration { at in
            #expect(at == start.addingTimeInterval(29))
            earlyCalls.increment()
        }
        #expect(earlyCalls.count == 1)

        let late = BackgroundTaskGrant(startedAt: start)
        let lateCalls = CallCounter()
        late.onExpiration { _ in lateCalls.increment() }
        #expect(lateCalls.count == 0)
        late.expire(at: start.addingTimeInterval(29))
        late.expire(at: start.addingTimeInterval(31))
        #expect(lateCalls.count == 1)

        // Wired to the record: the run shows the expiration 29 s after its grant.
        let defaults = makeDefaults()
        let grant = BackgroundTaskGrant(startedAt: start)
        grant.expire(at: start.addingTimeInterval(29))
        BackgroundRefreshStats.recordGrant(in: defaults, startedAt: start, calendar: Fixture.calendar)
        grant.onExpiration { at in
            BackgroundRefreshStats.recordExpiration(in: defaults, startedAt: start, at: at, calendar: Fixture.calendar)
        }
        let stats = BackgroundRefreshStats.load(from: defaults)
        #expect(stats.expired == 1 && stats.recent.first?.expiredAfter == 29)
    }

    // MARK: - Observer deliveries

    @Test("Observer deliveries: counted per type and local day, the latest 14 days kept; the summary per type")
    func observerDeliveriesPerTypeAndDay() {
        let defaults = makeDefaults()
        for _ in 0..<3 {
            ObserverDeliveryCounts.record("stepCount", in: defaults, at: Fixture.at(day: 0, hour: 9), calendar: Fixture.calendar)
        }
        ObserverDeliveryCounts.record("sleepAnalysis", in: defaults, at: Fixture.at(day: 0, hour: 7), calendar: Fixture.calendar)
        ObserverDeliveryCounts.record("stepCount", in: defaults, at: Fixture.at(day: 1, hour: 9), calendar: Fixture.calendar)
        var counts = ObserverDeliveryCounts.load(from: defaults)
        #expect(counts.days == ["2026-03-01": ["stepCount": 3, "sleepAnalysis": 1], "2026-03-02": ["stepCount": 1]])
        #expect(counts.perType == [
            ObserverDeliveryCounts.TypeSummary(type: "sleepAnalysis", days: 1, deliveries: 1, mostInADay: 1),
            ObserverDeliveryCounts.TypeSummary(type: "stepCount", days: 2, deliveries: 4, mostInADay: 3),
        ])

        // 14 days on, day 0 leaves the window (days 1…14 are the latest 14); day 1 stays until the next day.
        #expect(AppCoreConstants.Diagnostics.observerDeliveryDays == 14)
        ObserverDeliveryCounts.record("heartRate", in: defaults, at: Fixture.at(day: 14, hour: 9), calendar: Fixture.calendar)
        counts = ObserverDeliveryCounts.load(from: defaults)
        #expect(counts.days.keys.sorted() == ["2026-03-02", "2026-03-15"])
        ObserverDeliveryCounts.record("heartRate", in: defaults, at: Fixture.at(day: 15, hour: 9), calendar: Fixture.calendar)
        #expect(ObserverDeliveryCounts.load(from: defaults).days.keys.sorted() == ["2026-03-15", "2026-03-16"])

        // Undecodable: empty, and the next delivery starts afresh.
        defaults.defaults.set(Data("坏".utf8), forKey: AppCoreConstants.Diagnostics.observerDeliveriesKey)
        #expect(ObserverDeliveryCounts.load(from: defaults) == ObserverDeliveryCounts())
    }
}
