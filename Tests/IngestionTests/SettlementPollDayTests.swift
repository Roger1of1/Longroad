import Foundation
import Storage
import Testing
import VitalsCore
@testable import Ingestion

/// 阶段 5 C 线（裁定 R-P5-C4）：一整天、每 10 分钟一个触发（前台 / 解锁）时，轮询节制把 WHOOP 请求压在当日预算（12 次）之内，
/// 同时第二天清晨照常结算；整天被限流的日子也不会狂打 WHOOP，限流解除后自己结算出来。
///
/// 时间布局（距 1970-01-01 00:00 UTC 的小时数，日历按 UTC）：
/// - 周期 P 从 23 h 开始（前夜入睡），主睡眠 s1 = 23 → 31（01-02 07:00 起床）；P 的 recovery 已打分。
/// - 周期 O 从 47 h 开始（01-02 23:00 入睡），主睡眠 s2 = 47 → 55（01-03 07:00 起床）：55 h 起 WHOOP 这一页才有 O（P 随之闭合），
///   O 的 recovery 55.5 h 之前还是 PENDING。
/// 触发：31.5 h 起每 10 分钟一次（前台与解锁交替），55 h 10 min 另有一次睡眠观察者（WHOOP 往健康写了睡眠）。
/// 节制下两天的账（01-03）：23 h 起的两个探针各 1 个请求（54:00、54:45）→ 观察者那次完整拉取 4 个（周期、睡眠、recovery、锻炼）
/// → 等打分 3 个 → 打分后那次 3 个结算，恰好 12。
/// 串行：SwiftData 内存容器并发创建会段错误。
@Suite("WHOOP 轮询节制：一整天的请求数", .serialized)
struct SettlementPollDayTests {

    private func at(_ hours: Double) -> Date { Date(timeIntervalSince1970: hours * 3_600) }

    private func cycle(_ id: String, start: Double, end: Double?) -> CycleRecord {
        CycleRecord(
            cycleID: CycleID(id), start: at(start), end: end.map(at), timezoneOffset: 0, strain: end == nil ? nil : 12,
            scoreState: end == nil ? .pendingScore : .scored, updatedAt: at(end ?? start)
        )
    }

    private func sleep(_ id: String, start: Double, end: Double) -> SleepRecord {
        SleepRecord(
            sleepID: SleepID(id), start: at(start), end: at(end), timezoneOffset: 0, isNap: false, scoreState: .scored,
            totalSleepTime: 26_400, remTime: 6_600, slowWaveTime: 5_400, awakeTime: 1_800, respiratoryRate: 14.2,
            sleepNeeded: 28_800, updatedAt: at(end)
        )
    }

    private func recovery(_ cycle: String, sleep: String, scored: Bool, updatedAt: Double) -> RecoveryRecord {
        RecoveryRecord(
            cycleID: CycleID(cycle), sleepID: SleepID(sleep), scoreState: scored ? .scored : .pendingScore, userCalibrating: false,
            restingHeartRate: scored ? 52 : nil, hrvRMSSD: scored ? 61 : nil, spo2Percentage: scored ? 96 : nil,
            skinTempCelsius: scored ? 33.2 : nil, updatedAt: at(updatedAt)
        )
    }

    /// WHOOP 这一刻的样子（见类型注释的时间布局）。
    private func stage(_ whoop: FakeWhoopSource, hours: Double) async {
        if hours < 55 {
            await whoop.setCycles([cycle("P", start: 23, end: nil)])
            await whoop.setSleeps([sleep("s1", start: 23, end: 31)])
        } else {
            await whoop.setCycles([cycle("O", start: 47, end: nil), cycle("P", start: 23, end: 47)])
            await whoop.setSleeps([sleep("s1", start: 23, end: 31), sleep("s2", start: 47, end: 55)])
            await whoop.setRecovery(recovery("O", sleep: "s2", scored: hours >= 55.5, updatedAt: hours >= 55.5 ? 55.5 : 55), for: CycleID("O"))
        }
    }

    private func calls(_ whoop: FakeWhoopSource) async -> Int {
        let recent = await whoop.recentCyclesCallCount
        let sleeps = await whoop.sleepsStarts.count
        let recoveries = await whoop.recoveryCalls.count
        let workouts = await whoop.workoutsCalls.count
        let cycles = await whoop.cyclesCalls.count
        return recent + sleeps + recoveries + workouts + cycles
    }

    private struct DayRun {
        var requestsByDay: [String: Int] = [:]
        var settledOAt: Double?
        var results: [SettlementResult] = []
    }

    /// 31.5 h → `endHours` 每 10 分钟一个触发；`limited(hours)` 为 true 时 WHOOP 回 429（服务端要求 60 s）。
    private func run(
        governed: Bool, endHours: Double = 60, limited: @Sendable (Double) -> Bool = { _ in false }
    ) async throws -> DayRun {
        let clock = WhoopTrafficFixtures.Clock(at(31.5))
        let calendar = WhoopTrafficFixtures.utc
        let whoop = FakeWhoopSource(cycles: [])
        await whoop.setRecovery(recovery("P", sleep: "s1", scored: true, updatedAt: 31.2), for: CycleID("P"))
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let governor = WhoopTrafficFixtures.governor(clock: clock)
        let coordinator = SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(), engine: FakeEngine(), age: nil,
            budgetStore: WhoopTrafficFixtures.BudgetStore(), backfill: nil, traffic: governed ? governor : nil,
            now: { clock.now }, calendar: calendar
        )
        var runResult = DayRun()
        var tick = 0
        // 按整分钟推进（浮点小时累加会在 55.5 h 这样的边界上差一个 ulp）。
        var minutes = 31 * 60 + 30
        var observerFired = false
        while Double(minutes) <= endHours * 60 {
            let hours = Double(minutes) / 60
            clock.set(at(hours))
            await stage(whoop, hours: hours)
            await whoop.setError(limited(hours) ? .rateLimited(resetAfter: 60) : nil)
            let before = await calls(whoop)
            let trigger: SettlementTrigger
            if !observerFired, minutes >= 55 * 60 + 10 {
                trigger = .healthKitSleepObserver
                observerFired = true
            } else {
                trigger = tick.isMultiple(of: 2) ? .foreground : .protectedDataAvailable
            }
            let result = await coordinator.settle(trigger: trigger)
            runResult.results.append(result)
            let day = WhoopRequestBudget.dayKey(for: clock.now, calendar: calendar)
            runResult.requestsByDay[day, default: 0] += await calls(whoop) - before
            if runResult.settledOAt == nil, let settlement = try await store.settlement(forCycle: CycleID("O")), !settlement.isProvisional {
                runResult.settledOAt = hours
            }
            tick += 1
            if trigger != .healthKitSleepObserver { minutes += 10 }
        }
        return runResult
    }

    @Test("节制下：01-02 与 01-03 两天各 ≤ 12 次请求；P 在第一次触发就结算，O 在打分后 15 分钟内结算（没有节制时同样的触发是几百次请求）")
    func dailyBudgetHolds() async throws {
        let governed = try await run(governed: true)
        #expect((governed.requestsByDay["1970-01-02"] ?? 0) <= WhoopRequestBudget.dailyLimit)
        #expect((governed.requestsByDay["1970-01-03"] ?? 0) <= WhoopRequestBudget.dailyLimit)
        #expect(governed.results.first == .settled(CycleID("P")))
        let settledO = try #require(governed.settledOAt)
        #expect(settledO >= 55.5 && settledO <= 55.5 + 0.25, "O 在打分后 15 分钟内结算：\(settledO)")

        let legacy = try await run(governed: false)
        #expect(legacy.requestsByDay.values.reduce(0, +) > 300)
        #expect(legacy.settledOAt != nil)
    }

    @Test("整天被限流（01-03 07:00–12:00 一直 429）：请求数有界（指数退避到 1 h）、不写结算、不崩；限流解除后自己结算出来")
    func rateLimitedDayDegradesGracefully() async throws {
        let run = try await run(governed: true, endHours: 66, limited: { $0 >= 55 && $0 < 60 })
        let limitedDay = run.requestsByDay["1970-01-03"] ?? 0
        #expect(limitedDay <= 2 * WhoopRequestBudget.dailyLimit, "限流期间每次 429 只花一个请求，闸按指数退避：\(limitedDay)")
        let settledO = try #require(run.settledOAt, "限流解除后要结算出来")
        #expect(settledO >= 60 && settledO <= 60 + 1.5, "闸至多 1 h + 15 min 抖动：\(settledO)")
        #expect(run.results.contains { if case .rateLimited = $0 { true } else { false } })
    }
}
