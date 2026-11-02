import Foundation
import Ingestion
import Storage
import Synchronization
import Testing
import VitalsCore
@testable import AppCore

/// 记录每次运行的周序号的假作业；`failures` 次之前的运行抛错。
final class RecordingWeeklyJob: WeeklyJob, Sendable {
    struct Failure: Error {}

    let id: String
    let everyWeeks: Int
    private let state: Mutex<(runs: [Int], failuresRemaining: Int)>
    private let delay: Duration?

    init(id: String = "recording", everyWeeks: Int = 1, failures: Int = 0, delay: Duration? = nil) {
        self.id = id
        self.everyWeeks = everyWeeks
        self.delay = delay
        state = Mutex(([], failures))
    }

    /// 每次运行（含失败的）拿到的周序号。
    var runs: [Int] { state.withLock { $0.runs } }

    func run(weekIndex: Int) async throws {
        if let delay {
            try await Task.sleep(for: delay)
        }
        let fails = state.withLock { value -> Bool in
            value.runs.append(weekIndex)
            guard value.failuresRemaining > 0 else { return false }
            value.failuresRemaining -= 1
            return true
        }
        if fails { throw Failure() }
    }
}

/// 周任务运行器（阶段 4 计划 Task 10）：每个作业按 `WeekIndex` 每周（或每 N 周）至多成功一次，成功才记，失败下次结算补跑。
@Suite("周任务运行器：每周一次、成功才记、失败或锁屏下次补跑", .serialized)
struct WeeklyJobRunnerTests {
    /// 2026-03-02（周一）10:00 +08:00 起的时钟。
    static let monday = Fixture.at(day: 1, hour: 10)
    static let week: TimeInterval = 7 * 86_400

    @Test("周任务每周只跑一次（同周多次结算幂等）")
    func runsOncePerWeek() async throws {
        let clock = TestClock(Self.monday)
        let defaults = makeDefaults()
        let job = RecordingWeeklyJob(delay: .milliseconds(50))
        let runner = WeeklyJobRunner(defaults: defaults, now: clock.closure, calendar: Fixture.calendar)
        await runner.register(job)
        let thisWeek = WeekIndex.index(of: Self.monday, calendar: Fixture.calendar)

        await runner.runDue()
        clock.set(Fixture.at(day: 7, hour: 23.9))          // 同一周的周日深夜
        await runner.runDue()
        // 并发进来的两个触发（解锁即回前台）：第二个等第一个做完，看到本周已成功，不再跑。
        async let first: Void = runner.runDue()
        async let second: Void = runner.runDue()
        _ = await (first, second)
        #expect(job.runs == [thisWeek])
        #expect(await runner.lastSuccessfulWeek(jobID: job.id) == thisWeek)

        clock.set(Fixture.at(day: 8, hour: 0))             // 下周一 00:00 换周
        await runner.runDue()
        await runner.runDue()
        #expect(job.runs == [thisWeek, thisWeek + 1])

        // 新进程（新的运行器、同一份 App Group defaults）同周不重跑。
        let restarted = WeeklyJobRunner(defaults: defaults, now: clock.closure, calendar: Fixture.calendar, jobs: [job])
        await restarted.runDue()
        #expect(job.runs == [thisWeek, thisWeek + 1])
        #expect(defaults.defaults.object(forKey: "weeklyJobs.lastWeek.recording") as? Int == thisWeek + 1)
    }

    @Test("每 4 周的作业：本周序号 − 上次成功序号 ≥ 4 才跑；时钟倒退不跑")
    func everyFourWeeks() async throws {
        let clock = TestClock(Self.monday)
        let job = RecordingWeeklyJob(id: "monthly", everyWeeks: 4)
        let runner = WeeklyJobRunner(defaults: makeDefaults(), now: clock.closure, calendar: Fixture.calendar, jobs: [job])
        let start = WeekIndex.index(of: Self.monday, calendar: Fixture.calendar)
        for offset in 0..<9 {
            clock.set(Self.monday.addingTimeInterval(Double(offset) * Self.week))
            await runner.runDue()
        }
        #expect(job.runs == [start, start + 4, start + 8])
        clock.set(Self.monday)
        await runner.runDue()
        #expect(job.runs == [start, start + 4, start + 8])
    }

    @Test("周任务失败时成功才记，下次结算补跑；一个作业失败不挡其它作业")
    func failureIsRetriedNextTime() async throws {
        let clock = TestClock(Self.monday)
        let flaky = RecordingWeeklyJob(id: "flaky", failures: 1)
        let steady = RecordingWeeklyJob(id: "steady")
        let runner = WeeklyJobRunner(defaults: makeDefaults(), now: clock.closure, calendar: Fixture.calendar, jobs: [flaky, steady])
        let thisWeek = WeekIndex.index(of: Self.monday, calendar: Fixture.calendar)

        await runner.runDue()
        #expect(flaky.runs == [thisWeek] && steady.runs == [thisWeek])
        #expect(await runner.lastSuccessfulWeek(jobID: "flaky") == nil)
        #expect(await runner.lastSuccessfulWeek(jobID: "steady") == thisWeek)

        clock.advance(by: 3_600)
        await runner.runDue()
        #expect(flaky.runs == [thisWeek, thisWeek])
        #expect(steady.runs == [thisWeek])
        #expect(await runner.lastSuccessfulWeek(jobID: "flaky") == thisWeek)
    }

    @Test("注册同一 id 的作业替换旧的，不重复跑")
    func registeringSameIDReplaces() async throws {
        let clock = TestClock(Self.monday)
        let old = RecordingWeeklyJob(id: "same")
        let new = RecordingWeeklyJob(id: "same")
        let runner = WeeklyJobRunner(defaults: makeDefaults(), now: clock.closure, calendar: Fixture.calendar, jobs: [old])
        await runner.register(new)
        await runner.runDue()
        #expect(old.runs.isEmpty && new.runs.count == 1)
    }

    // MARK: - 与触发中枢

    @Test("周任务失败或锁屏时，下次结算补跑：结算成功才跑；锁屏的后台唤醒不跑，解锁后的结算补上")
    func triggerHubRunsDueJobsAfterSuccessfulSettlement() async throws {
        let locked = TestFlag(true)
        let scene = try await SceneServiceTests.Harness(now: Self.monday, protectedDataAvailable: { !locked.isOn })
        try await scene.seedNormalDay()
        await scene.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 60)
        let job = RecordingWeeklyJob(failures: 1)
        let runner = WeeklyJobRunner(defaults: scene.defaults, now: scene.clock.closure, calendar: Fixture.calendar, jobs: [job])
        let coordinator = FakeSettlementPerformer(result: .settled(CycleID("cycle-1")))
        let hub = TriggerHub(
            coordinator: coordinator, scene: scene.service, health: scene.health, now: scene.clock.closure, weeklyJobs: runner
        )
        let thisWeek = WeekIndex.index(of: Self.monday, calendar: Fixture.calendar)

        // 锁屏的后台唤醒：静默退出，不结算、不跑周任务。
        #expect(await hub.backgroundRefresh(timeout: 5, backfillTimeout: 1) == false)
        #expect(job.runs.isEmpty)

        // 解锁后的结算成功 → 跑；这次失败 → 不记。已结算、待打分不跑。
        locked.set(false)
        await hub.protectedDataAvailable()
        #expect(job.runs == [thisWeek])
        for result in [SettlementResult.alreadySettled(CycleID("cycle-1")), .pending(nextAttempt: nil), .noData] {
            await coordinator.setResult(result)
            await hub.appBecameActive()
        }
        #expect(job.runs == [thisWeek])

        // 下一次结算成功（后台刷新也算）补跑并记下；同周再结算不重跑。
        await coordinator.setResult(.provisional(CycleID("cycle-1")))
        #expect(await hub.backgroundRefresh(timeout: 5, backfillTimeout: 1))
        #expect(job.runs == [thisWeek, thisWeek])
        await coordinator.setResult(.corrected(CycleID("cycle-1")))
        await hub.appBecameActive()
        #expect(job.runs == [thisWeek, thisWeek])
        #expect(await runner.lastSuccessfulWeek(jobID: job.id) == thisWeek)
    }
}

/// The weekly prune of SwiftData's change history (research ST-3 follow-up). What it deletes on disk is checked in
/// `StoreHistoryTests` (StorageTests); here, its place among the weekly jobs and a run against a store.
@Suite("StoreHistoryPruneJob: weekly, a week kept, runs against a store")
struct StoreHistoryPruneJobTests {

    @Test("Weekly cadence, a stable id and a week of history kept; two runs the same week on a written store do not throw and leave its rows")
    func runsWeeklyAndKeepsTheRows() async throws {
        let store = try Fixture.makeStore()
        try await store.appendEvent(cycleID: "1", kind: "engineRun", detail: Data("{}".utf8), at: WeeklyJobRunnerTests.monday)
        let clock = TestClock(WeeklyJobRunnerTests.monday)
        let job = StoreHistoryPruneJob(store: store, now: clock.closure)
        #expect(job.id == "storeHistoryPrune" && job.everyWeeks == 1)
        #expect(AppCoreConstants.WeeklyJobs.historyRetention == 7 * 86_400)

        let before = try await store.rowCounts()
        try await job.run(weekIndex: 1)
        try await job.run(weekIndex: 1)
        #expect(try await store.rowCounts() == before)
    }
}
