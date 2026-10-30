import Foundation
import ModelEngine
import SwiftData
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 审查第三步 S1 第 1 条：检查点的记下、选择、核对与失效。编排规则用记录调用的假引擎（`FakeEngineDriver(capturesCheckpoints: true)`），
/// 数值等价由 `EngineResumePropertyTests` 用真实引擎验证。
///
/// 夹具：`EngineFixtures.consecutiveDays(10)`，第 d 天的周期 "\(d+1)" 在第 d 天 23:00 开启、下标 d。首跑到周期 "10"（下标 9），
/// 全量重放记下保留集 {0, 5, 6, 7, 8}（`EngineCheckpointPolicy.replayCaptureIndices(target: 9)`：密集段 5…8 + 稀疏段的 0）。
@Suite("引擎检查点", .serialized)
struct EngineCheckpointTests {

    private let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_918
    /// 每次运行取一次时钟、每次往后走一秒：事件按 recordedAt 排得出先后，`.last` 就是最近一次运行的摘要。
    private let clock = SteppingClock(Date(timeIntervalSince1970: 1_800_000_000))

    private func makeStore() throws -> (VitalsStore, ModelContainer) {
        let container = try VitalsSchema.container(inMemory: true)
        return (VitalsStore(modelContainer: container), container)
    }

    private func ingest(_ set: EngineFixtures.DaySet, into store: VitalsStore) async throws {
        let fetchedAt = EngineFixtures.date(day: 400)
        for cycle in set.cycles { _ = try await store.ingest(cycle: cycle, fetchedAt: fetchedAt) }
        for sleep in set.sleeps { _ = try await store.ingest(sleep: sleep, fetchedAt: fetchedAt) }
        for recovery in set.recoveries.values.sorted(by: { $0.cycleID.rawValue < $1.cycleID.rawValue }) {
            _ = try await store.ingest(recovery: recovery, fetchedAt: fetchedAt)
        }
    }

    private func makeService(
        store: VitalsStore, engine: any EngineDriving, profile: UserProfile? = nil,
        anchorProvider: EngineService.AnchorProvider? = nil
    ) -> EngineService {
        let clock = clock
        return EngineService(
            store: store, profile: profile ?? self.profile, seed: seed, now: { clock.tick() }, engine: engine,
            anchorProvider: anchorProvider
        )
    }

    private func checkpointIndices(in store: VitalsStore) async throws -> [Int] {
        try await store.loadStates(featureKeyPrefix: EngineCheckpointPolicy.featureKeyPrefix)
            .compactMap { EngineCheckpointPolicy.dayIndex(featureKey: $0.featureKey) }
            .sorted()
    }

    private func replayEvents(in store: VitalsStore) async throws -> [EngineReplayEvent] {
        try await store.events(kind: EngineService.replayEventKind)
            .map { try JSONDecoder().decode(EngineReplayEvent.self, from: $0.detail) }
    }

    /// 首跑十天（下标 0…9），再落第 10 天（周期 "11"）：返回服务与假引擎。
    private func tenDaysThenEleventh(
        store: VitalsStore, engine: FakeEngineDriver, anchorProvider: EngineService.AnchorProvider? = nil
    ) async throws -> EngineService {
        try await ingest(EngineFixtures.consecutiveDays(10), into: store)
        let service = makeService(store: store, engine: engine, anchorProvider: anchorProvider)
        _ = try await service.run(upTo: CycleID("10"), forceReplay: false)
        try await ingest(EngineFixtures.consecutiveDays(1, from: 10), into: store)
        return service
    }

    // MARK: - 保留策略

    @Test("保留集：密集段 T−1…T−4 加稀疏段 [T−28, T−5] 里 7 的倍数；全量重放记整个保留集；下标都 ≥ 0")
    func retentionPolicy() {
        #expect(EngineCheckpointPolicy.retainedIndices(target: 100) == [99, 98, 97, 96, 91, 84, 77])
        #expect(EngineCheckpointPolicy.replayCaptureIndices(target: 100) == EngineCheckpointPolicy.retainedIndices(target: 100))
        #expect(EngineCheckpointPolicy.retainedIndices(target: 3) == [2, 1, 0])
        #expect(EngineCheckpointPolicy.retainedIndices(target: 0).isEmpty)
        #expect(EngineCheckpointPolicy.retainedIndices(target: 12) == [11, 10, 9, 8, 7, 0])
        #expect(EngineCheckpointPolicy.dayIndex(featureKey: EngineCheckpointPolicy.featureKey(dayIndex: 42)) == 42)
        #expect(EngineCheckpointPolicy.dayIndex(featureKey: "_checkpoint.x") == nil)
        #expect(EngineCheckpointPolicy.dayIndex(featureKey: "_snapshot") == nil)
    }

    // MARK: - 记下与失效

    @Test("A full replay records checkpoints at the kept indices along the way; each row's updatedAt is its cycle start")
    func replayRecordsCheckpointsStampedWithCycleStart() async throws {
        let (store, _) = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(10), into: store)
        _ = try await makeService(store: store, engine: FakeEngineDriver(capturesCheckpoints: true))
            .run(upTo: CycleID("10"), forceReplay: false)

        let rows = try await store.loadStates(featureKeyPrefix: EngineCheckpointPolicy.featureKeyPrefix)
        #expect(rows.compactMap { EngineCheckpointPolicy.dayIndex(featureKey: $0.featureKey) }.sorted() == [0, 5, 6, 7, 8])
        for row in rows {
            let index = try #require(EngineCheckpointPolicy.dayIndex(featureKey: row.featureKey))
            #expect(row.updatedAt == EngineFixtures.date(day: index, hour: 23))
            #expect(row.engineVersion == ModelEngine.version)
            let checkpoint = try JSONDecoder().decode(EngineCheckpoint.self, from: row.data)
            #expect(checkpoint.snapshot.lastDayIndex == index)
            #expect(checkpoint.snapshot.lastCycleID == CycleID("\(index + 1)"))
            #expect(checkpoint.rowsDigest.count == 64)
        }
    }

    // MARK: - 续跑

    @Test("forceReplay + earliestChange（N−1 闭合）：从 lastDayIndex−1 的检查点续跑两天；摘要标出续跑起点；事件集合与全量重放相同")
    func forcedRunResumesFromCheckpoint() async throws {
        let (store, _) = try makeStore()
        let engine = FakeEngineDriver(capturesCheckpoints: true)
        let service = try await tenDaysThenEleventh(store: store, engine: engine)

        // 上次的目标（下标 9）闭合：最早变化 = 第 9 天 23:00 → c = 9，起点 = 检查点 8。
        let output = try await service.run(
            upTo: CycleID("11"), forceReplay: true, earliestChange: EngineFixtures.date(day: 9, hour: 23)
        )
        #expect(output?.dayIndex == 10)
        #expect(engine.calls == [.replay(rows: 10), .advance(at: 9), .advance(at: 10)])
        let summary = try #require(try await replayEvents(in: store).last)
        #expect(summary == EngineReplayEvent(
            engineVersion: ModelEngine.version, reason: .forced, rows: 11, from: 9, to: 10,
            previousLastDayIndex: 9, resumedFromCheckpoint: 8
        ))
        // R-17-2：上次的最后一行 9 与新的一天 10 各写一条 engineRun（与全量重放写的集合相同）。
        let runs = try await store.events(kind: EngineService.engineRunEventKind)
        #expect(runs.filter { $0.cycleID == "10" }.count == 2)
        #expect(runs.filter { $0.cycleID == "11" }.count == 1)
        #expect(runs.count == 12)
        // 保留集 {9, 8, 7, 6, 0}（目标 10）：9 新记，8、7、6、0 留下，5 删掉。
        #expect(try await checkpointIndices(in: store) == [0, 6, 7, 8, 9])
        #expect(try await store.loadEngineSnapshot() != nil)
    }

    @Test("目标已处理（同日重跑）+ earliestChange = 目标开始：从目标前一行的检查点只推进目标这一天")
    func targetAlreadyProcessedResumes() async throws {
        let (store, _) = try makeStore()
        let engine = FakeEngineDriver(capturesCheckpoints: true)
        try await ingest(EngineFixtures.consecutiveDays(10), into: store)
        let service = makeService(store: store, engine: engine)
        _ = try await service.run(upTo: CycleID("10"), forceReplay: false)

        _ = try await service.run(
            upTo: CycleID("10"), forceReplay: false, earliestChange: EngineFixtures.date(day: 9, hour: 23)
        )
        #expect(engine.calls == [.replay(rows: 10), .advance(at: 9)])
        let summary = try #require(try await replayEvents(in: store).last)
        #expect(summary.reason == .targetAlreadyProcessed)
        #expect(summary.resumedFromCheckpoint == 8)
    }

    @Test("稀疏段兜住更早的变化：第 4 天变了从检查点 0 续跑；earliestChange 早于所有检查点（第 0 行、更早）全量重放；nil 仍全量")
    func changeBeforeEveryCheckpointReplays() async throws {
        let (store, _) = try makeStore()
        let engine = FakeEngineDriver(capturesCheckpoints: true)
        let service = try await tenDaysThenEleventh(store: store, engine: engine)

        // 密集段最早是 5；第 4 天变了 → 要 ≤ 3 的检查点，稀疏段的 0 在：从 0 续跑到 10。
        _ = try await service.run(upTo: CycleID("11"), forceReplay: true, earliestChange: EngineFixtures.date(day: 4, hour: 23))
        #expect(engine.calls.suffix(10) == (1...10).map { FakeEngineDriver.Call.advance(at: $0) })
        #expect(try await replayEvents(in: store).last?.resumedFromCheckpoint == 0)

        // 第 0 行自己变了 → 要 ≤ −1 的检查点，没有：全量。
        _ = try await service.run(upTo: CycleID("11"), forceReplay: true, earliestChange: EngineFixtures.date(day: 0, hour: 23))
        #expect(engine.calls.last == .replay(rows: 11))
        #expect(try await replayEvents(in: store).last?.resumedFromCheckpoint == nil)

        _ = try await service.run(upTo: CycleID("11"), forceReplay: true, earliestChange: EngineFixtures.date(day: -3))
        #expect(engine.calls.last == .replay(rows: 11))

        _ = try await service.run(upTo: CycleID("11"), forceReplay: true)
        #expect(engine.calls.last == .replay(rows: 11))
        #expect(try await replayEvents(in: store).last?.resumedFromCheckpoint == nil)
    }

    @Test("检查点的引擎版本不对（行的版本列或快照里的版本）：不用它，退回更早的一份或全量重放")
    func versionMismatchedCheckpointIsNotUsed() async throws {
        let (store, _) = try makeStore()
        let engine = FakeEngineDriver(capturesCheckpoints: true)
        let service = try await tenDaysThenEleventh(store: store, engine: engine)

        // 检查点 8：行的版本列改成旧版本 → 跳过，落到 7。
        let eight = try #require(try await store.loadState(featureKey: EngineCheckpointPolicy.featureKey(dayIndex: 8)))
        try await store.saveState(
            featureKey: EngineCheckpointPolicy.featureKey(dayIndex: 8), payload: eight.data, engineVersion: "0.0.1",
            at: EngineFixtures.date(day: 8, hour: 23)
        )
        // 检查点 7：负载里的快照版本改成旧版本（行的列照旧）→ 同样跳过，落到 6。
        let seven = try #require(try await store.loadState(featureKey: EngineCheckpointPolicy.featureKey(dayIndex: 7)))
        let decoded = try JSONDecoder().decode(EngineCheckpoint.self, from: seven.data)
        let staleSnapshot = try JSONDecoder().decode(
            EngineSnapshot.self,
            from: Data(String(decoding: try JSONEncoder().encode(decoded.snapshot), as: UTF8.self)
                .replacingOccurrences(of: "\"engineVersion\":\"\(ModelEngine.version)\"", with: "\"engineVersion\":\"0.0.1\"").utf8)
        )
        #expect(staleSnapshot.engineVersion == "0.0.1")
        try await store.saveState(
            featureKey: EngineCheckpointPolicy.featureKey(dayIndex: 7),
            payload: try JSONEncoder().encode(EngineCheckpoint(snapshot: staleSnapshot, rowsDigest: decoded.rowsDigest)),
            engineVersion: ModelEngine.version, at: EngineFixtures.date(day: 7, hour: 23)
        )

        _ = try await service.run(upTo: CycleID("11"), forceReplay: true, earliestChange: EngineFixtures.date(day: 9, hour: 23))
        #expect(engine.calls.suffix(4) == [.advance(at: 7), .advance(at: 8), .advance(at: 9), .advance(at: 10)])
        #expect(try await replayEvents(in: store).last?.resumedFromCheckpoint == 6)
    }

    @Test("行的内容与检查点记下的摘要对不上（变化没报、earliestChange 报晚了）：不续跑在变了的历史上，退到更早的、还对得上的那份")
    func digestMismatchFallsBackToEarlierCheckpoint() async throws {
        let (store, _) = try makeStore()
        let engine = FakeEngineDriver(capturesCheckpoints: true)
        let service = try await tenDaysThenEleventh(store: store, engine: engine)

        // 第 2 天的 recovery 被来源重算（HRV 变了），调用方却只报了第 9 天的变化：检查点 5…8 的摘要全都对不上，
        // 只有第 2 天之前的检查点 0 还成立。
        _ = try await store.ingest(
            recovery: EngineFixtures.recovery(day: 2, hrv: 40, updatedAt: 500), fetchedAt: EngineFixtures.date(day: 401)
        )
        _ = try await service.run(upTo: CycleID("11"), forceReplay: true, earliestChange: EngineFixtures.date(day: 9, hour: 23))
        #expect(engine.calls.suffix(10) == (1...10).map { FakeEngineDriver.Call.advance(at: $0) })
        #expect(try await replayEvents(in: store).last?.resumedFromCheckpoint == 0)

        // 第 0 行也变了：一份都对不上，全量重放。
        _ = try await store.ingest(
            recovery: EngineFixtures.recovery(day: 0, hrv: 45, updatedAt: 600), fetchedAt: EngineFixtures.date(day: 402)
        )
        _ = try await service.run(upTo: CycleID("11"), forceReplay: true, earliestChange: EngineFixtures.date(day: 9, hour: 23))
        #expect(engine.calls.last == .replay(rows: 11))
        #expect(try await replayEvents(in: store).last?.resumedFromCheckpoint == nil)
    }

    @Test("A history change whose signal was lost (no forceReplay, no earliestChange): the snapshot's digest of the processed rows catches it; resume from the latest checkpoint whose own digest still matches, reason processedRowsChanged")
    func lostSignalResumesFromAMatchingCheckpoint() async throws {
        let (store, _) = try makeStore()
        let engine = FakeEngineDriver(capturesCheckpoints: true)
        let service = try await tenDaysThenEleventh(store: store, engine: engine)
        let saved = try #require(try await store.loadEngineSnapshot())
        #expect(try JSONDecoder().decode(StoredEngineSnapshot.self, from: saved.data).observationsDigest != nil)

        // Day 2's recovery is rescored, and the run that follows hears nothing of it (the process died after the ingest).
        _ = try await store.ingest(
            recovery: EngineFixtures.recovery(day: 2, hrv: 40, updatedAt: 500), fetchedAt: EngineFixtures.date(day: 401)
        )
        _ = try await service.run(upTo: CycleID("11"), forceReplay: false)
        // Checkpoints 5…8 cover day 2 and no longer match; checkpoint 0 does.
        #expect(engine.calls.suffix(10) == (1...10).map { FakeEngineDriver.Call.advance(at: $0) })
        let summary = try #require(try await replayEvents(in: store).last)
        #expect(summary.reason == .processedRowsChanged)
        #expect(summary.resumedFromCheckpoint == 0)
        #expect(summary.previousLastDayIndex == 9)
        #expect(!EngineReplayReason.processedRowsChanged.rewritesAllEngineRuns, "an observation change: events as for forced")

        // The next day, nothing changed behind it: a plain increment again.
        try await ingest(EngineFixtures.consecutiveDays(1, from: 11), into: store)
        _ = try await service.run(upTo: CycleID("12"), forceReplay: false)
        #expect(engine.calls.last == .advance(at: 11))
        #expect(try await replayEvents(in: store).count == 2)
    }

    @Test("A snapshot without the digest (written before 30 October 2026) is checked once from the checkpoints instead of trusted, then carries one")
    func snapshotWithoutDigestIsCheckedOnce() async throws {
        let (store, _) = try makeStore()
        let engine = FakeEngineDriver(capturesCheckpoints: true)
        let service = try await tenDaysThenEleventh(store: store, engine: engine)
        // The payload as a build before 30 October 2026 wrote it: the engine's snapshot alone.
        let saved = try #require(try await store.loadEngineSnapshot())
        let snapshot = try JSONDecoder().decode(StoredEngineSnapshot.self, from: saved.data).snapshot
        try await store.saveEngineSnapshot(
            try JSONEncoder().encode(snapshot), engineVersion: ModelEngine.version, at: EngineFixtures.date(day: 9, hour: 23)
        )

        // Nothing changed: the newest checkpoint before the last processed row (8) matches, two days are recomputed.
        _ = try await service.run(upTo: CycleID("11"), forceReplay: false)
        #expect(engine.calls.suffix(2) == [.advance(at: 9), .advance(at: 10)])
        let summary = try #require(try await replayEvents(in: store).last)
        #expect(summary.reason == .processedRowsChanged && summary.resumedFromCheckpoint == 8)
        let rewritten = try #require(try await store.loadEngineSnapshot())
        #expect(try JSONDecoder().decode(StoredEngineSnapshot.self, from: rewritten.data).observationsDigest != nil)

        try await ingest(EngineFixtures.consecutiveDays(1, from: 11), into: store)
        _ = try await service.run(upTo: CycleID("12"), forceReplay: false)
        #expect(engine.calls.last == .advance(at: 11))
    }

    @Test("旧相位规则（2.12.0，T12 未采纳时的生产）：锚点变了，检查点的锚点对不上，全量重放（锚点变化只在增量路径上不触发重放）")
    func anchorChangeFallsBackToReplay() async throws {
        let (store, _) = try makeStore()
        let engine = FakeEngineDriver(capturesCheckpoints: true, menstrual: .legacy)
        let anchor = AnchorBox(MenstrualAnchor(periodStarts: [EngineFixtures.date(day: 0)], cycleLengthDays: 28))
        let service = try await tenDaysThenEleventh(store: store, engine: engine) { await anchor.value }

        await anchor.set(MenstrualAnchor(periodStarts: [EngineFixtures.date(day: 0), EngineFixtures.date(day: 9)], cycleLengthDays: 28))
        _ = try await service.run(upTo: CycleID("11"), forceReplay: true, earliestChange: EngineFixtures.date(day: 9, hour: 23))
        #expect(engine.calls.last == .replay(rows: 11))
        #expect(try await replayEvents(in: store).last?.reason == .forced)
    }

    @Test("锚定相位规则（阶段 7 Task 12，R-P7-21）：检查点的锚点与新锚点在它处理过的夜上相同就照常续跑，理由记 menstrualAnchorChanged；新起点早于所有检查点 → 全量重放")
    func anchorChangeResumesFromEarlierCheckpoint() async throws {
        let (store, _) = try makeStore()
        let engine = FakeEngineDriver(
            capturesCheckpoints: true, menstrual: MenstrualTuning(phaseRule: .anchoredCycle, handling: .stratifiedR0)
        )
        let anchor = AnchorBox(MenstrualAnchor(periodStarts: [EngineFixtures.date(day: 0)], cycleLengthDays: 28))
        let service = try await tenDaysThenEleventh(store: store, engine: engine) { await anchor.value }

        // 第 9 天的开始晚登记：最早受影响夜 = 第 9 行（下标 8 的检查点之后），从检查点 8 续跑。
        await anchor.set(MenstrualAnchor(periodStarts: [EngineFixtures.date(day: 0), EngineFixtures.date(day: 9)], cycleLengthDays: 28))
        _ = try await service.run(upTo: CycleID("11"), forceReplay: true, earliestChange: EngineFixtures.date(day: 9, hour: 23))
        #expect(engine.calls.suffix(2) == [.advance(at: 9), .advance(at: 10)])
        let event = try #require(try await replayEvents(in: store).last)
        #expect(event.reason == .menstrualAnchorChanged)
        #expect(event.resumedFromCheckpoint == 8)

        // 补登的起点早于所有检查点（第 1 天）：没有可用的检查点，全量重放。
        await anchor.set(MenstrualAnchor(
            periodStarts: [EngineFixtures.date(day: 0), EngineFixtures.date(day: 1), EngineFixtures.date(day: 9)], cycleLengthDays: 28
        ))
        _ = try await service.run(upTo: CycleID("11"), forceReplay: false)
        #expect(engine.calls.last == .replay(rows: 11))
        #expect(try await replayEvents(in: store).last?.reason == .menstrualAnchorChanged)
    }

    @Test("锚点读取失败（锁屏最常见）：沿用快照里上次的锚点——检查点照常续跑，不以无锚点全量重放、不把整组检查点换成无锚点的；解锁后仍续跑")
    func anchorReadFailureKeepsLastAnchor() async throws {
        let (store, _) = try makeStore()
        let engine = FakeEngineDriver(capturesCheckpoints: true)
        let lastRead = MenstrualAnchor(periodStarts: [EngineFixtures.date(day: 0)], cycleLengthDays: 28)
        let anchor = AnchorBox(lastRead)
        let service = try await tenDaysThenEleventh(store: store, engine: engine) { try await anchor.read() }

        // 锁屏时的强制运行（N−1 闭合）：读不到锚点。
        await anchor.setFailing(true)
        _ = try await service.run(upTo: CycleID("11"), forceReplay: true, earliestChange: EngineFixtures.date(day: 9, hour: 23))
        #expect(engine.calls == [.replay(rows: 10), .advance(at: 9), .advance(at: 10)])
        #expect(try await replayEvents(in: store).last?.resumedFromCheckpoint == 8)
        let saved = try #require(try await store.loadEngineSnapshot())
        #expect(try JSONDecoder().decode(EngineSnapshot.self, from: saved.data).anchor == lastRead)

        // 解锁后 Apple 日聚合补齐又强制一次：锚点读到的仍是它，检查点对得上，照常续跑（不是第二次全量重放）。
        await anchor.setFailing(false)
        _ = try await service.run(upTo: CycleID("11"), forceReplay: true, earliestChange: EngineFixtures.date(day: 9, hour: 23))
        #expect(engine.calls.suffix(2) == [.advance(at: 9), .advance(at: 10)])
        #expect(engine.calls.filter { if case .replay = $0 { return true } else { return false } }.count == 1)
    }

    @Test("种子变了：检查点快照里的种子对不上，全量重放（AR(1) 校准取快照里的种子，在旧种子的状态上续跑与全量重放不等）")
    func seedChangeFallsBackToReplay() async throws {
        let (store, _) = try makeStore()
        let engine = FakeEngineDriver(capturesCheckpoints: true)
        _ = try await tenDaysThenEleventh(store: store, engine: engine)

        // 同一个库、换一个种子的服务：主快照的档案与版本都对得上，走到 forceReplay 的续跑判定；检查点 5…8 的种子全是旧的。
        let clock = clock
        let reseeded = EngineService(store: store, profile: profile, seed: seed &+ 1, now: { clock.tick() }, engine: engine)
        _ = try await reseeded.run(upTo: CycleID("11"), forceReplay: true, earliestChange: EngineFixtures.date(day: 9, hour: 23))
        #expect(engine.calls.last == .replay(rows: 11))
        #expect(try await replayEvents(in: store).last?.resumedFromCheckpoint == nil)
    }

    @Test("校准预算变了：检查点快照里的预算与这个外壳全量重放会用的不同，全量重放")
    func calibrationBudgetChangeFallsBackToReplay() async throws {
        let (store, _) = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(10), into: store)
        let clock = clock
        // 真实引擎、小预算（十天还到不了校准，跑得很快）；检查点快照里记的是 120。
        let first = RecordingRealEngine(calibrationSimulations: 120)
        _ = try await EngineService(store: store, profile: profile, seed: seed, now: { clock.tick() }, engine: first)
            .run(upTo: CycleID("10"), forceReplay: false)
        try await ingest(EngineFixtures.consecutiveDays(1, from: 10), into: store)
        #expect(try await checkpointIndices(in: store) == [0, 5, 6, 7, 8])

        let rebudgeted = RecordingRealEngine(calibrationSimulations: 80)
        rebudgeted.beginRun()
        _ = try await EngineService(store: store, profile: profile, seed: seed, now: { clock.tick() }, engine: rebudgeted)
            .run(upTo: CycleID("11"), forceReplay: true, earliestChange: EngineFixtures.date(day: 9, hour: 23))
        #expect(try await replayEvents(in: store).last?.resumedFromCheckpoint == nil)
        #expect(rebudgeted.computed.count == 11)
    }

    @Test("续跑上界含上次 lastDayIndex − 1：库里留着晚于上次最后一行、摘要仍对得上的检查点（并发交错的残留）也不从它起跑——否则 R-17-2 要写的那几天没算过，事件缺天")
    func checkpointsAtOrAfterPreviousLastDayAreNotUsed() async throws {
        let (store, _) = try makeStore()
        let engine = FakeEngineDriver(capturesCheckpoints: true)
        let service = try await tenDaysThenEleventh(store: store, engine: engine)
        // 检查点 {0, 5, 6, 7, 8} 都与当前的行对得上；把主快照退回检查点 5 的快照（lastDayIndex = 5），模拟快照比检查点旧的交错。
        let five = try #require(try await store.loadState(featureKey: EngineCheckpointPolicy.featureKey(dayIndex: 5)))
        let rolledBack = try JSONDecoder().decode(EngineCheckpoint.self, from: five.data).snapshot
        try await store.saveEngineSnapshot(
            try JSONEncoder().encode(rolledBack), engineVersion: ModelEngine.version, at: EngineFixtures.date(day: 5, hour: 23)
        )

        // 只报了目标（第 10 天）的变化：c = 10。上界 = min(9, 9, 5 − 1) = 4 → 只剩检查点 0；不看上次最后一行就会挑 8。
        _ = try await service.run(upTo: CycleID("11"), forceReplay: true, earliestChange: EngineFixtures.date(day: 10, hour: 23))
        let summary = try #require(try await replayEvents(in: store).last)
        #expect(summary.resumedFromCheckpoint == 0)
        #expect(summary.previousLastDayIndex == 5)
        // 这次写的 engineRun = 下标 5…10（与全量重放按 R-17-2 写的集合相同）：周期 "6"…"10" 各两条（首跑一条 + 这次一条）。
        let runs = try await store.events(kind: EngineService.engineRunEventKind)
        for cycle in 6...10 {
            #expect(runs.filter { $0.cycleID == "\(cycle)" }.count == 2, "周期 \(cycle)")
        }
        #expect(runs.filter { $0.cycleID == "11" }.count == 1)
        #expect(runs.filter { $0.cycleID == "5" }.count == 1)
    }

    @Test("增量路径不记检查点，也不动已有的；全量重放把旧的整组换掉")
    func advanceLeavesCheckpointsAlone() async throws {
        let (store, _) = try makeStore()
        let engine = FakeEngineDriver(capturesCheckpoints: true)
        let service = try await tenDaysThenEleventh(store: store, engine: engine)
        try await ingest(EngineFixtures.consecutiveDays(3, from: 11), into: store)

        _ = try await service.run(upTo: CycleID("14"), forceReplay: false)
        #expect(engine.calls.suffix(4) == [.advance(at: 10), .advance(at: 11), .advance(at: 12), .advance(at: 13)])
        #expect(try await checkpointIndices(in: store) == [0, 5, 6, 7, 8])

        _ = try await service.run(upTo: CycleID("14"), forceReplay: true)
        #expect(try await checkpointIndices(in: store) == [0, 7, 9, 10, 11, 12])
    }
}
