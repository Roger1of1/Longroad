import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 全量重放时把固定的改标写进快照的假引擎（`currentRelabels()` 的来源）。
private struct RelabelingEngineDriver: EngineDriving {
    let relabels: [Int: ContextLabel]

    func replay(
        rows: [FeatureRow], profile: UserProfile, seed: UInt64, anchor: MenstrualAnchor?
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        var snapshot = EngineSnapshot.initial(profile: profile, seed: seed, anchor: anchor)
        snapshot.lastDayIndex = rows.count - 1
        snapshot.lastCycleID = rows.last?.cycleID
        snapshot.relabels = relabels
        let outputs = rows.enumerated().map { EngineFixtures.output(cycleID: $0.element.cycleID, dayIndex: $0.offset) }
        return (snapshot, outputs)
    }

    func advance(_ snapshot: inout EngineSnapshot, rows: [FeatureRow], at t: Int) -> DailyEngineOutput {
        snapshot.lastDayIndex = t
        snapshot.lastCycleID = rows[t].cycleID
        snapshot.relabels = relabels
        return EngineFixtures.output(cycleID: rows[t].cycleID, dayIndex: t)
    }
}

/// `EngineService.currentRelabels()`（阶段 4 Task 12）：推送层据它发现已推送的夜后来被 R3 改标 TRANSIENT_IMMUNE（规格 7.1）。
/// 本实例跑过就给那次快照的改标；进程重启后、下一次运行之前回退读库里的快照（与 `latestCrossSourceStatus()` 同一取舍）。
@Suite("引擎服务：当前改标", .serialized)
struct EngineServiceRelabelTests {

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

    @Test("没有快照：空；跑过：本次快照的改标；新实例：回退读库里的快照")
    func relabelsFromRunThenFromStoredSnapshot() async throws {
        let store = try await makeStore(days: 10)
        let empty = EngineService(store: store, profile: profile, seed: seed, now: { now }, engine: FakeEngineDriver())
        #expect(await empty.currentRelabels().isEmpty)

        let relabels: [Int: ContextLabel] = [6: .transientImmune, 7: .transientImmune, 3: .exogenous]
        let service = EngineService(
            store: store, profile: profile, seed: seed, now: { now }, engine: RelabelingEngineDriver(relabels: relabels)
        )
        _ = try await service.run(upTo: CycleID("10"), forceReplay: false)
        #expect(await service.currentRelabels() == relabels)

        // 进程重启：内存里什么都没有，读库里的 `_snapshot`。
        let relaunched = EngineService(store: store, profile: profile, seed: seed, now: { now }, engine: FakeEngineDriver())
        #expect(await relaunched.currentRelabels() == relabels)
    }

    @Test("库里的快照解不开：按没有改标（空），不抛")
    func undecodableSnapshotGivesEmpty() async throws {
        let store = try await makeStore(days: 3)
        try await store.saveEngineSnapshot(Data("not json".utf8), engineVersion: ModelEngine.version, at: now)
        let service = EngineService(store: store, profile: profile, seed: seed, now: { now }, engine: FakeEngineDriver())
        #expect(await service.currentRelabels().isEmpty)
    }
}
