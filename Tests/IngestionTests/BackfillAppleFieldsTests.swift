import Foundation
import HealthKitSource
import Storage
import Testing
import VitalsCore
@testable import Ingestion

/// 阶段 7 Task 4：回填的「补充字段重读」（`BackfillPlanner.appleFieldsRevision`，裁定 R-P7-G5）——已装机的库把全部日聚合按原窗口
/// 重读一次、只写五个补充字段；不发 WHOOP 请求、不重放、不要求重结算；锁屏打断后从断点接着读。
/// 合成历史同 `BackfillServiceTests`：100 天、窗内 89 条已闭合周期的日聚合。
@Suite("回填：补充字段重读", .serialized)
struct BackfillAppleFieldsTests {

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private func service(whoop: FakeBackfillWhoop, store: VitalsStore, health: FakeBackfillHealth) -> BackfillService {
        BackfillService(whoop: whoop, store: store, health: health, now: { BackfillServiceTests.now })
    }

    /// 回填完成之后、这一版之前就做完的修订（白天窗、来源分类、日间 RHR）记成已做：只留补充字段重读这一项。
    private func markEarlierRevisionsDone(_ store: VitalsStore) async throws {
        let stored = try #require(try await store.loadState(featureKey: BackfillService.featureKey))
        var progress = try JSONDecoder().decode(BackfillProgress.self, from: stored.data)
        progress.dailyWindowRevision = BackfillPlanner.dailyWindowRevision
        progress.appleSourceRevision = BackfillPlanner.appleSourceRevision
        progress.restingHeartRateRevision = BackfillPlanner.restingHeartRateRevision
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try await store.saveState(
            featureKey: BackfillService.featureKey, payload: encoder.encode(progress), engineVersion: stored.engineVersion, at: .distantPast
        )
    }

    private func dailies(_ store: VitalsStore) async throws -> [CycleID: AppleDailyRecord] {
        Dictionary(
            try await store.appleDailies(from: .distantPast, to: .distantFuture).map { ($0.cycleID, $0) },
            uniquingKeysWith: { first, _ in first }
        )
    }

    /// 这一版之前装机并回填完的库：日聚合全没有补充字段，更早的修订都做过。
    private func completedLegacyLibrary() async throws -> (VitalsStore, FakeBackfillWhoop, FakeBackfillHealth, FakeEngine, BackfillService) {
        let store = try makeStore()
        let whoop = FakeBackfillWhoop(.days(0..<100))
        let health = FakeBackfillHealth()
        let engine = FakeEngine()
        let service = service(whoop: whoop, store: store, health: health)
        guard case .completed = await service.run(engine: engine) else {
            Issue.record("应完成")
            return (store, whoop, health, engine, service)
        }
        try await markEarlierRevisionsDone(store)
        #expect(try await dailies(store).values.allSatisfy { $0.walkingHeartRateAverage == nil })
        return (store, whoop, health, engine, service)
    }

    @Test("回填：appleFieldsRevision 只写新字段、不改旧字段、不发 WHOOP 请求；只补了不进引擎的字段（推动次数）时不重放、不要求重结算；记下版本后不再读")
    func rereadWritesOnlySupplementaryFields() async throws {
        let (store, whoop, health, engine, service) = try await completedLegacyLibrary()
        let before = try await dailies(store)
        // 升级：读得到补充字段；同时手表晚同步让步速也变了——这一项不该把它写进去（原有的量归日常路径与别的修订）。
        await health.setPushCount(900)
        await health.setWalkingSpeed(1.45)
        await health.setFetchStamp(BackfillServiceTests.now)
        let whoopBefore = await whoop.calls.count
        let queriedBefore = await health.calls.count

        #expect(await service.run(engine: engine) == .alreadyCompleted, "补充字段不进引擎：不报「修订了日聚合」、不要求重结算")

        let reread = Array(await health.calls.dropFirst(queriedBefore))
        #expect(reread.count == 89 && Set(reread).count == 89, "全部日聚合各读一次")
        #expect(await whoop.calls.count == whoopBefore, "不发 WHOOP 请求")
        #expect(await engine.calls.count == 1, "只有回填那一次全量重放，补充字段重读不重放")
        let after = try await dailies(store)
        #expect(after.values.allSatisfy { $0.pushCount == 900 })
        for (cycleID, old) in before {
            let new = try #require(after[cycleID])
            #expect(new.walkingSpeed == old.walkingSpeed && new.steps == old.steps && new.restingHeartRate == old.restingHeartRate)
            #expect(new.windowStart == old.windowStart && new.windowEnd == old.windowEnd, "按原窗口")
        }
        let progress = try #require(await service.progress())
        #expect(progress.appleFieldsRevision == BackfillPlanner.appleFieldsRevision)
        #expect(progress.appleFieldsRevised == 89)
        #expect(progress.appleFieldsCursor == nil)
        #expect(progress.dailyWindowReplayPending == nil)

        #expect(await service.run(engine: engine) == .alreadyCompleted)
        #expect(await health.calls.count == queriedBefore + 89, "只做一次")
    }

    @Test("回填：补充字段重读读到一半锁屏——已读到的落库、断点记在从头连续读完的最后一条、不写版本；解锁后从断点之后接着读，不从头再来")
    func rereadResumesFromCursorAfterLock() async throws {
        let (store, _, health, engine, service) = try await completedLegacyLibrary()
        await health.setPushCount(900)
        await health.setFetchStamp(BackfillServiceTests.now)
        let targets = BackfillPlanner.appleFieldsTargets(
            dailies: try await store.appleDailies(from: .distantPast, to: .distantFuture), after: nil
        )
        #expect(targets.count == 89)
        await health.setLockedCycles([targets[10].cycleID])
        let queriedBefore = await health.calls.count

        #expect(await service.run(engine: engine) == .alreadyCompleted)
        let paused = try #require(await service.progress())
        #expect(paused.appleFieldsRevision == nil)
        #expect(paused.appleFieldsCursor == BackfillDailyCursor(windowStart: targets[9].window.lowerBound, cycleID: targets[9].cycleID))
        #expect(paused.dailyWindowReplayPending == nil, "补充字段不要求重放")
        let written = try await dailies(store)
        #expect(targets.prefix(10).allSatisfy { written[$0.cycleID]?.pushCount == 900 })
        #expect(written[targets[10].cycleID]?.pushCount == nil)
        #expect(await health.calls.count - queriedBefore < 20, "锁屏之后不再发新的查询")

        await health.setLockedCycles([])
        let queriedMid = await health.calls.count
        #expect(await service.run(engine: engine) == .alreadyCompleted)
        let secondPass = Array(await health.calls.dropFirst(queriedMid))
        #expect(Set(secondPass) == Set(targets.dropFirst(10).map(\.cycleID)), "只读断点之后的")
        #expect(secondPass.count == 79)
        #expect(try await dailies(store).values.allSatisfy { $0.pushCount == 900 })
        #expect(await engine.calls.count == 1)
        let done = try #require(await service.progress())
        #expect(done.appleFieldsRevision == BackfillPlanner.appleFieldsRevision)
        #expect(done.appleFieldsCursor == nil)
    }

    @Test("同一趟来源分类重读从头整条重读了全部日聚合（读到的已带补充字段）：补充字段重读直接记版本、不读第二遍；解锁补齐重开的回填带着版本")
    func sourceRereadFromScratchCoversSupplementaryFields() async throws {
        let store = try makeStore()
        let health = FakeBackfillHealth()
        let engine = FakeEngine()
        let service = service(whoop: FakeBackfillWhoop(.days(0..<100)), store: store, health: health)
        guard case .completed = await service.run(engine: engine) else {
            Issue.record("应完成")
            return
        }
        await health.setWalkingHeartRateAverage(101)
        await health.setFetchStamp(BackfillServiceTests.now)
        let queriedBefore = await health.calls.count

        _ = await service.run(engine: engine)

        #expect(await health.calls.count == queriedBefore + 89, "来源分类重读读一遍，补充字段重读不再读")
        #expect(try await dailies(store).values.allSatisfy { $0.walkingHeartRateAverage == 101 })
        let progress = try #require(await service.progress())
        #expect(progress.appleSourceRevision == BackfillPlanner.appleSourceRevision)
        #expect(progress.appleFieldsRevision == BackfillPlanner.appleFieldsRevision)
        #expect(progress.appleFieldsRevised == nil)

        #expect(await service.rearm(lockedSince: EngineFixtures.date(day: 95)))
        #expect(await service.progress()?.appleFieldsRevision == BackfillPlanner.appleFieldsRevision)
    }

    @Test("补充字段重读的目标与来源分类重读同一批：库里全部窗口合法的日聚合（不限回填窗）、各自的窗口、按（窗起点, 周期号）升序、断点之后")
    func targetsMatchTheSourceReread() {
        let dailies = [EngineFixtures.appleDaily(day: 3), EngineFixtures.appleDaily(day: 1), EngineFixtures.appleDaily(day: 2)]
        let all = BackfillPlanner.appleFieldsTargets(dailies: dailies, after: nil)
        #expect(all.map(\.cycleID) == [CycleID("2"), CycleID("3"), CycleID("4")])
        #expect(all.map(\.window) == [1, 2, 3].map { EngineFixtures.date(day: $0 + 1, hour: 7)..<EngineFixtures.date(day: $0 + 1, hour: 23) })
        let cursor = BackfillDailyCursor(windowStart: all[0].window.lowerBound, cycleID: all[0].cycleID)
        #expect(BackfillPlanner.appleFieldsTargets(dailies: dailies, after: cursor).map(\.cycleID) == [CycleID("3"), CycleID("4")])
        #expect(BackfillPlanner.appleFieldsRevision == 4, "阶段 7 Task 18：加了锻炼气温，三项进了引擎行；车道 I T33b：加了白天负荷；2026-10-08：白天 RMSSD")
    }

    @Test("回填：重读到进引擎行的补充字段（步行平均心率，阶段 7 Task 18）→ 记「待重放」并全量重放一次；原有的量照旧不动")
    func rereadOfEngineFieldsReplays() async throws {
        let (store, _, health, engine, service) = try await completedLegacyLibrary()
        let before = try await dailies(store)
        await health.setWalkingHeartRateAverage(101)
        await health.setWalkingSpeed(1.45)
        await health.setFetchStamp(BackfillServiceTests.now)

        _ = await service.run(engine: engine)

        #expect(await engine.calls.count == 2, "回填那一次 + 引擎行变了的这一次")
        let after = try await dailies(store)
        #expect(after.values.allSatisfy { $0.walkingHeartRateAverage == 101 })
        for (cycleID, old) in before {
            #expect(after[cycleID]?.walkingSpeed == old.walkingSpeed, "原有的量不动")
        }
        let progress = try #require(await service.progress())
        #expect(progress.appleFieldsRevision == BackfillPlanner.appleFieldsRevision)
        #expect(progress.dailyWindowReplayPending == nil, "重放做完就清掉")
    }
}
