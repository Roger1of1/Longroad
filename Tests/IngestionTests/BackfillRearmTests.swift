import Foundation
import Storage
import Testing
import VitalsCore
@testable import Ingestion

/// 解锁补齐的重开回填（阶段 5 B 线，裁定 R-P5-B7；`BackfillService.rearm(lockedSince:)`）。
@Suite("回填：解锁补齐时重开", .serialized)
struct BackfillRearmTests {

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private func progress(_ store: VitalsStore) async throws -> BackfillProgress? {
        guard let row = try await store.loadState(featureKey: BackfillService.featureKey) else { return nil }
        return try JSONDecoder().decode(BackfillProgress.self, from: row.data)
    }

    @Test("没判定过、或还没完成：不动（它本来就会拉这段）")
    func unfinishedIsLeftAlone() async throws {
        let store = try makeStore()
        let now = EngineFixtures.date(day: 30, hour: 8)
        let backfill = BackfillService(whoop: FakeBackfillWhoop(.days(0..<30)), store: store, health: FakeBackfillHealth(), now: { now })
        #expect(await backfill.rearm(lockedSince: nil) == false)
        #expect(try await progress(store) == nil)

        let stuck = FakeBackfillWhoop(.days(0..<30))
        await stuck.setStandingError(.transient)
        let paused = BackfillService(whoop: stuck, store: store, health: FakeBackfillHealth(), now: { now })
        _ = await paused.run(engine: FakeEngine())
        let before = try await progress(store)
        #expect(before?.isFinished == false)
        #expect(await paused.rearm(lockedSince: nil) == false)
        #expect(try await progress(store) == before)
    }

    @Test("已完成：重开，窗口回到锁定开始那个周期 − 48 h，带上修订版本号；跑完照常完成、历史没变不重放")
    func finishedIsRearmed() async throws {
        let store = try makeStore()
        let clock = GapClock(EngineFixtures.date(day: 20, hour: 8))
        let whoop = FakeBackfillWhoop(.days(0..<20))
        let backfill = BackfillService(whoop: whoop, store: store, health: FakeBackfillHealth(), now: { clock.now })
        guard case .completed = await backfill.run(engine: FakeEngine()) else {
            Issue.record("首次回填应完成")
            return
        }
        var finished = try #require(try await progress(store))
        finished.dailyWindowRevision = BackfillPlanner.dailyWindowRevision
        finished.restingHeartRateRevision = BackfillPlanner.restingHeartRateRevision
        try await store.saveState(
            featureKey: BackfillService.featureKey, payload: try JSONEncoder().encode(finished),
            engineVersion: BackfillService.progressVersion, at: .distantPast
        )

        // 锁定从第 12 天中午起，第 40 天解锁。
        let lockedSince = EngineFixtures.date(day: 12, hour: 12)
        clock.set(EngineFixtures.date(day: 40, hour: 8))
        #expect(await backfill.rearm(lockedSince: lockedSince))
        let rearmed = try #require(try await progress(store))
        let lockCycleStart = EngineFixtures.cycle(day: 11).start
        #expect(rearmed.phase == .whoop)
        #expect(rearmed.catchUpFloor == lockCycleStart.addingTimeInterval(-BackfillPlanner.catchUpLookback))
        #expect(rearmed.windowStart == BackfillPlanner.window(endingAt: clock.now).lowerBound, "缺口在 90 天内：近 90 天已盖住")
        #expect(rearmed.windowEnd == clock.now)
        #expect(rearmed.dailyWindowRevision == BackfillPlanner.dailyWindowRevision)
        #expect(rearmed.restingHeartRateRevision == BackfillPlanner.restingHeartRateRevision)
        #expect(await backfill.blocksCatchUp(), "重开之后到完成之前挡住追赶")

        guard case .completed(let event) = await backfill.run(engine: FakeEngine()) else {
            Issue.record("重开的回填应完成")
            return
        }
        #expect(event.historyChanged == false, "数据源里没有新东西：落库都是 unchanged")
        #expect(await backfill.blocksCatchUp() == false)
    }

    @Test("缺口接近 90 天：窗口往前扩到锁定开始那个周期 − 48 h；超过 93 天按 93 天截")
    func windowExtendsBeyondNinetyDays() {
        let now = EngineFixtures.date(day: 100, hour: 8)
        let standard = BackfillPlanner.window(endingAt: now).lowerBound
        let floor = now.addingTimeInterval(-92 * 86_400)
        #expect(BackfillPlanner.catchUpWindowStart(floor: floor, now: now) == floor)
        #expect(BackfillPlanner.catchUpWindowStart(floor: now.addingTimeInterval(-200 * 86_400), now: now) == now.addingTimeInterval(-93 * 86_400))
        #expect(BackfillPlanner.catchUpWindowStart(floor: now.addingTimeInterval(-10 * 86_400), now: now) == standard)
        #expect(BackfillPlanner.catchUpWindowStart(floor: nil, now: now) == standard)
    }

    @Test("第一页之前窗口重新对齐时保留补齐的起点下限（首次回填照旧对齐到近 90 天）")
    func realignmentKeepsFloor() async throws {
        let store = try makeStore()
        let clock = GapClock(EngineFixtures.date(day: 95, hour: 8))
        let whoop = FakeBackfillWhoop(.days(0..<95))
        let backfill = BackfillService(whoop: whoop, store: store, health: FakeBackfillHealth(), now: { clock.now })
        _ = await backfill.run(engine: FakeEngine())
        #expect(try await progress(store)?.isFinished == true)

        // 首次回填只拉了近 90 天（第 5 天起的周期）；锁定从第 6 天中午起 → 缺口起点是第 5 天的周期，比近 90 天更早。
        let lockedSince = EngineFixtures.date(day: 6, hour: 12)
        #expect(await backfill.rearm(lockedSince: lockedSince))
        await whoop.setStandingError(.notConnected)
        clock.set(EngineFixtures.date(day: 95, hour: 9))
        _ = await backfill.run(engine: FakeEngine())
        let realigned = try #require(try await progress(store))
        #expect(realigned.windowEnd == clock.now)
        #expect(
            realigned.windowStart == EngineFixtures.cycle(day: 5).start.addingTimeInterval(-BackfillPlanner.catchUpLookback),
            "对齐到这次运行，但不退回近 90 天"
        )
        #expect(realigned.windowStart < BackfillPlanner.window(endingAt: clock.now).lowerBound)
    }
}
