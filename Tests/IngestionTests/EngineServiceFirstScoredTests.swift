import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 把固定的首个打分日写进快照的假引擎（`firstScoredDayIndex()` 的来源）。
private struct FirstScoredEngineDriver: EngineDriving {
    let firstScoredDay: Int?

    func replay(
        rows: [FeatureRow], profile: UserProfile, seed: UInt64, anchor: MenstrualAnchor?
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        var snapshot = EngineSnapshot.initial(profile: profile, seed: seed, anchor: anchor)
        snapshot.lastDayIndex = rows.count - 1
        snapshot.lastCycleID = rows.last?.cycleID
        snapshot.firstScoredDay = firstScoredDay
        let outputs = rows.enumerated().map { EngineFixtures.output(cycleID: $0.element.cycleID, dayIndex: $0.offset) }
        return (snapshot, outputs)
    }

    func advance(_ snapshot: inout EngineSnapshot, rows: [FeatureRow], at t: Int) -> DailyEngineOutput {
        snapshot.lastDayIndex = t
        snapshot.lastCycleID = rows[t].cycleID
        snapshot.firstScoredDay = firstScoredDay
        return EngineFixtures.output(cycleID: rows[t].cycleID, dayIndex: t)
    }
}

/// `EngineService.firstScoredDayIndex()`（阶段 4b Task 16）：动作引擎的冷启动钟与校准起点，与 `ActiveLayers` 同一个快照字段。
/// 本实例跑过就给那次快照的；进程重启后、下一次运行之前回退读库里的快照（与 `currentRelabels()` 同一取舍）。只读，不改数值。
@Suite("引擎服务：首个打分日", .serialized)
struct EngineServiceFirstScoredTests {

    private let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_924
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeStore(days: Int) async throws -> VitalsStore {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let set = EngineFixtures.consecutiveDays(days)
        let fetchedAt = EngineFixtures.date(day: 400)
        for cycle in set.cycles { _ = try await store.ingest(cycle: cycle, fetchedAt: fetchedAt) }
        for sleep in set.sleeps { _ = try await store.ingest(sleep: sleep, fetchedAt: fetchedAt) }
        for recovery in set.recoveries.values.sorted(by: { $0.cycleID.rawValue < $1.cycleID.rawValue }) {
            _ = try await store.ingest(recovery: recovery, fetchedAt: fetchedAt)
        }
        return store
    }

    @Test("firstScoredDayIndex：与快照同源；新实例未跑时读库回退")
    func firstScoredDayFromRunThenFromStoredSnapshot() async throws {
        let store = try await makeStore(days: 10)
        let empty = EngineService(store: store, profile: profile, seed: seed, now: { now }, engine: FakeEngineDriver())
        #expect(await empty.firstScoredDayIndex() == nil, "库里没有快照")

        let service = EngineService(
            store: store, profile: profile, seed: seed, now: { now }, engine: FirstScoredEngineDriver(firstScoredDay: 3)
        )
        _ = try await service.run(upTo: CycleID("10"), forceReplay: false)
        #expect(await service.firstScoredDayIndex() == 3)
        // 与库里存下的快照同源。
        let row = try #require(try await store.loadEngineSnapshot())
        #expect(try JSONDecoder().decode(EngineSnapshot.self, from: row.data).firstScoredDay == 3)

        // 进程重启：内存里什么都没有，读库里的 `_snapshot`。
        let relaunched = EngineService(store: store, profile: profile, seed: seed, now: { now }, engine: FakeEngineDriver())
        #expect(await relaunched.firstScoredDayIndex() == 3)

        // 本实例跑过、快照里没有打分日（重新冷启动）：给 nil，不回退读库里更早的值。
        let reset = EngineService(
            store: store, profile: profile, seed: seed, now: { now }, engine: FirstScoredEngineDriver(firstScoredDay: nil)
        )
        _ = try await reset.run(upTo: CycleID("10"), forceReplay: true)
        #expect(await reset.firstScoredDayIndex() == nil)
    }

    @Test("库里的快照解不开：按没有（nil），不抛")
    func undecodableSnapshotGivesNil() async throws {
        let store = try await makeStore(days: 3)
        try await store.saveEngineSnapshot(Data("not json".utf8), engineVersion: ModelEngine.version, at: now)
        let service = EngineService(store: store, profile: profile, seed: seed, now: { now }, engine: FakeEngineDriver())
        #expect(await service.firstScoredDayIndex() == nil)
    }
}
