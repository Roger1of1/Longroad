import Foundation
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 内存里的预算存储（跨编排器实例保留计数，模拟 App Group UserDefaults）。
private final class WorkoutBudgetMemory: WhoopRequestBudgetStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var stored: WhoopRequestBudget?

    init(_ initial: WhoopRequestBudget? = nil) { stored = initial }

    func load() -> WhoopRequestBudget? {
        lock.lock(); defer { lock.unlock() }
        return stored
    }

    func save(_ budget: WhoopRequestBudget) {
        lock.lock(); defer { lock.unlock() }
        stored = budget
    }
}

/// 阶段 4 收口：日常结算与周期、睡眠同批拉 WHOOP 锻炼并落库（按 `updated_at` 幂等），计入当日请求预算但只用余量；
/// 锻炼与 Apple 锻炼经 `MergedWorkoutReader` 去重合并。串行执行（SwiftData 内存容器）。
@Suite("结算：WHOOP 锻炼的拉取与落库（阶段 4 收口）", .serialized)
struct SettlementWorkoutTests {

    private let calendar = Calendar.deterministic(offset: 0)

    /// 第 `day` 天清晨（第 day+1 天 07:30）。
    private func morning(day: Int) -> Date { EngineFixtures.date(day: day + 1, hour: 7.5) }

    /// 库里已有前一天周期（"9"）打过分的 recovery：追赶不补拉它，请求计数只看主路径与锻炼。
    private func makeStore() async throws -> VitalsStore {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        _ = try await store.ingest(recovery: EngineFixtures.recovery(day: 8), fetchedAt: EngineFixtures.date(day: 9, hour: 7.5))
        return store
    }

    /// 第 `day` 天清晨的 WHOOP 假源：页里两条（进行中的第 day 天周期、刚闭合的前一天）、两条主睡眠、两条 recovery。
    private func whoop(day: Int) async -> FakeWhoopSource {
        let source = FakeWhoopSource(cycles: [EngineFixtures.cycle(day: day, isOpen: true), EngineFixtures.cycle(day: day - 1)])
        await source.setSleeps([EngineFixtures.sleep(day: day - 1), EngineFixtures.sleep(day: day)])
        await source.setRecovery(EngineFixtures.recovery(day: day - 1), for: CycleID("\(day)"))
        await source.setRecovery(EngineFixtures.recovery(day: day), for: CycleID("\(day + 1)"))
        return source
    }

    private func coordinator(
        whoop: FakeWhoopSource, store: VitalsStore, engine: FakeEngine = FakeEngine(),
        budgetStore: (any WhoopRequestBudgetStoring)? = nil, now: Date
    ) -> SettlementCoordinator {
        SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(), engine: engine, age: nil, budgetStore: budgetStore,
            now: { now }, calendar: calendar
        )
    }

    @Test("与周期、睡眠同批拉：回看窗 = 周期起点 − 48 h（与睡眠同一个）；逐条落库，同日再触发不重复；打分后的新版本覆盖；锻炼的变化不让引擎重放")
    func settlementFetchesAndStoresWorkouts() async throws {
        let store = try await makeStore()
        let source = await whoop(day: 9)
        // 周期 "10" 第 9 天 23:00 起 → 回看窗从第 7 天 23:00 起。
        let beforeWindow = BackfillDataset.workout(day: 7, hour: 12, id: "w-old")
        let pending = WhoopWorkoutRecord(
            workoutID: WorkoutID("w-a"), start: EngineFixtures.date(day: 8, hour: 18), end: EngineFixtures.date(day: 8, hour: 18.75),
            timezoneOffset: 0, sportName: "running", sportID: nil, scoreState: .pendingScore, strain: nil, averageHeartRate: nil,
            maxHeartRate: nil, kilojoule: nil, percentRecorded: nil, distanceMeter: nil, altitudeGainMeter: nil,
            altitudeChangeMeter: nil, zoneDurations: [], updatedAt: EngineFixtures.date(day: 8, hour: 18.8)
        )
        let morningRun = BackfillDataset.workout(day: 9, hour: 7, id: "w-b")
        await source.setWorkouts([beforeWindow, pending, morningRun])
        let engine = FakeEngine()
        let now = morning(day: 9)
        let first = coordinator(whoop: source, store: store, engine: engine, now: now)

        #expect(await first.settle(trigger: .foreground) == .settled(CycleID("10")))
        let calls = await source.workoutsCalls
        #expect(calls.count == 1)
        #expect(calls.first?.start == EngineFixtures.date(day: 7, hour: 23) && calls.first?.end == nil)
        #expect(await source.sleepsStarts.first == calls.first?.start, "与睡眠同一个回看窗")
        #expect(try await store.whoopWorkouts(from: .distantPast, to: .distantFuture) == [pending, morningRun])
        #expect(await first.requestBudget(at: now).requests == 4, "主路径 3 次 + 锻炼 1 次")
        let engineRunsAfterFirst = await engine.calls.count

        // 同日再触发（已结算、来源没变）：锻炼再拉一次，落库 unchanged；WHOOP 给 w-a 打了分（新 updated_at）→ 覆盖。
        let scored = BackfillDataset.workout(day: 8, hour: 18, id: "w-a")
        await source.setWorkouts([beforeWindow, scored, morningRun])
        #expect(await first.settle(trigger: .protectedDataAvailable) == .alreadySettled(CycleID("10")))
        #expect(try await store.whoopWorkouts(from: .distantPast, to: .distantFuture) == [scored, morningRun])
        #expect(await engine.calls.count == engineRunsAfterFirst, "锻炼不进引擎：它变了不让已结算的那天重放")
        #expect(await first.requestBudget(at: now).requests == 8)
    }

    @Test("锻炼拉取失败（缺 read:workout 被拒、离线）不影响结算：结算照常写，计一次请求，库里没有锻炼")
    func workoutFailureDoesNotBlockSettlement() async throws {
        let store = try await makeStore()
        let source = await whoop(day: 9)
        await source.setWorkouts([BackfillDataset.workout(day: 9, hour: 7, id: "w-b")])
        await source.setWorkoutsError(.rejected)
        let now = morning(day: 9)
        let coordinator = coordinator(whoop: source, store: store, now: now)

        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("10")))
        #expect(try await store.settlement(forCycle: CycleID("10")) != nil)
        #expect(await source.workoutsCalls.count == 1)
        #expect(try await store.whoopWorkouts(from: .distantPast, to: .distantFuture).isEmpty)
        #expect(await coordinator.requestBudget(at: now).requests == 4)
    }

    @Test(
        "锻炼只用当日余量：主路径 3 次不受阻，拉完主路径还有余量才拉锻炼——当日计数不会因锻炼超过 12",
        arguments: [(used: 8, fetches: true, total: 12), (used: 9, fetches: false, total: 12), (used: 0, fetches: true, total: 4)]
    )
    func workoutsOnlySpendRemainingBudget(used: Int, fetches: Bool, total: Int) async throws {
        let store = try await makeStore()
        let source = await whoop(day: 9)
        let now = morning(day: 9)
        let budget = WorkoutBudgetMemory(WhoopRequestBudget(dayKey: WhoopRequestBudget.dayKey(for: now, calendar: calendar), requests: used))
        let coordinator = coordinator(whoop: source, store: store, budgetStore: budget, now: now)

        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("10")))
        #expect(await source.workoutsCalls.count == (fetches ? 1 : 0))
        #expect(budget.load()?.requests == total)
    }

    // MARK: - 与 Apple 锻炼合并

    @Test("MergedWorkoutReader：WHOOP 锻炼读库、Apple 锻炼现查，按规格 4.2 去重；与 [from, to) 重叠的都算（WHOOP 往前放宽 24 h 再按结束筛）")
    func mergedReaderCombinesStoredWhoopWithAppleWorkouts() async throws {
        let store = try await makeStore()
        let fetchedAt = EngineFixtures.date(day: 20)
        let from = EngineFixtures.date(day: 10)
        let to = EngineFixtures.date(day: 11)
        let spansMidnight = BackfillDataset.workout(day: 9, hour: 23.5, id: "w-night", minutes: 60)
        let endedBefore = BackfillDataset.workout(day: 9, hour: 22, id: "w-before", minutes: 60)
        let tooEarly = BackfillDataset.workout(day: 8, hour: 23, id: "w-far", minutes: 30 * 60)
        let sameAsApple = BackfillDataset.workout(day: 10, hour: 18, id: "w-run")
        let afterWindow = BackfillDataset.workout(day: 11, hour: 6, id: "w-next")
        for record in [spansMidnight, endedBefore, tooEarly, sameAsApple, afterWindow] {
            _ = try await store.ingest(whoopWorkout: record, fetchedAt: fetchedAt)
        }
        let appleRun = WorkoutRecord(
            workoutID: WorkoutID("apple:run"), start: EngineFixtures.date(day: 10, hour: 17.95),
            end: EngineFixtures.date(day: 10, hour: 18.7), sport: "running", strain: nil, zoneDurations: [], source: .appleWatch
        )
        let asked = AppleCallLog()
        let reader = MergedWorkoutReader(store: store) { start, end in
            await asked.record(start, end)
            return [appleRun]
        }

        let merged = try await reader.workouts(from: from, to: to)
        #expect(await asked.calls == [AppleCallLog.Call(start: from, end: to)])
        #expect(merged.map(\.whoopID) == [WorkoutID("whoop:w-night"), WorkoutID("whoop:w-run")])
        let run = try #require(merged.last)
        #expect(run.appleID == WorkoutID("apple:run"), "与 Apple 同一次：合并成一条")
        #expect(run.strain == 10.5 && run.whoopZoneDurations == sameAsApple.zoneDurations)
        #expect(MergedWorkoutReader.whoopLookback == 24 * 3_600)
    }

    @Test("MergedWorkoutReader.records：两个来源的原始记录都给、不合并（Apple 在前，WHOOP 带 whoop: 前缀）；workouts 即它的合并；HealthKit 读不到原样抛")
    func recordsGiveBothRawSourcesForTheAdoptionJudge() async throws {
        let store = try await makeStore()
        let fetchedAt = EngineFixtures.date(day: 20)
        let from = EngineFixtures.date(day: 10)
        let to = EngineFixtures.date(day: 11)
        let spansMidnight = BackfillDataset.workout(day: 9, hour: 23.5, id: "w-night", minutes: 60)
        let endedBefore = BackfillDataset.workout(day: 9, hour: 22, id: "w-before", minutes: 60)
        let sameAsApple = BackfillDataset.workout(day: 10, hour: 18, id: "w-run")
        for record in [spansMidnight, endedBefore, sameAsApple] {
            _ = try await store.ingest(whoopWorkout: record, fetchedAt: fetchedAt)
        }
        let appleRun = WorkoutRecord(
            workoutID: WorkoutID("apple:run"), start: EngineFixtures.date(day: 10, hour: 17.95),
            end: EngineFixtures.date(day: 10, hour: 18.7), sport: "running", strain: nil, zoneDurations: [], source: .appleWatch
        )
        let reader = MergedWorkoutReader(store: store) { _, _ in [appleRun] }

        let records = try await reader.records(from: from, to: to)
        #expect(records == [appleRun, spansMidnight.workoutRecord, sameAsApple.workoutRecord], "同一次训练两边都在：判据自己合并、回退 WHOOP 区间")
        #expect(records.last?.zoneDurations == sameAsApple.zoneDurations)
        let merged = try await reader.workouts(from: from, to: to)
        #expect(merged == WorkoutDeduplicator.merge(apple: [appleRun], whoop: [spansMidnight.workoutRecord, sameAsApple.workoutRecord]))

        // 「读不到」不是「没有锻炼」：HealthKit 的错误原样抛出，不给空数组。
        let locked = MergedWorkoutReader(store: store) { _, _ in throw LockedHealthRead() }
        await #expect(throws: LockedHealthRead.self) { try await locked.records(from: from, to: to) }
        await #expect(throws: LockedHealthRead.self) { try await locked.workouts(from: from, to: to) }
    }
}

/// HealthKit 锁屏读不到（测试用的错误）。
private struct LockedHealthRead: Error {}

/// 记下 Apple 锻炼查询收到的区间（阶段 1 教训：假对象要记下实际参数）。
private actor AppleCallLog {
    struct Call: Equatable {
        let start: Date
        let end: Date
    }

    private(set) var calls: [Call] = []

    func record(_ start: Date, _ end: Date) {
        calls.append(Call(start: start, end: end))
    }
}
