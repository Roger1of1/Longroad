import Foundation
import Ingestion
import Storage
import Synchronization
import Testing
import VitalsCore
@testable import AppCore

/// 计数的假回填（首次回填 = WHOOP 分页请求）。
private final class BackfillCounter: Sendable {
    private let value = Mutex(0)
    var runs: Int { value.withLock { $0 } }
    func run() -> BackfillRunResult {
        value.withLock { $0 += 1 }
        return .alreadyCompleted
    }
}

/// 锁定时流水线停（阶段 5 R-P5-B5）：权益服务装进代际闸的准入，触发中枢的每个入口——触发 2 / 3、睡眠观察者、触发 4、首次回填，
/// 以及只刷场景的步数 / 心率 / 锻炼观察者——都不跑。结算（`FakeSettlementPerformer.settle`）就是 WHOOP 拉取：它一次都不能被调。
@Suite("权益：锁定时流水线停", .serialized)
struct EntitlementGateTests {

    fileprivate struct Rig {
        let scene: SceneServiceTests.Harness
        let coordinator: FakeSettlementPerformer
        let backfill: BackfillCounter
        let gate: PipelineGate
        let hub: TriggerHub
        let entitlements: EntitlementService
        let purchases: FakePurchaseStore
        let entitlementClock: TestClock

        /// 试用在 `trialStart` 开始；权益时钟与场景时钟分开拨。
        init(trialStart: Date) async throws {
            scene = try await SceneServiceTests.Harness()
            try await scene.seedNormalDay()
            await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
            await scene.querying.setLatestCategoryEnd(Fixture.at(day: 0, hour: 9.5))
            await scene.querying.setWorkouts([WorkoutRecord(
                workoutID: WorkoutID("apple:run"), start: Fixture.at(day: 0, hour: 9), end: Fixture.at(day: 0, hour: 9.75),
                sport: "running", strain: nil, zoneDurations: [], source: .appleWatch
            )])
            coordinator = FakeSettlementPerformer(result: .settled(CycleID("cycle-0")))
            let backfill = BackfillCounter()
            self.backfill = backfill
            entitlementClock = TestClock(trialStart)
            purchases = FakePurchaseStore([EntitlementPolicyTests.trialTx(at: trialStart)], clock: entitlementClock)
            let entitlements = EntitlementService(store: purchases, defaults: makeDefaults(), now: entitlementClock.closure)
            self.entitlements = entitlements
            gate = PipelineGate(handoverTimeout: 1)
            gate.installAdmission { await entitlements.admitsPipelines() }
            hub = TriggerHub(
                coordinator: coordinator, scene: scene.service, health: scene.health, now: scene.clock.closure,
                backfill: { backfill.run() }, gate: gate
            )
        }

        /// 每个入口各走一次。
        func fireEveryEntry() async {
            await hub.appBecameActive()
            await hub.protectedDataAvailable()
            await hub.healthObserverFired(identifier: "sleepAnalysis")
            await hub.healthObserverFired(identifier: "stepCount")
            await hub.healthObserverFired(identifier: "heartRate")
            await hub.healthObserverFired(identifier: "workoutType")
            _ = await hub.backgroundRefresh(timeout: 2, backfillTimeout: 2)
            _ = await hub.continueBackfill()
        }
    }

    private static let trialStart = EntitlementPolicyTests.t0
    private static var trialEnd: Date { trialStart.addingTimeInterval(EntitlementPolicyTests.trialLength) }

    @Test("试用过期：每个入口都不结算（不拉 WHOOP）、不回填、不刷场景、不 reload（变异 b 靶子）")
    func lockedEntriesDoNothing() async throws {
        let rig = try await Rig(trialStart: Self.trialStart)
        rig.entitlementClock.set(Self.trialEnd.addingTimeInterval(60))

        await rig.fireEveryEntry()

        #expect(await rig.coordinator.triggers.isEmpty, "锁定时一次 WHOOP 拉取都不能有")
        #expect(rig.backfill.runs == 0)
        #expect(try await rig.scene.store.latestSceneSnapshot() == nil)
        #expect(await rig.scene.reloader.reloadCount == 0)
        #expect(await rig.gate.perform { 1 } == nil, "没有中枢时的回填路径同样被挡")
    }

    @Test("Never subscribed is locked too")
    func neverSubscribedIsLocked() async throws {
        let rig = try await Rig(trialStart: Self.trialStart)
        await rig.purchases.setTransactions([])
        _ = await rig.entitlements.refresh()
        await rig.fireEveryEntry()
        #expect(await rig.coordinator.triggers.isEmpty)
        #expect(rig.backfill.runs == 0)
    }

    @Test("In the trial as usual; from the first entry after its end, stopped; after buying Lifetime the same hub runs again")
    func lockFollowsEntitlement() async throws {
        let rig = try await Rig(trialStart: Self.trialStart)
        rig.entitlementClock.set(Self.trialEnd.addingTimeInterval(-60))
        await rig.hub.appBecameActive()
        #expect(await rig.coordinator.triggers == [.foreground])

        rig.entitlementClock.set(Self.trialEnd)
        await rig.hub.appBecameActive()
        _ = await rig.hub.backgroundRefresh(timeout: 2, backfillTimeout: 2)
        #expect(await rig.coordinator.triggers == [.foreground], "到点即锁，不等 StoreKit 事件")

        _ = try await rig.entitlements.purchase(.lifetime)
        await rig.hub.appBecameActive()
        #expect(await rig.coordinator.triggers == [.foreground, .foreground])
        #expect(await rig.gate.perform { 1 } == 1)
    }

    @Test("退款（更新流里来的撤销）：之后的入口停下")
    func refundLocks() async throws {
        let rig = try await Rig(trialStart: Self.trialStart)
        let refundAt = Self.trialEnd.addingTimeInterval(2 * 86_400)
        await rig.purchases.setTransactions([
            EntitlementPolicyTests.trialTx(at: Self.trialStart, id: 1),
            EntitlementPolicyTests.tx(.lifetime, at: Self.trialStart.addingTimeInterval(86_400), id: 2),
        ])
        rig.entitlementClock.set(Self.trialEnd.addingTimeInterval(86_400))
        _ = await rig.entitlements.refresh()
        await rig.hub.protectedDataAvailable()
        #expect(await rig.coordinator.triggers == [.protectedDataAvailable])

        rig.entitlementClock.set(refundAt.addingTimeInterval(60))
        await rig.purchases.setTransactions([
            EntitlementPolicyTests.trialTx(at: Self.trialStart, id: 1),
            EntitlementPolicyTests.tx(.lifetime, at: Self.trialStart.addingTimeInterval(86_400), revoked: refundAt, id: 2),
        ])

        _ = await rig.entitlements.refresh()
        await rig.fireEveryEntry()
        #expect(await rig.coordinator.triggers == [.protectedDataAvailable])
    }
}
