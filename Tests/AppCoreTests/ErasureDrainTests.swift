import Foundation
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 阶段 5 收口闸：数据删除的排空（`PipelineGate.drain`，R-P5-B12）要等得到触发中枢**每一个**会写库的入口。
///
/// 步数 / 心率 / 锻炼观察者只刷场景，原先只问准入、不拿通行证：删除写墓碑、排空时它们不算在飞，排空立刻报告排完；在飞的那次刷新已经
/// 读过结算，删完库之后才把场景快照（由 WHOOP 结算算出的画面）写回去——组件下一次 reload 就把它画出来，删除的承诺落空。
@Suite("数据删除的排空：只刷场景的观察者", .serialized)
struct ErasureDrainTests {

    @Test("步数观察者的场景刷新在飞时开始删除：排空等它写完，删库之后没有场景快照写回", arguments: ["stepCount", "heartRate"])
    func drainWaitsForSceneOnlyObserver(_ identifier: String) async throws {
        let scene = try await SceneServiceTests.Harness()
        try await scene.seedNormalDay()
        await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        // 刷新读完结算之后挂在锻炼查询上（场景合成的一次 HealthKit 读）。
        await scene.querying.setWorkoutDelays([.milliseconds(400)])
        let open = TestFlag(true)
        let gate = PipelineGate(handoverTimeout: 1)
        gate.installAdmission { open.isOn }
        let hub = TriggerHub(
            coordinator: FakeSettlementPerformer(result: .settled(CycleID("cycle-0"))), scene: scene.service,
            health: scene.health, now: scene.clock.closure, gate: gate
        )

        let observer = Task { await hub.healthObserverFired(identifier: identifier) }
        // (Goes on with the first call; on a busy machine the other task may begin only after a second or more.)
        for _ in 0..<4000 where await scene.querying.workoutsCallCount == 0 {
            try await Task.sleep(for: .milliseconds(5))
        }
        #expect(await scene.querying.workoutsCallCount == 1, "场景刷新已在飞")

        // 删除：墓碑（准入拒绝）→ 排空 → 删库。
        open.set(false)
        let drained = await gate.drain(timeout: 5)
        _ = try await scene.store.deleteAllRows()
        await observer.value

        #expect(drained)
        #expect(try await scene.store.latestSceneSnapshot() == nil, "排空之后不能再有场景快照写回（组件会把删掉的画面画出来）")
    }

    @Test("锁定时只刷场景的观察者照旧不跑、不留在飞计数")
    func pausedSceneOnlyObserverDoesNothing() async throws {
        let scene = try await SceneServiceTests.Harness()
        try await scene.seedNormalDay()
        await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        let gate = PipelineGate(handoverTimeout: 1)
        gate.installAdmission { false }
        let hub = TriggerHub(
            coordinator: FakeSettlementPerformer(result: .settled(CycleID("cycle-0"))), scene: scene.service,
            health: scene.health, now: scene.clock.closure, gate: gate
        )
        for identifier in ["stepCount", "heartRate", "workoutType"] {
            await hub.healthObserverFired(identifier: identifier)
        }
        #expect(try await scene.store.latestSceneSnapshot() == nil)
        #expect(await scene.querying.workoutsCallCount == 0)
        #expect(await gate.drain(timeout: 0.5))
    }
}
