import Foundation
import Storage
import Testing
import VitalsCore
@testable import Ingestion

/// 首次启动回填的锻炼一类（阶段 4 收口）：新开的回填在周期之后逐页拉锻炼（停在页边界可续拉、不算改变历史）；加锻炼之前就完成
/// （或判为不需要）的回填，下一次触发单独补拉近 90 天的锻炼。时刻同 `BackfillServiceTests`：now = 第 100 天 07:30，
/// 回填窗 = [第 10 天 07:30, now)。串行执行（SwiftData 内存容器）。
@Suite("首次启动回填：锻炼（阶段 4 收口）", .serialized)
struct BackfillWorkoutTests {

    static let now = EngineFixtures.date(day: 100, hour: 7.5)
    static let windowStart = EngineFixtures.date(day: 10, hour: 7.5)

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private func service(whoop: FakeBackfillWhoop, store: VitalsStore, now: @escaping @Sendable () -> Date = { BackfillWorkoutTests.now }) -> BackfillService {
        BackfillService(whoop: whoop, store: store, health: FakeBackfillHealth(), now: now)
    }

    private func storedWorkouts(_ store: VitalsStore) async throws -> [WhoopWorkoutRecord] {
        try await store.whoopWorkouts(from: .distantPast, to: .distantFuture)
    }

    @Test("新开的回填：锻炼在周期之后逐页拉；限流停在页边界（仍挡追赶），重置后从游标接着拉，前三类不重拉")
    func newBackfillResumesWorkoutsFromCursor() async throws {
        let store = try makeStore()
        let clock = SteppingClock(Self.now)
        // 每天一次：窗内第 10–99 天 18:00 共 90 条（4 页：25 / 25 / 25 / 15）。
        let whoop = FakeBackfillWhoop(.days(0..<100, workoutEvery: 1))
        await whoop.fail(.workouts, onCall: 2, with: .rateLimited(resetAfter: 60))
        let engine = FakeEngine()

        guard case .inProgress(let paused) = await service(whoop: whoop, store: store, now: { clock.now }).run(engine: engine) else {
            Issue.record("锻炼第 2 页限流应停在进行中")
            return
        }
        #expect(paused.phase == .whoop && paused.currentResource == .workouts)
        #expect(paused[.workouts].pages == 1 && paused[.workouts].nextToken == "workouts-25")
        #expect(try await storedWorkouts(store).count == 25)
        #expect(await service(whoop: whoop, store: store, now: { clock.now }).blocksCatchUp())
        #expect(await engine.calls.isEmpty, "还没拉完，不重放")

        clock.advance(by: 61)
        guard case .completed(let event) = await service(whoop: whoop, store: store, now: { clock.now }).run(engine: engine) else {
            Issue.record("重置之后应接着拉完")
            return
        }
        #expect(await whoop.calls(for: .workouts).map(\.nextToken) == [nil, "workouts-25", "workouts-25", "workouts-50", "workouts-75"])
        #expect(await whoop.calls(for: .cycles).count == 4, "前三类不重拉")
        #expect(await whoop.calls(for: .workouts).allSatisfy { $0.start == Self.windowStart && $0.end == Self.now })
        #expect(event.workouts == 90)
        #expect(event.requestsUsed == 18, "5 + 4 + 4 页 + 锻炼 4 页 + 一次 429")
        #expect(try await storedWorkouts(store).count == 90)
    }

    @Test("锻炼不进引擎：只有锻炼的账号——回填完成、落库，但不算改变历史（不重放、不要求重结算）")
    func workoutsAloneDoNotChangeHistory() async throws {
        let store = try makeStore()
        var dataset = BackfillDataset()
        dataset.workouts = [BackfillDataset.workout(day: 50, hour: 18, id: "w-1"), BackfillDataset.workout(day: 60, hour: 7, id: "w-2")]
        let engine = FakeEngine()
        let result = await service(whoop: FakeBackfillWhoop(dataset), store: store).run(engine: engine)
        guard case .completed(let event) = result else {
            Issue.record("应完成，实际 \(result)")
            return
        }
        #expect(event.workouts == 2)
        #expect(event.historyChanged == false)
        #expect(result.requiresResettlement == false)
        #expect(await engine.calls.isEmpty)
        #expect(try await storedWorkouts(store).map(\.workoutID) == [WorkoutID("w-1"), WorkoutID("w-2")])
    }

    @Test("加锻炼之前就完成的回填（进度行没有锻炼键）：下一次触发单独补拉近 90 天的锻炼——窗口对齐到这次运行而不是原回填窗；不重放、不挡追赶、结果仍是已完成；限流停下接着拉，拉完不再拉")
    func legacyCompletedBackfillPullsWorkoutsOnce() async throws {
        let store = try makeStore()
        // 旧进度行：40 天前完成的回填（窗口 [第 −30 天, 第 60 天)），没有锻炼这一类——编码出来与这一版之前的行同形（nil 不写键）。
        var legacy = BackfillProgress(window: EngineFixtures.date(day: -30)..<EngineFixtures.date(day: 60), startedAt: EngineFixtures.date(day: 60))
        legacy.phase = .completed
        legacy.completedAt = EngineFixtures.date(day: 60, hour: 1)
        legacy.dailyWindowRevision = BackfillPlanner.dailyWindowRevision
        legacy.restingHeartRateRevision = BackfillPlanner.restingHeartRateRevision
        let payload = try JSONEncoder().encode(legacy)
        #expect(!String(decoding: payload, as: UTF8.self).contains("workouts"), "前提：与旧行同形")
        try await store.saveState(
            featureKey: BackfillService.featureKey, payload: payload, engineVersion: BackfillService.progressVersion, at: .distantPast
        )

        let clock = SteppingClock(Self.now)
        let whoop = FakeBackfillWhoop(.days(0..<100, workoutEvery: 1))
        await whoop.fail(.workouts, onCall: 3, with: .rateLimited(resetAfter: 60))
        let engine = FakeEngine()
        let first = service(whoop: whoop, store: store, now: { clock.now })
        #expect(await first.blocksCatchUp() == false)
        #expect(await first.run(engine: engine) == .alreadyCompleted)
        #expect(await whoop.calls.map(\.resource) == [.workouts, .workouts, .workouts], "只拉锻炼")
        #expect(await whoop.calls.allSatisfy { $0.start == Self.windowStart && $0.end == Self.now }, "窗口 = 这次运行的近 90 天")
        #expect(try await storedWorkouts(store).count == 50)
        let paused = try #require(await first.progress())
        #expect(paused.phase == .completed && paused.workoutsPending && paused[.workouts].nextToken == "workouts-50")
        #expect(paused.workoutsWindowStart == Self.windowStart && paused.workoutsWindowEnd == Self.now)
        #expect(await first.blocksCatchUp() == false, "补拉不挡追赶")

        // 限流重置后（晚了一天也一样）：窗口不再变，从游标接着拉完。
        clock.advance(by: 86_400)
        #expect(await service(whoop: whoop, store: store, now: { clock.now }).run(engine: engine) == .alreadyCompleted)
        #expect(await whoop.calls(for: .workouts).map(\.nextToken) == [nil, "workouts-25", "workouts-50", "workouts-50", "workouts-75"])
        #expect(await whoop.calls.allSatisfy { $0.start == Self.windowStart && $0.end == Self.now })
        #expect(try await storedWorkouts(store).count == 90)
        let done = try #require(await first.progress())
        #expect(!done.workoutsPending && done[.workouts].records == 90)
        #expect(done.requestsUsed == 5, "补拉的页（含 429）计入回填额度")

        // 拉完之后：不再拉，不重放。
        #expect(await service(whoop: whoop, store: store, now: { clock.now }).run(engine: engine) == .alreadyCompleted)
        #expect(await whoop.calls.count == 5)
        #expect(await engine.calls.isEmpty)
    }
}
