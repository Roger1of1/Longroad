import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 阶段 4 收口，裁定 R4-C-1：居住地假日表变了（设置页改地区、发版更新 `Holidays.json`）→ 下一次运行全量重放一次，与换设备日期同口径；
/// 表没变 → 照常增量。串行：SwiftData 内存容器并发创建会段错误（阶段 1 Task 8 的结论）。
@Suite("引擎服务：假日表变化触发全量重放（R4-C-1）", .serialized)
struct EngineServiceHolidayReplayTests {

    private let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private func ingest(_ set: EngineFixtures.DaySet, into store: VitalsStore) async throws {
        let fetchedAt = EngineFixtures.date(day: 400)
        for cycle in set.cycles { _ = try await store.ingest(cycle: cycle, fetchedAt: fetchedAt) }
        for sleep in set.sleeps { _ = try await store.ingest(sleep: sleep, fetchedAt: fetchedAt) }
        for recovery in set.recoveries.values.sorted(by: { $0.cycleID.rawValue < $1.cycleID.rawValue }) {
            _ = try await store.ingest(recovery: recovery, fetchedAt: fetchedAt)
        }
    }

    private func service(store: VitalsStore, engine: any EngineDriving, holidays: HolidayCalendar) -> EngineService {
        EngineService(store: store, profile: profile, seed: 1, now: { now }, engine: engine, holidays: { holidays })
    }

    private func replayEvents(in store: VitalsStore) async throws -> [EngineReplayEvent] {
        try await store.events(kind: EngineService.replayEventKind)
            .map { try JSONDecoder().decode(EngineReplayEvent.self, from: $0.detail) }
    }

    private func savedSnapshot(in store: VitalsStore) async throws -> EngineSnapshot {
        let saved = try #require(try await store.loadEngineSnapshot())
        return try JSONDecoder().decode(EngineSnapshot.self, from: saved.data)
    }

    // MARK: - 身份

    @Test("假日表身份：区域、覆盖年份、休息日、调休日任一变了就不同；出处不算；摘要的字节布局钉住（Python hashlib 独立算出）")
    func identityCoversRowRelevantContent() {
        let base = HolidayCalendar(region: "CN", coveredYears: [2026], restDays: ["2026-10-01"], makeUpWorkdays: [], sources: [])
        let identity = HolidayTableIdentity(base)
        #expect(identity.region == "CN" && identity.coveredYears == [2026])
        #expect(identity.contentDigest == "ecafa98a239d3172022140447d75de0f6fa553ebe9f210024ba75a8c8a166582")
        #expect(HolidayTableIdentity(.weekdayOnly).contentDigest == "baca5731e1b1b0f4d1f418b08ec55d3585274e21c01d290e9048ecafe1860d54")

        let cited = HolidayCalendar(
            region: "CN", coveredYears: [2026], restDays: ["2026-10-01"], makeUpWorkdays: [],
            sources: [HolidaySource(title: "国务院办公厅通知", url: "https://example.invalid", retrievedOn: "2026-09-24")]
        )
        #expect(HolidayTableIdentity(cited) == identity, "改出处不重放")

        let variants = [
            HolidayCalendar(region: "JP", coveredYears: [2026], restDays: ["2026-10-01"], makeUpWorkdays: [], sources: []),
            HolidayCalendar(region: "CN", coveredYears: [2026, 2027], restDays: ["2026-10-01"], makeUpWorkdays: [], sources: []),
            HolidayCalendar(region: "CN", coveredYears: [2026], restDays: ["2026-10-01", "2026-10-02"], makeUpWorkdays: [], sources: []),
            // 同一个日期从休息日挪到调休上班日：集合各自计数，不会哈希成同一串。
            HolidayCalendar(region: "CN", coveredYears: [2026], restDays: [], makeUpWorkdays: ["2026-10-01"], sources: []),
        ]
        for variant in variants {
            #expect(HolidayTableIdentity(variant) != identity, "\(variant.region) \(variant.coveredYears)")
        }
        #expect(
            HolidayTableIdentity(variants[3]).contentDigest == "835c8790467183882964415991ded9e92a2d05b277e94aab78ab4284ef1e7f80"
        )
    }

    // MARK: - 重放判定

    @Test("改区域 → 下一次运行全量重放一次（理由 holidayTableChanged，即使给了 earliestChange 也不从检查点续跑），行用上新表、整组检查点换成新表的；区域不变 → 增量")
    func regionChangeReplaysOnce() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(20), into: store)
        let engine = FakeEngineDriver(capturesCheckpoints: true)
        let resident = service(store: store, engine: engine, holidays: HolidayFixtures.autumn)

        _ = try await resident.run(upTo: HolidayFixtures.id(15), forceReplay: false)
        // 区域不变：增量推进一天。
        _ = try await resident.run(upTo: HolidayFixtures.id(16), forceReplay: false)
        #expect(engine.calls == [.replay(rows: 16), .advance(at: 16)])
        #expect(engine.lastRows.first { $0.cycleID == HolidayFixtures.id(8) }?.isWorkday == false, "第 8 天（2026-09-09）是夹具表里的假日")

        // 设置页改了居住地：组合根按新设置重建引擎服务，换成新表。这次触发里有一条近期的变化（平常会从检查点续跑）。
        let moved = service(store: store, engine: engine, holidays: .weekdayOnly)
        _ = try await moved.run(upTo: HolidayFixtures.id(17), forceReplay: true, earliestChange: EngineFixtures.date(day: 17))
        #expect(engine.calls == [.replay(rows: 16), .advance(at: 16), .replay(rows: 18)])
        let replay = try #require(try await replayEvents(in: store).last)
        #expect(replay.reason == .holidayTableChanged)
        #expect(replay.previousLastDayIndex == 16)
        #expect(replay.from == 0 && replay.resumedFromCheckpoint == nil)
        let rows = engine.lastRows
        #expect(rows.first { $0.cycleID == HolidayFixtures.id(8) }?.isWorkday == true, "已处理过的行也换成新表（只判星期：周三是工作日）")
        #expect(!(rows.first { $0.cycleID == HolidayFixtures.id(7) }?.labels.contains(.weekend) ?? true), "假期前夜的 WEEKEND 撤掉")

        // 库里的检查点全是按新表的行记的：摘要与当前的行逐一对得上。
        let checkpoints = try await store.loadStates(featureKeyPrefix: EngineCheckpointPolicy.featureKeyPrefix)
        #expect(!checkpoints.isEmpty)
        let digests = FeatureRowDigest.prefixDigests(
            of: rows, at: Set(checkpoints.compactMap { EngineCheckpointPolicy.dayIndex(featureKey: $0.featureKey) })
        )
        for row in checkpoints {
            let checkpoint = try JSONDecoder().decode(EngineCheckpoint.self, from: row.data)
            #expect(checkpoint.rowsDigest == digests[checkpoint.snapshot.lastDayIndex], "\(row.featureKey)")
        }

        // 新表下区域不变：回到增量；再换回原来的表 → 再重放一次。
        _ = try await moved.run(upTo: HolidayFixtures.id(18), forceReplay: false)
        #expect(engine.calls.last == .advance(at: 18))
        _ = try await resident.run(upTo: HolidayFixtures.id(19), forceReplay: false)
        #expect(engine.calls.last == .replay(rows: 20))
        #expect(try await replayEvents(in: store).map(\.reason) == [.noSnapshot, .holidayTableChanged, .holidayTableChanged])
    }

    @Test("同一区域的表内容更新（发版补上次年）也重放一次；只改出处不重放")
    func tableUpdateReplaysOnce() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(12), into: store)
        let engine = FakeEngineDriver()
        let shipped = HolidayCalendar(region: "CN", coveredYears: [2026], restDays: ["2026-10-01"], makeUpWorkdays: [], sources: [])
        _ = try await service(store: store, engine: engine, holidays: shipped).run(upTo: HolidayFixtures.id(9), forceReplay: false)

        let recited = HolidayCalendar(
            region: "CN", coveredYears: [2026], restDays: ["2026-10-01"], makeUpWorkdays: [],
            sources: [HolidaySource(title: "新链接", url: "https://example.invalid/2026", retrievedOn: "2026-11-02")]
        )
        _ = try await service(store: store, engine: engine, holidays: recited).run(upTo: HolidayFixtures.id(10), forceReplay: false)
        #expect(engine.calls == [.replay(rows: 10), .advance(at: 10)])

        let renewed = HolidayCalendar(
            region: "CN", coveredYears: [2026, 2027], restDays: ["2026-10-01", "2027-01-01"], makeUpWorkdays: [], sources: []
        )
        _ = try await service(store: store, engine: engine, holidays: renewed).run(upTo: HolidayFixtures.id(11), forceReplay: false)
        #expect(engine.calls == [.replay(rows: 10), .advance(at: 10), .replay(rows: 12)])
        #expect(try await replayEvents(in: store).last?.reason == .holidayTableChanged)
    }

    @Test("这一版之前的库（有快照、没有假日表记录）：按表变了全量重放一次、记下，之后照常增量；记录解不开同样")
    func missingOrUndecodableRecordReplaysOnce() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(10), into: store)
        let engine = FakeEngineDriver()
        let service = service(store: store, engine: engine, holidays: HolidayFixtures.autumn)
        _ = try await service.run(upTo: HolidayFixtures.id(6), forceReplay: false)
        #expect(try await store.loadState(featureKey: EngineService.holidayTableFeatureKey) != nil)

        #expect(try await store.deleteState(featureKey: EngineService.holidayTableFeatureKey) == 1)
        _ = try await service.run(upTo: HolidayFixtures.id(7), forceReplay: false)
        _ = try await service.run(upTo: HolidayFixtures.id(8), forceReplay: false)
        #expect(engine.calls == [.replay(rows: 7), .replay(rows: 8), .advance(at: 8)])

        try await store.saveState(
            featureKey: EngineService.holidayTableFeatureKey, payload: Data("坏".utf8),
            engineVersion: EngineService.holidayTableLayoutVersion, at: .distantPast
        )
        _ = try await service.run(upTo: HolidayFixtures.id(9), forceReplay: false)
        #expect(engine.calls.last == .replay(rows: 10))
        #expect(try await replayEvents(in: store).map(\.reason) == [.noSnapshot, .holidayTableChanged, .holidayTableChanged])
        // The identity row is not cycle state: the run rewrites it, stamped Date.distantPast.
        let identity = try await store.loadStates(featureKeyPrefix: EngineService.holidayTableFeatureKey)
        #expect(identity.map { $0.updatedAt } == [Date.distantPast])
        #expect(identity.first?.data != Data("坏".utf8))
    }

    @Test("真实引擎：改区域后的那次运行，快照与新库按新表一次全量重放逐位相同（增量只推进新行会留下按旧表算的状态）")
    func replayMatchesFreshStoreWithNewTable() async throws {
        let engine = EngineRunnerDriver(calibrationSimulations: 200)
        let days = EngineFixtures.consecutiveDays(45)

        let store = try makeStore()
        try await ingest(days, into: store)
        _ = try await service(store: store, engine: engine, holidays: HolidayFixtures.autumn)
            .run(upTo: HolidayFixtures.id(40), forceReplay: false)
        _ = try await service(store: store, engine: engine, holidays: .weekdayOnly)
            .run(upTo: HolidayFixtures.id(44), forceReplay: false)

        let fresh = try makeStore()
        try await ingest(days, into: fresh)
        _ = try await service(store: fresh, engine: engine, holidays: .weekdayOnly)
            .run(upTo: HolidayFixtures.id(44), forceReplay: false)

        #expect(try await savedSnapshot(in: store) == (try await savedSnapshot(in: fresh)))
        #expect(try await replayEvents(in: store).map(\.reason) == [.noSnapshot, .holidayTableChanged])
    }
}
