import Foundation
import Ingestion
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 代际闸（阶段 4b 收口尾项）：档案重建后新旧两代触发中枢的流水线不重叠；旧一代挂住时新一代有上限地等。
@Suite("代际闸：档案重建时两代流水线不重叠", .serialized)
struct PipelineGateTests {

    // MARK: - 夹具

    /// 各代结算的开始 / 结束顺序与最大并发数。
    actor OverlapProbe {
        private(set) var log: [String] = []
        private(set) var maxRunning = 0
        private var running = 0

        func begin(_ label: String) {
            running += 1
            maxRunning = max(maxRunning, running)
            log.append("\(label)+")
        }

        func end(_ label: String) {
            running -= 1
            log.append("\(label)-")
        }

        func contains(_ entry: String) -> Bool {
            log.contains(entry)
        }
    }

    /// 手动打开的门：`wait()` 挂到 `open()` 为止（模拟挂住的 WHOOP / HealthKit 请求）。
    actor Latch {
        private var isOpen = false
        private var waiting: [CheckedContinuation<Void, Never>] = []

        func wait() async {
            if isOpen { return }
            await withCheckedContinuation { waiting.append($0) }
        }

        func open() {
            isOpen = true
            let resumed = waiting
            waiting = []
            for continuation in resumed { continuation.resume() }
        }
    }

    /// 往探针里记开始与结束的假编排器。耗时不受调用方取消影响（与生产的编排器同：结算在它自己的非结构化任务里跑完），
    /// 所以限时的调用方放弃等待之后它仍在跑。
    actor ProbedSettlement: SettlementPerforming {
        let label: String
        let probe: OverlapProbe
        let delay: Duration
        let latch: Latch?
        private(set) var calls = 0

        init(_ label: String, probe: OverlapProbe, delay: Duration = .milliseconds(300), latch: Latch? = nil) {
            self.label = label
            self.probe = probe
            self.delay = delay
            self.latch = latch
        }

        func settle(trigger: SettlementTrigger) async -> SettlementResult {
            calls += 1
            await probe.begin(label)
            let delay = self.delay
            let latch = self.latch
            await Task {
                if let latch {
                    await latch.wait()
                } else {
                    try? await Task.sleep(for: delay)
                }
            }.value
            await probe.end(label)
            return .alreadySettled(CycleID("cycle-0"))
        }
    }

    struct Harness {
        let scene: SceneServiceTests.Harness
        let gate: PipelineGate
        let probe = OverlapProbe()

        init(handoverTimeout: TimeInterval = 30) async throws {
            scene = try await SceneServiceTests.Harness()
            try await scene.seedNormalDay()
            await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
            gate = PipelineGate(handoverTimeout: handoverTimeout)
        }

        /// 一代触发中枢（构造即在闸上签发新的一代）。
        func hub(_ coordinator: ProbedSettlement, backfill: TriggerHub.BackfillRun? = nil) -> TriggerHub {
            TriggerHub(
                coordinator: coordinator, scene: scene.service, health: scene.health, now: scene.clock.closure,
                backfill: backfill, gate: gate
            )
        }

        /// 等到探针里出现 `entry`（最多 5 秒）。
        func waitFor(_ entry: String) async throws {
            for _ in 0..<500 {
                if await probe.contains(entry) { return }
                try await Task.sleep(for: .milliseconds(10))
            }
            Issue.record("5 秒内没等到 \(entry)")
        }
    }

    // MARK: - 闸本身

    @Test("同一代的并发进入互不等待；新一代签发后旧一代不再放行；新一代等旧一代交还才进")
    func generationsNeverOverlap() async throws {
        let gate = PipelineGate(handoverTimeout: 30)
        let old = gate.issueGeneration()
        let first = try #require(await gate.enter(generation: old))
        let second = try #require(await gate.enter(generation: old), "同一代并发放行")

        let new = gate.issueGeneration()
        #expect(new > old)
        #expect(await gate.enter(generation: old) == nil, "新一代签发之后旧一代不再开始新的流水线")

        let entered = OverlapProbe()
        let admitted = Task {
            let pass = await gate.enter(generation: new)
            await entered.begin("new")
            return pass != nil
        }
        try await Task.sleep(for: .milliseconds(100))
        #expect(await entered.log.isEmpty, "旧一代两张通行证都在外：新一代在等")
        gate.release(first)
        try await Task.sleep(for: .milliseconds(100))
        #expect(await entered.log.isEmpty, "旧一代还有一张通行证在外：新一代仍在等")
        gate.release(second)
        #expect(await admitted.value)
        #expect(await entered.log == ["new+"])
    }

    @Test("通行证持有的在飞工作没跑完不算交还：新一代等到它结束")
    func heldWorkKeepsGenerationActive() async throws {
        let gate = PipelineGate(handoverTimeout: 30)
        let probe = OverlapProbe()
        let old = gate.issueGeneration()
        let pass = try #require(await gate.enter(generation: old))
        let straggler = Task {
            await probe.begin("old")
            try? await Task.sleep(for: .milliseconds(300))
            await probe.end("old")
        }
        pass.hold(straggler)
        gate.release(pass)   // 流水线本身已经返回（调用方超时不等了）

        let new = gate.issueGeneration()
        #expect(await gate.enter(generation: new) != nil)
        await probe.begin("new")
        await probe.end("new")
        #expect(await probe.log == ["old+", "old-", "new+", "new-"])
    }

    @Test("旧一代挂住：新一代最多等 handoverTimeout，之后同一代的进入不再等它", .timeLimit(.minutes(1)))
    func hungGenerationIsAbandonedAfterTimeout() async throws {
        let gate = PipelineGate(handoverTimeout: 0.5)
        let old = gate.issueGeneration()
        _ = try #require(await gate.enter(generation: old))   // 永不交还
        let new = gate.issueGeneration()

        let clock = ContinuousClock()
        let started = clock.now
        // 外面再套 5 s：闸若永远等（没有交接上限），这里判红而不是挂住整个测试进程。
        let admitted = await withTimeout(seconds: 5) { await gate.enter(generation: new) }
        #expect(admitted??.generation == new, "5 s 内放行")
        #expect(clock.now - started >= .milliseconds(500))

        let again = clock.now
        let second = await withTimeout(seconds: 5) { await gate.enter(generation: new) }
        #expect(second??.generation == new)
        #expect(clock.now - again < .milliseconds(500), "超时后不再等那一代")
    }

    // MARK: - 接进触发中枢

    @Test("档案重建：旧一代的前台结算在飞时建新一代，新一代的结算等它结束才开始；旧一代之后的触发什么也不做")
    func rebuildWaitsForInFlightPipeline() async throws {
        let harness = try await Harness()
        let oldSettlement = ProbedSettlement("old", probe: harness.probe)
        let oldHub = harness.hub(oldSettlement)
        let inFlight = Task { await oldHub.appBecameActive() }
        try await harness.waitFor("old+")

        let newSettlement = ProbedSettlement("new", probe: harness.probe, delay: .milliseconds(10))
        let newHub = harness.hub(newSettlement)
        await newHub.appBecameActive()
        await inFlight.value

        #expect(await harness.probe.log == ["old+", "old-", "new+", "new-"])
        #expect(await harness.probe.maxRunning == 1)

        // 旧一代已被取代：再来的触发（拿着旧引用的在飞调用）不结算、不回填，后台刷新返回 false。
        await oldHub.appBecameActive()
        await oldHub.protectedDataAvailable()
        #expect(await oldHub.backgroundRefresh(timeout: 1, backfillTimeout: 1) == false)
        #expect(await oldSettlement.calls == 1)
    }

    @Test("旧一代的后台刷新限时返回后结算仍在跑：新一代照样等它结束（通行证持有在飞的结算）")
    func timedOutBackgroundSettlementStillHoldsGeneration() async throws {
        let harness = try await Harness()
        let oldSettlement = ProbedSettlement("old", probe: harness.probe, delay: .milliseconds(600))
        let oldHub = harness.hub(oldSettlement)
        #expect(await oldHub.backgroundRefresh(timeout: 0.1, backfillTimeout: 0.1) == false, "超时按失败结束")
        #expect(await harness.probe.log == ["old+"], "处理器已返回，结算还在跑")

        let newHub = harness.hub(ProbedSettlement("new", probe: harness.probe, delay: .milliseconds(10)))
        await newHub.appBecameActive()
        #expect(await harness.probe.log == ["old+", "old-", "new+", "new-"])
        #expect(await harness.probe.maxRunning == 1)
    }

    @Test("旧一代挂住：新一代等 handoverTimeout 之后照常结算，不会永远等", .timeLimit(.minutes(1)))
    func hungOldGenerationDoesNotBlockForever() async throws {
        let harness = try await Harness(handoverTimeout: 0.5)
        let latch = Latch()
        let oldHub = harness.hub(ProbedSettlement("old", probe: harness.probe, latch: latch))
        let hung = Task { await oldHub.appBecameActive() }
        try await harness.waitFor("old+")

        let newHub = harness.hub(ProbedSettlement("new", probe: harness.probe, delay: .milliseconds(10)))
        let clock = ContinuousClock()
        let started = clock.now
        // 外面再套 5 s：闸若永远等，这里判红而不是挂住整个测试进程。
        let finished: Void? = await withTimeout(seconds: 5) { await newHub.appBecameActive() }
        #expect(finished != nil, "5 s 内新一代结算完")
        #expect(clock.now - started >= .milliseconds(500))
        #expect(await harness.probe.log == ["old+", "new+", "new-"], "旧一代还挂着，新一代已结算")

        await latch.open()
        await hung.value
        #expect(await harness.probe.log == ["old+", "new+", "new-", "old-"])
    }

    @Test("首次回填经闸：旧一代被取代后 continueBackfill 返回 nil、不跑回填")
    func supersededBackfillDoesNothing() async throws {
        let harness = try await Harness()
        let runs = OverlapProbe()
        let backfill: TriggerHub.BackfillRun = {
            await runs.begin("backfill")
            await runs.end("backfill")
            return .alreadyCompleted
        }
        let oldHub = harness.hub(ProbedSettlement("old", probe: harness.probe), backfill: backfill)
        #expect(await oldHub.continueBackfill() != nil)
        let newHub = harness.hub(ProbedSettlement("new", probe: harness.probe), backfill: backfill)
        #expect(await oldHub.continueBackfill() == nil)
        #expect(await newHub.continueBackfill() != nil)
        #expect(await runs.log == ["backfill+", "backfill-", "backfill+", "backfill-"])
    }
}
