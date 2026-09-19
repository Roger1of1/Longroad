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

        init(result: SettlementResult = .alreadySettled(CycleID("cycle-0")), delay: Duration? = nil) async throws {
            scene = try await SceneServiceTests.Harness()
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

    @Test("BG 任务：慢编排器超过超时常量返回 false 且不刷新场景", .timeLimit(.minutes(1)))
    func backgroundRefreshSlowCoordinatorFails() async throws {
        // 超时常量是 20 秒；这条测试真等 20 秒太慢，改用 `TriggerHub.backgroundRefresh(timeout:)` 的注入口。
        let harness = try await Harness(result: .settled(CycleID("cycle-0")), delay: .seconds(2))
        let success = await harness.hub.backgroundRefresh(timeout: 0.2)
        #expect(success == false)
        #expect(try await harness.scene.store.latestSceneSnapshot() == nil)
    }
}
