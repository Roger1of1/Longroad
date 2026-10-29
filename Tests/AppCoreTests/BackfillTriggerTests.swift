import Foundation
import Ingestion
import Storage
import Synchronization
import Testing
import VitalsCore
@testable import AppCore

/// Records `Task.isCancelled` each time the hub's late fill runs.
private final class CancellationLog: Sendable {
    private let entries = Mutex<[Bool]>([])

    var values: [Bool] { entries.withLock { $0 } }

    func record() {
        entries.withLock { $0.append(Task.isCancelled) }
    }
}

/// 按顺序交出预设结果的假回填（记下被调了几次）。
private actor FakeBackfillRunner {
    private var results: [BackfillRunResult]
    private let delay: Duration?
    private(set) var runs = 0

    init(_ results: [BackfillRunResult], delay: Duration? = nil) {
        self.results = results
        self.delay = delay
    }

    func run() async -> BackfillRunResult {
        runs += 1
        if let delay { try? await Task.sleep(for: delay) }
        return results.isEmpty ? .alreadyCompleted : results.removeFirst()
    }
}

/// 回填接进触发中枢（规格 11.3）与调试页的回填行。
@Suite("触发中枢：首次启动回填", .serialized)
struct BackfillTriggerTests {

    private static let window = Fixture.at(day: -90, hour: 10)..<Fixture.at(day: 0, hour: 10)

    private static func progress(_ change: (inout BackfillProgress) -> Void = { _ in }) -> BackfillProgress {
        var progress = BackfillProgress(window: window, startedAt: window.upperBound)
        change(&progress)
        return progress
    }

    private static func completed(historyChanged: Bool) -> BackfillRunResult {
        let finished = progress {
            $0.historyChanged = historyChanged
            $0.replayedUpTo = historyChanged ? "cycle-0" : nil
            $0.phase = .completed
        }
        return .completed(BackfillEvent(progress: finished, completedAt: window.upperBound))
    }

    private func hub(_ harness: TriggerHubTests.Harness, runner: FakeBackfillRunner?) -> TriggerHub {
        var backfill: TriggerHub.BackfillRun?
        if let runner {
            backfill = { await runner.run() }
        }
        return TriggerHub(
            coordinator: harness.coordinator, scene: harness.scene.service, health: harness.scene.health,
            now: harness.scene.clock.closure, backfill: backfill
        )
    }

    @Test("回填完成且历史变了：按 .backfill 重结算一次，并按结算刷新场景")
    func completionResettlesAndRefreshesScene() async throws {
        let harness = try await TriggerHubTests.Harness(result: .corrected(CycleID("cycle-0")))
        let runner = FakeBackfillRunner([Self.completed(historyChanged: true)])
        let hub = hub(harness, runner: runner)

        let result = await hub.continueBackfill()
        #expect(result == Self.completed(historyChanged: true))
        #expect(await harness.coordinator.triggers == [.backfill])
        #expect(try await harness.scene.store.latestSceneSnapshot()?.reason == "settlement")
    }

    @Test("进行中 / 早已完成 / 不需要 / 完成但历史没变：不重结算、不刷新场景")
    func otherResultsDoNotResettle() async throws {
        let harness = try await TriggerHubTests.Harness(result: .corrected(CycleID("cycle-0")))
        let runner = FakeBackfillRunner([
            .inProgress(Self.progress()), .alreadyCompleted, .notNeeded, Self.completed(historyChanged: false),
        ])
        let hub = hub(harness, runner: runner)
        for _ in 0..<4 { _ = await hub.continueBackfill() }
        #expect(await runner.runs == 4)
        #expect(await harness.coordinator.triggers.isEmpty)
        #expect(try await harness.scene.store.latestSceneSnapshot() == nil)
    }

    @Test("没接回填：continueBackfill 返回 nil，什么也不做")
    func noBackfillReturnsNil() async throws {
        let harness = try await TriggerHubTests.Harness()
        #expect(await harness.hub.continueBackfill() == nil)
        #expect(await harness.coordinator.triggers.isEmpty)
    }

    @Test("BG：结算与场景刷新之后接着回填；回填完成同样按 .backfill 重结算")
    func backgroundRefreshContinuesBackfill() async throws {
        let harness = try await TriggerHubTests.Harness(result: .settled(CycleID("cycle-0")))
        let runner = FakeBackfillRunner([Self.completed(historyChanged: true)])
        let hub = hub(harness, runner: runner)
        #expect(await hub.backgroundRefresh())
        #expect(await runner.runs == 1)
        #expect(await harness.coordinator.triggers == [.backgroundRefresh, .backfill])
    }

    @Test("BG：设备锁定时静默退出，不结算也不回填")
    func backgroundRefreshSkipsBackfillWhenLocked() async throws {
        let harness = try await TriggerHubTests.Harness(result: .settled(CycleID("cycle-0")), protectedDataAvailable: { false })
        let runner = FakeBackfillRunner([Self.completed(historyChanged: true)])
        let hub = hub(harness, runner: runner)
        #expect(await hub.backgroundRefresh() == false)
        #expect(await runner.runs == 0)
        #expect(await harness.coordinator.triggers.isEmpty)
    }

    @Test("BG：回填超过它那份时限就返回（照样算成功），回填在后台接着跑、进度按页落库", .timeLimit(.minutes(1)))
    func backgroundBackfillIsTimeBounded() async throws {
        let harness = try await TriggerHubTests.Harness(result: .settled(CycleID("cycle-0")))
        let runner = FakeBackfillRunner([Self.completed(historyChanged: false)], delay: .seconds(2))
        let hub = hub(harness, runner: runner)
        let started = ContinuousClock.now
        #expect(await hub.backgroundRefresh(timeout: 5, backfillTimeout: 0.2))
        #expect(ContinuousClock.now - started < .seconds(1.5))
        #expect(AppCoreConstants.Background.backfillTimeout + AppCoreConstants.Background.networkTimeout <= 28)
    }

    @Test(
        "BG: a backfill past its time limit is not cancelled: it runs to the end, and the steps after its re-settlement run in a task that is not cancelled (29 October 2026)",
        .timeLimit(.minutes(1))
    )
    func timedOutBackfillIsNotCancelled() async throws {
        let harness = try await TriggerHubTests.Harness(result: .settled(CycleID("cycle-0")))
        let runner = FakeBackfillRunner([Self.completed(historyChanged: true)], delay: .milliseconds(400))
        let log = CancellationLog()
        let hub = TriggerHub(
            coordinator: harness.coordinator, scene: harness.scene.service, health: harness.scene.health,
            now: harness.scene.clock.closure, backfill: { await runner.run() }, lateOutcomes: { log.record() }
        )
        #expect(await hub.backgroundRefresh(timeout: 5, backfillTimeout: 0.05))
        #expect(log.values == [false], "the background settlement's own steps")
        // The backfill goes on past its limit; once it finishes, its re-settlement's steps run like any other. A cancelled step would
        // have cut this fake backfill's sleep short and run those steps cancelled, every nested time limit returning at once.
        try await LocalMaintenanceTests.waitUntil { log.values.count == 2 }
        #expect(await harness.coordinator.triggers == [.backgroundRefresh, .backfill])
        #expect(log.values == [false, false])
    }

    // MARK: - 调试页的回填行

    private let zone = TimeZone(secondsFromGMT: 0) ?? .gmt

    @Test("调试页回填行：未开始 / 不需要 / 进行中 x/90（WHOOP 与日聚合两段）/ 暂停原因 / 已完成摘要")
    func debugRowCoversEveryPhase() {
        #expect(DebugDigest.backfillRow(nil, timeZone: zone).value == "未开始")

        let notNeeded = DebugDigest.backfillRow(Self.progress { $0.phase = .notNeeded }, timeZone: zone)
        #expect(notNeeded.value == "不需要（库里已有覆盖近 90 天的历史）")
        #expect(notNeeded.verdict == true)

        let fetching = DebugDigest.backfillRow(Self.progress {
            $0.sleeps.isDone = true
            $0.recoveries.oldestStart = Self.window.upperBound.addingTimeInterval(-63.5 * 86_400)
            $0.requestsUsed = 7
        }, timeZone: zone)
        #expect(fetching.value == "进行中 · WHOOP recovery 64/90 天 · 请求 7/20")
        #expect(fetching.verdict == nil)

        let limited = DebugDigest.backfillRow(Self.progress {
            $0.requestsUsed = 3
            $0.issue = .whoopRateLimited
            $0.pausedUntil = Fixture.at(day: 0, hour: 10.25)
        }, timeZone: zone)
        #expect(limited.value.hasPrefix("进行中 · WHOOP 睡眠 0/90 天 · 请求 3/20 · 暂停：WHOOP 限流，"))
        #expect(limited.verdict == false)

        let offline = DebugDigest.backfillRow(Self.progress {
            $0.sleeps.isDone = true
            $0.requestsUsed = 5
            $0.issue = .whoopTransient
        }, timeZone: zone)
        #expect(offline.value == "进行中 · WHOOP recovery 0/90 天 · 请求 5/20 · 暂停：WHOOP 请求没得到答复（离线、超时或 5xx），下次触发重试")

        let rejected = DebugDigest.backfillRow(Self.progress {
            $0.sleeps.isDone = true
            $0.requestsUsed = 6
            $0.failureStreak = 2
            $0.issue = .whoopRejected
        }, timeZone: zone)
        #expect(rejected.value == "进行中 · WHOOP recovery 0/90 天 · 请求 6/20 · 暂停：WHOOP 拒绝了请求（连续 2 次），下次触发重试")
        #expect(rejected.verdict == false)

        let locked = DebugDigest.backfillRow(Self.progress {
            $0.phase = .health
            $0.dailiesIngested = 42
            $0.requestsUsed = 13
            $0.issue = .healthLocked
        }, timeZone: zone)
        #expect(locked.value == "进行中 · Apple 日聚合 42/90 · 请求 13/20 · 暂停：锁屏读不到 HealthKit，解锁后继续")

        let replayFailed = DebugDigest.backfillRow(Self.progress {
            $0.phase = .replay
            $0.requestsUsed = 13
            $0.issue = .replayFailed
            $0.issueDetail = "boom"
        }, timeZone: zone)
        #expect(replayFailed.value == "进行中 · 等待引擎全量重放 · 请求 13/20 · 失败：引擎重放失败（boom）")

        let done = DebugDigest.backfillRow(Self.progress {
            $0.phase = .completed
            $0.cycles.records = 90
            $0.sleeps.records = 120
            $0.sleeps.naps = 30
            $0.recoveries.records = 90
            $0.workouts = BackfillResourceProgress()
            $0.workouts?.records = 45
            $0.workouts?.isDone = true
            $0.dailiesIngested = 89
            $0.requestsUsed = 15
            $0.activeSeconds = 14.4
            $0.completedAt = Self.window.upperBound.addingTimeInterval(3_600)
        }, timeZone: zone)
        #expect(done.value == "已完成 · 周期 90 · 睡眠 120（小睡 30） · recovery 90 · 锻炼 45 · 日聚合 89 · 请求 15/20 · 用时 14 s（历时 60 min）")
        #expect(done.verdict == true)
        #expect(done.label == "首次回填")
        // 加锻炼之前就完成的回填：锻炼还在补拉。
        let legacy = DebugDigest.backfillRow(Self.progress {
            $0.phase = .completed
            $0.requestsUsed = 13
            $0.completedAt = Self.window.upperBound
        }, timeZone: zone)
        #expect(legacy.value.contains(" · 锻炼 0（补拉中） · "))
    }

    @Test("调试页事件行：backfill 摘要事件解成一句话")
    func debugEventRowSummarisesBackfill() throws {
        let finished = Self.progress {
            $0.phase = .completed
            $0.cycles.records = 90
            $0.sleeps.records = 120
            $0.recoveries.records = 90
            $0.workouts = BackfillResourceProgress()
            $0.workouts?.records = 45
            $0.dailiesIngested = 89
            $0.requestsUsed = 15
            $0.historyChanged = true
            $0.replayedUpTo = "99"
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let detail = try encoder.encode(BackfillEvent(progress: finished, completedAt: Self.window.upperBound))
        let rows = DebugDigest.eventRows([
            EventLogSnapshot(recordedAt: Self.window.upperBound, cycleID: "99", kind: BackfillService.eventKind, detail: detail),
        ])
        #expect(rows.first?.summary == "周期 90 · 睡眠 120 · recovery 90 · 锻炼 45 · 日聚合 89 · 请求 15/20 · 重放到 99")
        // 加锻炼之前落的事件（没有 workouts 键）：照旧解得开，不写锻炼一项。
        var legacyJSON = try #require(try JSONSerialization.jsonObject(with: detail) as? [String: Any])
        legacyJSON.removeValue(forKey: "workouts")
        let legacyDetail = try JSONSerialization.data(withJSONObject: legacyJSON, options: [.sortedKeys])
        let legacy = DebugDigest.eventRows([
            EventLogSnapshot(recordedAt: Self.window.upperBound, cycleID: "99", kind: BackfillService.eventKind, detail: legacyDetail),
        ])
        #expect(legacy.first?.summary == "周期 90 · 睡眠 120 · recovery 90 · 日聚合 89 · 请求 15/20 · 重放到 99")
    }
}
