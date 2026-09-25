import ActionEngine
import Foundation
import Storage
import Synchronization
import Testing
import VitalsCore
@testable import AppCore

/// 阶段 5 收尾（裁定 R-P5-B16）：不经代际闸的场景写入（专注会话的开始 / 结束 / 兜底、组件按钮的补写）与数据删除交错。
///
/// 删除全部数据有会话服务的 `forgetAfterErasure`（排在在飞的会话操作之后）兜着；「断开 WHOOP 并删除数据」没有：结束会话的那次场景写入
/// 读过结算、删除整个做完（没有令牌时只要几毫秒）之后才写，组件就把删掉的画面画出来，且之后没有结算、不会再被覆盖。
@Suite("数据删除的写入栅栏：不经闸的场景写入", .serialized)
struct ErasureWriteFenceTests {

    /// 会话服务 + 场景服务（字幕行经 `latch`：场景写入读完上下文、写快照之前停在那里）+ 数据删除服务，共用一个栅栏。
    struct Rig {
        let fence = ErasureWriteFence()
        let latch = WriteLatch()
        let scene: SceneServiceTests.Harness
        let focus: FocusSessionService

        init() async throws {
            let latch = self.latch
            scene = try await SceneServiceTests.Harness(
                actionLines: { _ in
                    await latch.pass()
                    return ActionLines(now: nil, fromEvening: nil)
                },
                writeFence: fence
            )
            try await scene.seedNormalDay()
            await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 0, heartRate: 60)
            focus = FocusSessionService(
                store: scene.store, scene: scene.service, health: scene.health,
                activity: FakeLiveActivityPresenter(), notifications: FakeNotificationScheduler(),
                now: scene.clock.closure, idGenerator: { UUID() }, language: .zhHans
            )
        }

        /// `forgetFocusSession`：删除全部数据那一步（组合根接会话服务的 `forgetAfterErasure`）；nil = 不接。
        /// `system`：系统清理（缺省只记录；给钩子的可在删完库之后、清墓碑之前插一段动作）。
        func erasure(
            forgetFocusSession: (@Sendable () async -> Void)? = nil, system: any SystemDataClearing = FakeSystemClearing()
        ) -> DataErasureService {
            DataErasureService(
                store: scene.store, appGroup: scene.defaults, appGroupSuiteName: "ErasureWriteFenceTests.\(UUID().uuidString)",
                tombstone: ErasureTombstone(defaults: makeDefaults().defaults), system: system,
                exportDirectory: FileManager.default.temporaryDirectory.appendingPathComponent("ErasureWriteFenceTests-\(UUID().uuidString)"),
                writeFence: fence,
                hooks: DataErasureService.Hooks(
                    drainPipelines: { true }, revokeWhoopAccess: {}, deleteWhoopCredentials: {},
                    forgetFocusSession: { await forgetFocusSession?() }
                )
            )
        }
    }

    @Test(
        "结束会话的场景写入读过结算、断开 WHOOP 做完之后才写：删数据的那种不留快照（栅栏丢掉），保留历史的那种照写",
        arguments: [ErasureRequest.disconnectWhoopDeletingData, .disconnectWhoopKeepingHistory]
    )
    func sessionEndStraddlingWhoopDisconnect(_ request: ErasureRequest) async throws {
        let rig = try await Rig()
        _ = try await rig.focus.start(kind: .reading)
        rig.scene.clock.advance(by: 600)
        rig.latch.arm()
        let ending = Task { try await rig.focus.end(reason: .user) }
        await rig.latch.waitUntilReached()

        try await rig.erasure().perform(request)
        let afterErasure = try await rig.scene.store.latestSceneSnapshot()
        rig.latch.release()
        let ended = try await ending.value

        #expect(ended?.state.isEnded == true, "会话照常收尾（栅栏只丢场景快照）")
        let final = try await rig.scene.store.latestSceneSnapshot()
        if request.purgesData {
            #expect(afterErasure == nil)
            #expect(final == nil, "删除之后不能再有由删掉的结算算出的快照写回")
        } else {
            #expect(final?.reason == "session")
            #expect(final?.generatedAt == rig.scene.clock.now, "保留历史的断开不删任何行，同时的会话写入照写")
        }
    }

    @Test("结束会话的场景写入落在删除进行中（库已删、墓碑还在）：同样丢掉")
    func sessionEndLandingMidErasure() async throws {
        let rig = try await Rig()
        _ = try await rig.focus.start(kind: .reading)
        rig.scene.clock.advance(by: 600)
        rig.latch.arm()
        let focus = rig.focus
        let ending = Task { try await focus.end(reason: .user) }
        await rig.latch.waitUntilReached()

        let latch = rig.latch
        let store = rig.scene.store
        let midErasure = Mutex<SceneSnapshotSnapshot?>(nil)
        // 删到清系统那一步（库与 App Group 已删）时放开挂着的写入，等它落完再往下。
        let system = HookedSystemClearing {
            latch.release()
            _ = try? await ending.value
            let latest = try? await store.latestSceneSnapshot()
            midErasure.withLock { $0 = latest }
        }
        try await rig.erasure(system: system).perform(.disconnectWhoopDeletingData)

        #expect(midErasure.withLock { $0 } == nil, "删除进行中落下的写入读的是删除之前的结算，不能写")
        #expect(try await rig.scene.store.latestSceneSnapshot() == nil)
    }

    @Test("删除全部数据：会话服务的忘记（等在飞的会话操作）与栅栏一起——结束会话的写入挂着时开始删除，删完库里一行不剩")
    func sessionEndStraddlingDeleteAll() async throws {
        let rig = try await Rig()
        _ = try await rig.focus.start(kind: .reading)
        rig.scene.clock.advance(by: 600)
        rig.latch.arm()
        let ending = Task { try await rig.focus.end(reason: .user) }
        await rig.latch.waitUntilReached()

        let focus = rig.focus
        let erasing = Task { try await rig.erasure(forgetFocusSession: { await focus.forgetAfterErasure() }).perform(.deleteAllData) }
        try await Task.sleep(for: .milliseconds(50))
        rig.latch.release()
        _ = try await ending.value
        try await erasing.value

        #expect(try await rig.scene.store.latestSceneSnapshot() == nil)
        #expect(try await rig.scene.store.rowCounts().values.allSatisfy { $0 == 0 }, "会话行也没有写回（忘记排在在飞的会话操作之后）")
    }

    @Test("HR_base 现算到一半开始删除 WHOOP 数据：删完之后不写回缓存（它由 WHOOP 的 RHR 与心率桶算出，在删除范围里）")
    func baselineCacheNotWrittenBack() async throws {
        let rig = try await Rig()
        let windowStart = rig.scene.clock.now.addingTimeInterval(-14 * 86_400)
        await rig.scene.querying.setBucketDelay(from: windowStart, duration: .milliseconds(600))
        let computing = Task { await rig.scene.service.heartRateBaseline() }
        try await LocalMaintenanceTests.waitUntil {
            await rig.scene.querying.bucketStatisticsCalls.contains { $0.range.lowerBound == windowStart }
        }

        try await rig.erasure().perform(.disconnectWhoopDeletingData)
        _ = await computing.value

        #expect(rig.scene.defaults.defaults.object(forKey: AppCoreConstants.Intraday.baselineCacheKey) == nil)
    }

    @Test("栅栏的票：删除开始之前取的、删除进行中取的，删除开始之后都不能写；删除结束之后取的照写；删数据的墓碑在时一律不写")
    func ticketSemantics() {
        let tombstone = TestFlag(false)
        let fence = ErasureWriteFence { tombstone.isOn }
        let before = fence.ticket()
        #expect(fence.admits(before))

        fence.begin()
        let during = fence.ticket()
        #expect(!fence.admits(before), "删除开始之后，开始之前取的票失效")
        #expect(!fence.admits(during), "删除进行中取的票，进行中不能写")
        var wrote = false
        #expect(fence.write(ifAdmitted: during) { wrote = true } == false)
        #expect(!wrote)

        fence.end()
        #expect(!fence.admits(before))
        #expect(!fence.admits(during), "删除进行中取的票（可能读过删除之前的库）在删除结束之后也不能写")
        let after = fence.ticket()
        #expect(fence.admits(after))
        #expect(fence.write(ifAdmitted: after) { wrote = true })
        #expect(wrote)

        tombstone.set(true)
        #expect(!fence.admits(fence.ticket()), "删数据的墓碑在（崩溃续做之前、删除失败待续做）一律不写")
    }
}
