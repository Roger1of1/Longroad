import Foundation
import Ingestion
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 备份导入之后的整段重放（阶段 4 收口「备份覆盖面」，`ImportReplay`）：真实的内存库与真实的引擎（ModelEngine 在 macOS 上以 -O 编译，
/// 120 天约半秒）。引擎服务的装配与组合根 `AppEnvironment.apply` 同一份：种子、假日表、换设备时刻都在建服务时从 App Group 读一次。
@Suite("备份导入之后的整段重放", .serialized)
struct ImportReplayTests {
    static let now = Fixture.at(day: 0, hour: 9)
    static let lastCycle = CycleID("cycle-0")

    /// 120 天的周期、主睡眠与打分的 recovery（带确定性的起伏）：最后一次换设备（day −90）之后还有 90 夜，够 AR(1) 校准
    ///（≥ 30 个残差）跑起来，CUSUM 阈值才真的取决于种子。
    static func ingestHistory(into store: VitalsStore) async throws {
        let fetchedAt = Fixture.at(day: 0, hour: 8)
        for day in -119...0 {
            let wiggle = sin(Double(day) * 0.7)
            _ = try await store.ingest(cycle: Fixture.cycle(startDay: day), fetchedAt: fetchedAt)
            _ = try await store.ingest(sleep: Fixture.sleep(endDay: day), fetchedAt: fetchedAt)
            _ = try await store.ingest(recovery: RecoveryRecord(
                cycleID: CycleID("cycle-\(day)"), sleepID: SleepID("sleep-\(day)"), scoreState: .scored, userCalibrating: false,
                restingHeartRate: 52 + 2 * wiggle, hrvRMSSD: 60 - 6 * wiggle, spo2Percentage: 96 + 0.5 * wiggle,
                skinTempCelsius: 33.5 + 0.2 * wiggle, updatedAt: Fixture.at(day: day, hour: 7.5)
            ), fetchedAt: fetchedAt)
        }
    }

    /// 与组合根同一份装配（`AppEnvironment.apply`）：设置、种子、假日表、换设备时刻此刻从 App Group 读。
    static func engine(store: VitalsStore, defaults: SharedDefaults) -> EngineService {
        let settings = ProfileSettings.load(from: defaults.defaults)
        let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: settings.isRegularlyTrained, menstrualCycleLengthDays: nil)
        let seed = EngineSeed.loadOrCreate(defaults: defaults.defaults) { 1 }
        let holidays = HolidayRegion.calendar(settings: settings, locale: Locale(identifier: "en_US_POSIX"))
        let hardwareChanges = settings.whoopHardwareChanges
        return EngineService(
            store: store, profile: profile, seed: seed, now: { now },
            holidays: { holidays }, hardwareChanges: { hardwareChanges }
        )
    }

    static func snapshot(in store: VitalsStore) async throws -> EngineSnapshot? {
        guard let stored = try await store.loadEngineSnapshot() else { return nil }
        return try JSONDecoder().decode(EngineSnapshot.self, from: stored.data)
    }

    static func lastReplay(in store: VitalsStore) async throws -> EngineReplayEvent? {
        try await store.events(kind: EngineService.replayEventKind).last
            .map { try JSONDecoder().decode(EngineReplayEvent.self, from: $0.detail) }
    }

    @Test("重装再导入：写回种子与档案项、按新状态重建引擎、整段重放之后，引擎快照与源设备逐字节相同（写回之前不同）")
    func replayAfterRestoreMatchesTheSourceByteForByte() async throws {
        // 源设备：自己的种子与设置（训练者、JP 假日表、两次换设备），整段跑过。
        let source = try Fixture.makeStore()
        let sourceDefaults = makeDefaults()
        try AppStateBackupTests.Source.write(into: sourceDefaults)
        try await Self.ingestHistory(into: source)
        _ = try await Self.engine(store: source, defaults: sourceDefaults).run(upTo: Self.lastCycle, forceReplay: true)
        let expected = try #require(try await source.loadEngineSnapshot())
        let exported = try await source.exportEnvelope(appState: AppStateBackup.capture(from: sourceDefaults))
        let backup = try VitalsExport.decrypt(VitalsExport.encrypt(exported, passphrase: "pw", iterations: 1_000), passphrase: "pw")

        // 新装机：首次回填从 WHOOP 拉回了同一段历史，按自己的种子（42）与默认设置跑过引擎。
        let target = try Fixture.makeStore()
        let targetDefaults = makeDefaults()
        targetDefaults.defaults.set("42", forKey: EngineSeed.defaultsKey)
        try await Self.ingestHistory(into: target)
        _ = try await Self.engine(store: target, defaults: targetDefaults).run(upTo: Self.lastCycle, forceReplay: false)
        #expect(try await Self.snapshot(in: target)?.seed == 42)
        #expect(try await target.loadEngineSnapshot()?.data != expected.data)

        // 导入：表 → App Group 写回 → 按写回后的状态重建引擎服务 → 整段重放。
        _ = try await target.importEnvelope(backup)
        let restore = AppStateBackup.restore(try #require(backup.appState), into: targetDefaults)
        #expect(restore.requiresEngineRebuild)
        let outcome = try await ImportReplay.run(store: target, engine: Self.engine(store: target, defaults: targetDefaults))
        #expect(outcome == .replayed(Self.lastCycle))

        let replayed = try #require(try await target.loadEngineSnapshot())
        #expect(replayed.data == expected.data)
        let snapshot = try #require(try await Self.snapshot(in: target))
        #expect(snapshot.seed == AppStateBackupTests.Source.seed)
        // 逐字节相同不是因为什么都没算：AR(1) 校准跑过、换设备的两行都标上了。
        #expect(snapshot.calibration != nil)
        #expect(snapshot.hardwareChangeDays?.count == 2)
    }

    @Test("只有种子不同（档案、换设备日期、假日表都相同）：引擎服务比对快照种子（前置条件 iv′），ImportReplay 的整段重放理由记 seedChanged、从第 0 行、不续跑")
    func seedOnlyChangeIsReplayedByForce() async throws {
        let store = try Fixture.makeStore()
        let defaults = makeDefaults()
        AppStateBackupTests.Source.settings.save(to: defaults.defaults)
        defaults.defaults.set("42", forKey: EngineSeed.defaultsKey)
        try await Self.ingestHistory(into: store)
        _ = try await Self.engine(store: store, defaults: defaults).run(upTo: Self.lastCycle, forceReplay: false)
        let before = try #require(try await Self.snapshot(in: store))
        #expect(before.seed == 42)

        let seed = AppStateBackupTests.Source.seed
        let restore = AppStateBackup.restore(ExportEnvelope.AppState(engineSeed: String(seed)), into: defaults)
        #expect(restore.engineSeed == .restored)
        #expect(restore.requiresEngineRebuild)

        let outcome = try await ImportReplay.run(store: store, engine: Self.engine(store: store, defaults: defaults))
        #expect(outcome == .replayed(Self.lastCycle))
        let after = try #require(try await Self.snapshot(in: store))
        #expect(after.seed == seed)
        // 种子决定 CUSUM 阈值：两边都校准过，阈值不同（换回源设备的种子才与源设备的阈值一致，见上一条测试）。
        #expect(before.calibration != nil && after.calibration != nil)
        #expect(after.cusum.threshold != before.cusum.threshold)
        let replay = try #require(try await Self.lastReplay(in: store))
        #expect(replay.reason == .seedChanged)
        #expect(replay.from == 0)
        #expect(replay.resumedFromCheckpoint == nil)
    }

    @Test("没有引擎（档案缺失、HealthKit 未就绪）：删掉快照，之后第一次运行走 noSnapshot 全量重放、用那时 App Group 里的种子")
    func withoutEngineTheSnapshotIsDropped() async throws {
        let store = try Fixture.makeStore()
        let defaults = makeDefaults()
        defaults.defaults.set("42", forKey: EngineSeed.defaultsKey)
        try await Self.ingestHistory(into: store)
        _ = try await Self.engine(store: store, defaults: defaults).run(upTo: Self.lastCycle, forceReplay: false)
        #expect(try await store.loadEngineSnapshot() != nil)

        _ = AppStateBackup.restore(ExportEnvelope.AppState(engineSeed: "7"), into: defaults)
        #expect(try await ImportReplay.run(store: store, engine: nil) == .snapshotDropped)
        #expect(try await store.loadEngineSnapshot() == nil)

        // 引擎建好之后的第一次普通运行（非 forceReplay）：没有快照 → 全量重放，种子是写回的。
        _ = try await Self.engine(store: store, defaults: defaults).run(upTo: Self.lastCycle, forceReplay: false)
        #expect(try await Self.snapshot(in: store)?.seed == 7)
        #expect(try await Self.lastReplay(in: store)?.reason == .noSnapshot)
    }

    @Test("重放抛错、或库里没有周期：同样删掉快照（不给增量路径留旧种子的快照）；没有快照时删是空操作")
    func failedOrImpossibleReplayDropsTheSnapshot() async throws {
        let store = try Fixture.makeStore()
        try await store.saveEngineSnapshot(Data("{}".utf8), engineVersion: "old", at: Fixture.day0)
        _ = try await store.ingest(cycle: Fixture.cycle(startDay: 0), fetchedAt: Fixture.day0)
        #expect(try await ImportReplay.run(store: store, engine: FailingEngine()) == .snapshotDropped)
        #expect(try await store.loadEngineSnapshot() == nil)

        let empty = try Fixture.makeStore()
        #expect(try await ImportReplay.run(store: empty, engine: FailingEngine()) == .snapshotDropped)
        #expect(try await empty.loadEngineSnapshot() == nil)
    }
}

/// 一跑就抛错的引擎。
private struct FailingEngine: EngineRunning {
    struct Failure: Error {}

    func run(upTo cycleID: CycleID, forceReplay: Bool) async throws -> DailyEngineOutput? {
        throw Failure()
    }
}
