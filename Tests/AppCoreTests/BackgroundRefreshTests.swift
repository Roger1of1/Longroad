import Foundation
import Ingestion
import Storage
import Testing
import VitalsCore
@testable import AppCore

@Suite("BGAppRefreshTask：三个常量与末尾重新提交（规格 11.4 触发 4；承接第 8 条）", .serialized)
struct BackgroundRefreshTests {

    @Test("BG 最早开始时刻 = 14 天中位起床 + 20 分钟的下一次：今天未到取今天，已过取明天；无历史 → now + 8 h")
    func earliestBeginDateFollowsMedianWake() {
        let calendar = Fixture.calendar
        // 14 天起床钟点：7 天 07:00、6 天 07:30、1 天 06:00 → 排序后中位（第 7、8 个的均值）= 07:00 与 07:00 → 07:00。
        var ends: [Date] = []
        for day in 1...7 { ends.append(Fixture.at(day: -day, hour: 7)) }
        for day in 8...13 { ends.append(Fixture.at(day: -day, hour: 7.5)) }
        ends.append(Fixture.at(day: 0, hour: 6))
        // 现在 03:00：今天 07:20 还没到。
        let early = BackgroundRefreshPolicy.earliestBeginDate(mainSleepEnds: ends, now: Fixture.at(day: 0, hour: 3), calendar: calendar)
        #expect(early == Fixture.at(day: 0, hour: 7).addingTimeInterval(20 * 60))
        // 现在 10:00：今天 07:20 已过 → 明天 07:20。
        let late = BackgroundRefreshPolicy.earliestBeginDate(mainSleepEnds: ends, now: Fixture.at(day: 0, hour: 10), calendar: calendar)
        #expect(late == Fixture.at(day: 1, hour: 7).addingTimeInterval(20 * 60))
        // 只算 14 天内的：15 天前的 12:00 起床不进中位。
        let withOld = BackgroundRefreshPolicy.earliestBeginDate(
            mainSleepEnds: ends + Array(repeating: Fixture.at(day: -15, hour: 12), count: 20), now: Fixture.at(day: 0, hour: 10), calendar: calendar
        )
        #expect(withOld == late)
        // 无历史 → now + 8 h。
        let none = BackgroundRefreshPolicy.earliestBeginDate(mainSleepEnds: [], now: Fixture.at(day: 0, hour: 10), calendar: calendar)
        #expect(none == Fixture.at(day: 0, hour: 18))
        #expect(AppCoreConstants.Background.earliestBeginLeadTime == 20 * 60)
        #expect(AppCoreConstants.Background.medianWindowDays == 14)
        #expect(AppCoreConstants.Background.taskIdentifier == "com.longroad.app.refresh")
    }

    @Test("提交经协议：submitNext 按库里 14 天主睡眠算最早时刻（小睡不算）；不依赖 runner 实例的静态入口同值")
    func submitGoesThroughProtocol() async throws {
        let scene = try await SceneServiceTests.Harness()
        try await scene.seedNormalDay()
        _ = try await scene.store.ingest(sleep: Fixture.sleep(endDay: 0, wakeHour: 14, hours: 1, id: "nap", isNap: true), fetchedAt: Fixture.at(day: 0, hour: 15))
        let scheduler = FakeBackgroundTaskScheduler()
        let hub = TriggerHub(coordinator: FakeSettlementPerformer(), scene: scene.service, health: scene.health, now: scene.clock.closure)
        let runner = BackgroundRefreshRunner(scheduler: scheduler, hub: hub, store: scene.store, now: scene.clock.closure, calendar: Fixture.calendar)

        await runner.submitNext()
        let submissions = scheduler.submissions
        #expect(submissions.count == 1)
        #expect(submissions.first?.identifier == "com.longroad.app.refresh")
        // 7 夜都是 07:00 起床 → 明天 07:20（现在 10:00）。
        #expect(submissions.first?.earliestBeginDate == Fixture.at(day: 1, hour: 7).addingTimeInterval(20 * 60))

        await BackgroundRefreshRunner.submitNext(scheduler: scheduler, store: scene.store, now: scene.clock.closure, calendar: Fixture.calendar)
        #expect(scheduler.submissions.count == 2)
        #expect(scheduler.submissions.last?.earliestBeginDate == submissions.first?.earliestBeginDate)
    }

    @Test("处理器无论成败都重新提交；结算成功时场景已刷新")
    func handlerResubmitsEveryRun() async throws {
        let scene = try await SceneServiceTests.Harness()
        try await scene.seedNormalDay()
        await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        let scheduler = FakeBackgroundTaskScheduler()
        let coordinator = FakeSettlementPerformer(result: .settled(CycleID("cycle-0")), delay: .milliseconds(300))
        let hub = TriggerHub(coordinator: coordinator, scene: scene.service, health: scene.health, now: scene.clock.closure)
        let runner = BackgroundRefreshRunner(scheduler: scheduler, hub: hub, store: scene.store, now: scene.clock.closure, calendar: Fixture.calendar)

        // 慢编排器（0.3 s）在 20 s 内完成：成功，提交一次。
        let success = await runner.run()
        #expect(success)
        #expect(scheduler.submissions.count == 1)
        #expect(try await scene.store.latestSceneSnapshot()?.reason == "settlement", "新结算只按结算刷一次场景，不再紧跟一次位置刷新")
        #expect(await scene.reloader.reloadCount == 1)

        // 提交失败（模拟器）也不影响返回值；再跑一次处理器仍尝试提交。
        scheduler.setSubmitError(FakeFailure(message: "BGTaskScheduler 拒绝"))
        scene.clock.advance(by: 700)
        let again = await runner.run()
        #expect(again)
        #expect(scheduler.submissions.count == 1)
    }

    @Test("The handler's deadline reaches the hub: a budget spent before the run settles nothing, returns false and still resubmits (29 October 2026)")
    func handlerDeadlineReachesHub() async throws {
        let scene = try await SceneServiceTests.Harness()
        try await scene.seedNormalDay()
        let scheduler = FakeBackgroundTaskScheduler()
        let coordinator = FakeSettlementPerformer(result: .settled(CycleID("cycle-0")))
        let hub = TriggerHub(coordinator: coordinator, scene: scene.service, health: scene.health, now: scene.clock.closure)
        let runner = BackgroundRefreshRunner(scheduler: scheduler, hub: hub, store: scene.store, now: scene.clock.closure, calendar: Fixture.calendar)

        #expect(await runner.run(deadline: scene.clock.now) == false)
        #expect(scheduler.submissions.count == 1)
        #expect(await coordinator.triggers.isEmpty)
        #expect(await runner.run(deadline: scene.clock.now.addingTimeInterval(AppCoreConstants.Background.taskBudget)))
        #expect(await coordinator.triggers == [.backgroundRefresh])
    }

    @Test("超时的后台任务返回 false，但同样重新提交")
    func timedOutHandlerStillResubmits() async throws {
        let scene = try await SceneServiceTests.Harness()
        try await scene.seedNormalDay()
        let scheduler = FakeBackgroundTaskScheduler()
        let hub = TriggerHub(coordinator: FakeSettlementPerformer(result: .settled(CycleID("cycle-0")), delay: .seconds(3)), scene: scene.service, health: scene.health, now: scene.clock.closure)
        let runner = BackgroundRefreshRunner(scheduler: scheduler, hub: hub, store: scene.store, now: scene.clock.closure, calendar: Fixture.calendar, timeout: 0.2)

        let success = await runner.run()
        #expect(success == false)
        #expect(scheduler.submissions.count == 1)
        #expect(scheduler.submissions.first?.earliestBeginDate == Fixture.at(day: 1, hour: 7).addingTimeInterval(20 * 60))
    }
}

@Suite("withTimeout 与处理器的提交顺序（规格 11.4 触发 4）", .serialized)
struct BackgroundTimeoutTests {

    @Test("withTimeout 不等输家：操作不响应取消（非结构化在飞任务，编排器的写法）时也在超时后立即返回 nil", .timeLimit(.minutes(1)))
    func timeoutDoesNotAwaitNonCancellableOperation() async {
        let clock = ContinuousClock()
        let started = clock.now
        let result = await withTimeout(seconds: 0.2) { () -> Int in
            await Task {
                try? await Task.sleep(for: .seconds(2))
                return 1
            }.value
        }
        let elapsed = clock.now - started
        #expect(result == nil)
        #expect(elapsed < .seconds(1), "超时 0.2 秒却等了 \(elapsed)")
        // 先完成的照常给结果。
        #expect(await withTimeout(seconds: 1) { 7 } == 7)
    }

    @Test("调用方被取消（BG 任务到期）时 withTimeout 立即返回 nil", .timeLimit(.minutes(1)))
    func callerCancellationReturnsImmediately() async throws {
        let clock = ContinuousClock()
        let started = clock.now
        let caller = Task {
            await withTimeout(seconds: 10) { () -> Int in
                await Task {
                    try? await Task.sleep(for: .seconds(3))
                    return 1
                }.value
            }
        }
        try await Task.sleep(for: .milliseconds(100))
        caller.cancel()
        let result = await caller.value
        #expect(result == nil)
        #expect(clock.now - started < .seconds(1))
    }

    @Test("处理器开头就重新提交：结算还没回来（系统窗口可能先到期、处理器被取消）时下一次已经提交")
    func handlerSubmitsBeforeRefreshing() async throws {
        let scene = try await SceneServiceTests.Harness()
        try await scene.seedNormalDay()
        let scheduler = FakeBackgroundTaskScheduler()
        let coordinator = FakeSettlementPerformer(result: .settled(CycleID("cycle-0")), delay: .milliseconds(600))
        let hub = TriggerHub(coordinator: coordinator, scene: scene.service, health: scene.health, now: scene.clock.closure)
        let runner = BackgroundRefreshRunner(scheduler: scheduler, hub: hub, store: scene.store, now: scene.clock.closure, calendar: Fixture.calendar)

        let run = Task { await runner.run() }
        try await Task.sleep(for: .milliseconds(200))
        #expect(scheduler.submissions.count == 1, "结算还在跑，下一次已经提交")
        #expect(await run.value)
        #expect(scheduler.submissions.count == 1)
    }
}
