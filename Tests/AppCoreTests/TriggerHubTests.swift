import Foundation
import HealthKitSource
import Ingestion
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 触发中枢：假编排器（记录触发源）+ 真场景服务（内存库）+ 假 HealthKit 查询层。
@Suite("触发中枢（规格 11.4 / 11.5）", .serialized)
struct TriggerHubTests {

    struct Harness {
        let scene: SceneServiceTests.Harness
        let coordinator: FakeSettlementPerformer
        let hub: TriggerHub

        init(
            result: SettlementResult = .alreadySettled(CycleID("cycle-0")), delay: Duration? = nil,
            protectedDataAvailable: @escaping @Sendable () async -> Bool = { true }
        ) async throws {
            scene = try await SceneServiceTests.Harness(protectedDataAvailable: protectedDataAvailable)
            try await scene.seedNormalDay()
            await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
            coordinator = FakeSettlementPerformer(result: result, delay: delay)
            hub = TriggerHub(coordinator: coordinator, scene: scene.service, health: scene.health, now: scene.clock.closure)
        }
    }

    @Test("触发中枢：sleepAnalysis 无 WHOOP 12 小时内写入时不结算；13 小时前的写入也不算")
    func sleepObserverRequiresRecentWhoopWrite() async throws {
        let harness = try await Harness(result: .settled(CycleID("cycle-0")))
        await harness.scene.querying.setLatestCategoryEnd(nil)
        await harness.hub.healthObserverFired(identifier: "sleepAnalysis")
        #expect(await harness.coordinator.triggers.isEmpty)

        await harness.scene.querying.setLatestCategoryEnd(Fixture.at(day: 0, hour: 10).addingTimeInterval(-13 * 3_600))
        await harness.hub.healthObserverFired(identifier: "sleepAnalysis")
        #expect(await harness.coordinator.triggers.isEmpty)
        // 过滤只问 WHOOP 写的样本。
        let calls = await harness.scene.querying.latestSampleEndCalls
        #expect(calls.count == 2)
        #expect(calls.allSatisfy { $0.category == .sleepAnalysis && $0.sources.map(\.bundleIdentifier) == ["com.whoop.iphone"] })
        #expect(try await harness.scene.store.latestSceneSnapshot() == nil, "没结算就没有场景刷新")
    }

    @Test("触发中枢：sleepAnalysis 有 12 小时内 WHOOP 写入时以 healthKitSleepObserver 结算并刷新场景")
    func sleepObserverSettlesWhenRecent() async throws {
        let harness = try await Harness(result: .settled(CycleID("cycle-0")))
        await harness.scene.querying.setLatestCategoryEnd(Fixture.at(day: 0, hour: 7.2))

        await harness.hub.healthObserverFired(identifier: "sleepAnalysis")

        #expect(await harness.coordinator.triggers == [.healthKitSleepObserver])
        let row = try #require(try await harness.scene.store.latestSceneSnapshot())
        #expect(row.reason == "settlement")
        #expect(await harness.scene.reloader.reloadCount == 1)
    }

    @Test("Sleep observer on a locked device (research HK-1): the filter's read throws the lock, nothing settles and no scene is written; after the unlock the next delivery settles")
    func sleepObserverWhileLockedSettlesNothing() async throws {
        let harness = try await Harness(result: .settled(CycleID("cycle-0")))
        await harness.scene.querying.setLatestCategoryEnd(Fixture.at(day: 0, hour: 7.2))
        await harness.scene.querying.setLatestCategoryEndError(HealthSourceError.protectedDataUnavailable)

        await harness.hub.healthObserverFired(identifier: "sleepAnalysis")
        #expect(await harness.coordinator.triggers.isEmpty, "a locked read is not taken for a recent or an absent night")
        #expect(await harness.scene.querying.latestSampleEndCalls.count == 1)
        #expect(try await harness.scene.store.latestSceneSnapshot() == nil)
        #expect(await harness.scene.reloader.reloadCount == 0)

        await harness.scene.querying.setLatestCategoryEndError(nil)
        await harness.hub.healthObserverFired(identifier: "sleepAnalysis")
        #expect(await harness.coordinator.triggers == [.healthKitSleepObserver])
        #expect(try await harness.scene.store.latestSceneSnapshot()?.reason == "settlement")
    }

    @Test("触发中枢：workoutType 交付触发 exerciseEnded（只认最近 1 小时内结束的 Apple 锻炼）")
    func workoutDeliveryTriggersExerciseEnded() async throws {
        let harness = try await Harness()
        await harness.hub.healthObserverFired(identifier: "workoutType")
        #expect(try await harness.scene.store.latestSceneSnapshot() == nil, "没有刚结束的锻炼，忽略")

        await harness.scene.querying.setWorkouts([WorkoutRecord(
            workoutID: WorkoutID("apple:run"), start: Fixture.at(day: 0, hour: 9), end: Fixture.at(day: 0, hour: 9.75),
            sport: "running", strain: nil, zoneDurations: [], source: .appleWatch
        )])
        await harness.hub.healthObserverFired(identifier: "workoutType")

        let row = try #require(try await harness.scene.store.latestSceneSnapshot())
        #expect(row.reason == "exerciseEnd")
        #expect(await harness.scene.service.recognitionState().lastExerciseEnd == Fixture.at(day: 0, hour: 9.75))
        #expect(await harness.coordinator.triggers.isEmpty, "锻炼交付不结算")
    }

    @Test("触发中枢：前台 = settle(.foreground) + 姿态刷新；已结算时只刷位置不刷场景")
    func foregroundSettlesAndRefreshesPosition() async throws {
        let harness = try await Harness(result: .alreadySettled(CycleID("cycle-0")))
        await harness.hub.appBecameActive()
        #expect(await harness.coordinator.triggers == [.foreground])
        let row = try #require(try await harness.scene.store.latestSceneSnapshot())
        #expect(row.reason == "postureOrPosition")
        #expect(await harness.scene.reloader.reloadCount == 1)

        await harness.coordinator.setResult(.provisional(CycleID("cycle-0")))
        harness.scene.clock.advance(by: 60)
        await harness.hub.protectedDataAvailable()
        #expect(await harness.coordinator.triggers == [.foreground, .protectedDataAvailable])
        let latest = try #require(try await harness.scene.store.latestSceneSnapshot())
        #expect(latest.reason == "settlement")
    }

    @Test("触发中枢：stepCount / heartRate 交付走位置刷新；vo2Max 交付不做事")
    func stepAndHeartRateDeliveriesRefreshPosition() async throws {
        let harness = try await Harness()
        await harness.hub.healthObserverFired(identifier: "vo2Max")
        #expect(try await harness.scene.store.latestSceneSnapshot() == nil)

        await harness.hub.healthObserverFired(identifier: "stepCount")
        let first = try #require(try await harness.scene.store.latestSceneSnapshot())
        #expect(first.reason == "postureOrPosition")
        harness.scene.clock.advance(by: 60)
        await harness.hub.healthObserverFired(identifier: "heartRate")
        let second = try #require(try await harness.scene.store.latestSceneSnapshot())
        #expect(second.generatedAt == Fixture.at(day: 0, hour: 10).addingTimeInterval(60))
        #expect(await harness.coordinator.triggers.isEmpty)
    }

    // MARK: - 场景刷新合并

    /// 日内桶查询（步数、心率）的次数：每次场景刷新两次；14 天 HR_base 查询不算。
    private static func intradayQueries(_ harness: Harness) async -> Int {
        await harness.scene.querying.bucketStatisticsCalls.filter { $0.range.lowerBound >= Fixture.at(day: 0, hour: 0) }.count
    }

    @Test("新结算只刷一遍场景：按结算写快照、只扣一次 reload，不再紧跟一次位置刷新")
    func newSettlementRefreshesSceneOnce() async throws {
        let harness = try await Harness(result: .settled(CycleID("cycle-0")))
        await harness.hub.appBecameActive()

        let row = try #require(try await harness.scene.store.latestSceneSnapshot())
        #expect(row.reason == "settlement")
        #expect(await harness.scene.reloader.reloadCount == 1)
        #expect(await harness.scene.budget.countsToday() == [.settlement: 1])
        #expect(await Self.intradayQueries(harness) == 2, "一次完整刷新")
    }

    @Test("解锁即回前台：两个触发并发拿到编排器合并后的同一个新结算，场景按结算只刷一次、结算 reload 只扣一次")
    func concurrentTriggersShareOneSettlementRefresh() async throws {
        let harness = try await Harness(result: .settled(CycleID("cycle-0")))
        // Both have begun before either settlement is back. A delay of 200 ms did not see to that on a busy machine (1 January 2027).
        await harness.coordinator.setTogether(2)
        async let foreground: Void = harness.hub.appBecameActive()
        async let unlocked: Void = harness.hub.protectedDataAvailable()
        _ = await (foreground, unlocked)

        #expect(await harness.coordinator.triggers.count == 2)
        #expect(await harness.scene.budget.countsToday()[.settlement] == 1)
        #expect(await harness.scene.reloader.reloadCount == 1)
        #expect(await Self.intradayQueries(harness) == 2)
    }

    @Test("Two triggers sharing one settlement, the second returning after the first's refresh has ended: still one refresh (Xcode Cloud build 14)")
    func lateSecondTriggerIsCoveredByTheEndedRefresh() async throws {
        let harness = try await Harness(result: .settled(CycleID("cycle-0")))
        // Whichever settles first returns at once and refreshes the scene; the other returns 1.5 s later, long after that refresh.
        await harness.coordinator.setDelays([.milliseconds(10), .milliseconds(1_500)])
        async let foreground: Void = harness.hub.appBecameActive()
        async let unlocked: Void = harness.hub.protectedDataAvailable()
        _ = await (foreground, unlocked)

        #expect(await harness.coordinator.triggers.count == 2)
        #expect(await harness.scene.budget.countsToday() == [.settlement: 1], "no position refresh after it")
        #expect(await harness.scene.reloader.reloadCount == 1)
        #expect(await Self.intradayQueries(harness) == 2, "one full refresh")
    }

    @Test("连续的需重授权：只有第一次按结算刷新（扣结算预算、换字幕），之后降为位置刷新")
    func repeatedReauthorizationDowngradesToPositionRefresh() async throws {
        let harness = try await Harness(result: .needsReauthorization)
        await harness.hub.appBecameActive()
        harness.scene.clock.advance(by: 11 * 60)
        await harness.hub.appBecameActive()

        let counts = await harness.scene.budget.countsToday()
        #expect(counts[.settlement] == 1)
        #expect(counts[.postureOrPosition] == 1)
        #expect(try await harness.scene.store.latestSceneSnapshot()?.reason == "postureOrPosition")
    }

    @Test("观察者成批交付（步数与心率同时到）复用在飞的位置刷新，只刷一次；restingHeartRate 交付不刷场景")
    func batchedDeliveriesShareOneRefresh() async throws {
        let harness = try await Harness()
        await harness.hub.healthObserverFired(identifier: "restingHeartRate")
        #expect(try await harness.scene.store.latestSceneSnapshot() == nil, "静息心率一天一个值、结算时消费，不是场景的输入")

        // The first refresh hangs on its workouts until the second delivery is in: a whole refresh takes a few milliseconds here, and now and
        // then it was over before the second one began (one run in ten, 1 January 2027).
        await harness.scene.querying.setWorkoutDelays([.milliseconds(600)])
        async let steps: Void = harness.hub.healthObserverFired(identifier: "stepCount")
        async let heart: Void = harness.hub.healthObserverFired(identifier: "heartRate")
        _ = await (steps, heart)

        #expect(try await harness.scene.store.latestSceneSnapshot()?.reason == "postureOrPosition")
        #expect(await Self.intradayQueries(harness) == 2, "两次交付合并成一次刷新")
        #expect(try await harness.scene.store.events(kind: EventLogEntry.degradedKind).isEmpty, "没有第二次刷新去撞 10 分钟间隔")
    }

    @Test("按结算刷新在飞时又来一个不同的新结算（更正）：在飞的那次已读完旧结算，等它结束后按新结算再刷一次")
    func distinctSettlementDuringSettlementRefreshRefreshesAgain() async throws {
        let harness = try await Harness(result: .settled(CycleID("cycle-0")))
        // 第一次（按 .settled）刷新挂在锻炼查询上：此时它已读完最新结算（Steady）。
        await harness.scene.querying.setWorkoutDelays([.milliseconds(600)])
        async let first: Void = harness.hub.appBecameActive()
        try await Task.sleep(for: .milliseconds(200))

        // 更正落库（状态档改为 Recover），编排器报 .corrected。
        try await harness.scene.store.upsertSettlement(try Fixture.settlement(statusTier: .recover))
        await harness.coordinator.setResult(.corrected(CycleID("cycle-0")))
        await harness.hub.protectedDataAvailable()
        await first

        let (row, snapshot) = try await harness.scene.latestSnapshot()
        #expect(row.reason == "settlement")
        #expect(snapshot.base.slopeTier == .recover, "最新快照按更正后的 Recover 画坡，不是在飞那次读到的 Steady")
        #expect(await harness.scene.budget.countsToday()[.settlement] == 2)
    }

    @Test("BG 任务超时 20 秒返回 false —— 慢假编排器；快的返回 true 并以 backgroundRefresh 触发")
    func backgroundRefreshTimesOut() async throws {
        // 用比 20 秒短得多的假延迟验证机制成立需要改常量；这里直接让慢编排器睡 25 秒会让测试太慢。
        // 折中：`withTimeout` 本身用 0.2 s 钉住语义，`backgroundRefresh` 用快编排器钉住成功路径与触发源。
        let slow = await withTimeout(seconds: 0.2) { () -> Int in
            try? await Task.sleep(for: .seconds(2))
            return 1
        }
        #expect(slow == nil)
        let fast = await withTimeout(seconds: 0.2) { 2 }
        #expect(fast == 2)

        let harness = try await Harness(result: .settled(CycleID("cycle-0")))
        let success = await harness.hub.backgroundRefresh()
        #expect(success)
        #expect(await harness.coordinator.triggers == [.backgroundRefresh])
        #expect(AppCoreConstants.Background.networkTimeout == 20)
    }

    @Test("BG 任务在设备锁定时静默退出：不结算、不刷新场景、返回 false；解锁后照常以 backgroundRefresh 结算（规格 11.5 / 第 12 节）")
    func backgroundRefreshExitsSilentlyWhenLocked() async throws {
        // 热进程：组合根早已就绪（HealthReadinessGate 不再看锁屏），BG 在锁屏时唤醒直接走到这里。
        let unlocked = TestFlag(false)
        let harness = try await Harness(result: .settled(CycleID("cycle-0")), protectedDataAvailable: { unlocked.isOn })

        #expect(await harness.hub.backgroundRefresh() == false)
        #expect(await harness.coordinator.triggers.isEmpty, "锁屏读不到 HealthKit，结算留给解锁后的触发 3")
        #expect(try await harness.scene.store.latestSceneSnapshot() == nil)
        #expect(await harness.scene.reloader.reloadCount == 0)

        unlocked.set(true)
        #expect(await harness.hub.backgroundRefresh())
        #expect(await harness.coordinator.triggers == [.backgroundRefresh])
        #expect(try await harness.scene.store.latestSceneSnapshot()?.reason == "settlement")
    }

    @Test("BG 任务：慢编排器超过超时常量返回 false 且不刷新场景", .timeLimit(.minutes(1)))
    func backgroundRefreshSlowCoordinatorFails() async throws {
        // 超时常量是 20 秒；这条测试真等 20 秒太慢，改用 `TriggerHub.backgroundRefresh(timeout:)` 的注入口。
        let harness = try await Harness(result: .settled(CycleID("cycle-0")), delay: .seconds(2))
        let success = await harness.hub.backgroundRefresh(timeout: 0.2)
        #expect(success == false)
        #expect(try await harness.scene.store.latestSceneSnapshot() == nil)
        // The steps after that settlement are picked up by the next trigger: `followUpsResumeAfterBackgroundTimeout`.
    }

    @Test(
        "BG settlement past its time limit: the next trigger that gets .alreadySettled for that cycle runs the steps after it, once (29 October 2026)",
        .timeLimit(.minutes(1))
    )
    func followUpsResumeAfterBackgroundTimeout() async throws {
        let scene = try await SceneServiceTests.Harness()
        try await scene.seedNormalDay()
        await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        let coordinator = FakeSettlementPerformer(result: .settled(CycleID("cycle-0")))
        // The late fill is the last step but one; counting it counts the runs of the steps after a settlement.
        let followUps = CallCounter()
        let record = makeDefaults()
        func makeHub() -> TriggerHub {
            TriggerHub(
                coordinator: coordinator, scene: scene.service, health: scene.health, now: scene.clock.closure,
                lateOutcomes: { followUps.increment() }, followUps: record
            )
        }
        let hub = makeHub()
        // A settlement whose steps ran is recorded: .alreadySettled for it afterwards runs nothing.
        await hub.appBecameActive()
        #expect(followUps.count == 1)
        await coordinator.setResult(.alreadySettled(CycleID("cycle-0")))
        await hub.appBecameActive()
        #expect(followUps.count == 1)

        // The next night's background settlement outlives its time limit: the handler returns false and runs nothing after it. The
        // settlement goes on and writes its row, so from then on the coordinator answers .alreadySettled.
        await coordinator.setResult(.settled(CycleID("cycle-1")))
        await coordinator.setDelay(.milliseconds(300))
        #expect(await hub.backgroundRefresh(timeout: 0.05) == false)
        #expect(followUps.count == 1)
        await coordinator.setResult(.alreadySettled(CycleID("cycle-1")))
        await coordinator.setDelay(nil)

        // Unlock and foreground together: the steps run once, with the scene refreshed for the settlement.
        async let unlocked: Void = hub.protectedDataAvailable()
        async let foreground: Void = hub.appBecameActive()
        _ = await (unlocked, foreground)
        #expect(followUps.count == 2)
        #expect(await scene.budget.countsToday()[.settlement] == 2)
        await hub.appBecameActive()
        #expect(followUps.count == 2, "recorded: not again")
        // The record is in the App Group: a new hub (another process, or the next generation) does not run them again either.
        await makeHub().appBecameActive()
        #expect(followUps.count == 2)
    }

    @Test("Background time budget: with little time left the late fill and the backfill are skipped and the cycle is not recorded; the next trigger runs them (29 October 2026)")
    func shortBudgetSkipsOptionalStepsWithoutRecording() async throws {
        let scene = try await SceneServiceTests.Harness()
        try await scene.seedNormalDay()
        await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        let coordinator = FakeSettlementPerformer(result: .settled(CycleID("cycle-0")))
        let lateFill = CallCounter()
        let backfillRuns = CallCounter()
        let record = makeDefaults()
        let hub = TriggerHub(
            coordinator: coordinator, scene: scene.service, health: scene.health, now: scene.clock.closure,
            backfill: {
                backfillRuns.increment()
                return .alreadyCompleted
            },
            lateOutcomes: { lateFill.increment() }, followUps: record
        )
        // 3 s left (under the 5 s reserve): the settlement and the scene run, the optional steps do not.
        #expect(await hub.backgroundRefresh(deadline: scene.clock.now.addingTimeInterval(3)))
        #expect(try await scene.store.latestSceneSnapshot()?.reason == "settlement")
        #expect(lateFill.count == 0)
        #expect(backfillRuns.count == 0)
        #expect(record.defaults.string(forKey: AppCoreConstants.Pipeline.followUpsDoneDefaultsKey) == nil, "a skipped step: not done")

        // The next foreground gets .alreadySettled for that cycle and runs the steps after it, then records it.
        await coordinator.setResult(.alreadySettled(CycleID("cycle-0")))
        await hub.appBecameActive()
        #expect(lateFill.count == 1)
        #expect(record.defaults.string(forKey: AppCoreConstants.Pipeline.followUpsDoneDefaultsKey) == "cycle-0")

        // A whole budget: every step runs.
        await coordinator.setResult(.settled(CycleID("cycle-1")))
        #expect(await hub.backgroundRefresh())
        #expect(lateFill.count == 2)
        #expect(backfillRuns.count == 1)
        #expect(record.defaults.string(forKey: AppCoreConstants.Pipeline.followUpsDoneDefaultsKey) == "cycle-1")
        #expect(AppCoreConstants.Background.taskBudget == 25 && AppCoreConstants.Background.optionalStepReserve == 5)
    }

    @Test("Background time budget: time spent before the pipeline counts; the settlement gets only what is left (29 October 2026)", .timeLimit(.minutes(1)))
    func budgetBoundsTheSettlement() async throws {
        let harness = try await Harness(result: .settled(CycleID("cycle-0")), delay: .seconds(2))
        // The cold launch used the whole budget: no settlement is started.
        #expect(await harness.hub.backgroundRefresh(deadline: harness.scene.clock.now.addingTimeInterval(-1)) == false)
        #expect(await harness.coordinator.triggers.isEmpty)

        // 0.2 s left of the 20 s settlement limit: the handler gives up after 0.2 s, not 2.
        let clock = ContinuousClock()
        let started = clock.now
        #expect(await harness.hub.backgroundRefresh(deadline: harness.scene.clock.now.addingTimeInterval(0.2)) == false)
        #expect(clock.now - started < .seconds(1))
        #expect(await harness.coordinator.triggers == [.backgroundRefresh])
        #expect(try await harness.scene.store.latestSceneSnapshot() == nil)
    }

    @Test("Every settlement and backfill run first refreshes the source lists: a Watch paired after launch is read at the next trigger (29 October 2026)")
    func settlementsRefreshSourceLists() async throws {
        // Launch with the iPhone only: no heart-rate source, so the scene asks HealthKit for no heart-rate buckets.
        let scene = try await SceneServiceTests.Harness(sources: [Fixture.phone])
        try await scene.seedNormalDay()
        let hub = TriggerHub(
            coordinator: FakeSettlementPerformer(), scene: scene.service, health: scene.health, now: scene.clock.closure,
            backfill: { .alreadyCompleted }
        )
        let perRefresh = HealthQuantity.allCases.count
        func heartRateQueries() async -> Int {
            await scene.querying.bucketStatisticsCalls.filter { $0.quantity == .heartRate }.count
        }
        await hub.appBecameActive()
        #expect(await heartRateQueries() == 0)

        // The Watch is paired with the process alive: the next foreground settles with it listed and the scene reads its heart rate.
        await scene.querying.setSources([Fixture.watch, Fixture.phone])
        let listed = await scene.querying.sourcesCallCount
        scene.clock.advance(by: 11 * 60)
        await hub.appBecameActive()
        #expect(await scene.querying.sourcesCallCount == listed + perRefresh)
        #expect(await heartRateQueries() > 0)

        // The background refresh refreshes once (the backfill after its settlement does not again); a backfill run on its own does.
        let beforeBackground = await scene.querying.sourcesCallCount
        #expect(await hub.backgroundRefresh())
        #expect(await scene.querying.sourcesCallCount == beforeBackground + perRefresh)
        #expect(await hub.continueBackfill() == .alreadyCompleted)
        #expect(await scene.querying.sourcesCallCount == beforeBackground + 2 * perRefresh)
    }
}
