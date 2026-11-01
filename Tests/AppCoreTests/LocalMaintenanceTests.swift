import Foundation
import Ingestion
import ModelEngine
import Storage
import Synchronization
import Testing
import VitalsCore
@testable import AppCore

/// 阶段 5 收尾（裁定 R-P5-B15）：备份导入原先在代际闸外——写表、写回 App Group、整段重放引擎，与同一代的后台结算 / 引擎运行交错
///（同一代的通行证互不排斥），删除进行中照写、删除的排空不等它。改为整段持有一张独占的本机维护通行证（`PipelineGate.performLocalMaintenance`）。
@Suite("本机维护：备份导入经代际闸", .serialized)
struct LocalMaintenanceTests {

    // MARK: - 插桩

    /// 一台「设备」：库（预先有一个周期，导入之后的重放才会调引擎）、App Group、闸、插桩的编排器与引擎、真的触发中枢。
    struct Rig {
        let scene: SceneServiceTests.Harness
        let gate: PipelineGate
        let probe = OverlapProbe()
        let settlement: ProbedSettlement
        let hub: TriggerHub
        let pipelinesOpen = TestFlag(true)
        let tombstone: ErasureTombstone

        var store: VitalsStore { scene.store }
        var defaults: SharedDefaults { scene.defaults }

        init(settleFor settleDuration: Duration = .milliseconds(150), handoverTimeout: TimeInterval = 5) async throws {
            scene = try await SceneServiceTests.Harness()
            _ = try await scene.store.ingest(cycle: Fixture.cycle(startDay: 0, id: "cycle-0", isOpen: true), fetchedAt: Fixture.at(day: 0, hour: 7.5))
            gate = PipelineGate(handoverTimeout: handoverTimeout)
            tombstone = ErasureTombstone(defaults: makeDefaults().defaults)
            let open = pipelinesOpen
            let tombstone = self.tombstone
            gate.installAdmission { open.isOn && tombstone.pending == nil }
            gate.installLocalMaintenanceAdmission { tombstone.pending == nil }
            settlement = ProbedSettlement(probe: probe, store: scene.store, duration: settleDuration)
            hub = TriggerHub(coordinator: settlement, scene: scene.service, health: scene.health, now: scene.clock.closure, gate: gate)
        }

        /// 导入：维护体里的 App Group 采纳记「进」，重放的引擎运行记「出」（表的写入在这两者之前，由编排器进出时的行数核对）。
        /// `job`: the background run of the import (research BG-2, `DataJobBackgroundTests`); nil = none.
        func runImport(
            engineFor engineDuration: Duration = .milliseconds(150), job: DataJobRun? = nil
        ) async throws -> (summary: ImportSummary, appState: AppStateRestore?) {
            let probe = self.probe
            return try await BackupImport.run(
                LocalMaintenanceTests.envelope, store: store, defaults: defaults, gate: gate,
                adoptRestoredState: { _ in probe.enter("import") },
                engine: { ProbedEngine(probe: probe, duration: engineDuration) },
                job: job
            )
        }

        func totalRows() async throws -> Int {
            try await store.rowCounts().values.reduce(0, +)
        }
    }

    /// 一份小备份：一行结算、一条事件、App Group 段写回种子。
    static let envelope = ExportEnvelope(
        schemaVersion: VitalsSchema.schema.version.major, engineVersion: "", exportedAt: Fixture.day0,
        observations: [],
        settlements: [
            ExportEnvelope.Settlement(
                cycleID: "cycle-backup", sleepID: "sleep-backup", sourceUpdatedAt: Fixture.day0, settledAt: Fixture.day0,
                microlives: 1, microlivesLower: 0, microlivesUpper: 2, baselineAgeLower: 30, baselineAgeUpper: 32,
                statusTier: 1, contextLabels: [], headline: "h", advice: "a", dataQuality: "complete", isProvisional: false
            ),
        ],
        events: [ExportEnvelope.Event(recordedAt: Fixture.day0, cycleID: "cycle-backup", kind: "finding", detail: Data([1]))],
        journalTags: [],
        appState: ExportEnvelope.AppState(engineSeed: "7")
    )

    static func waitUntil(_ condition: @Sendable () async -> Bool) async throws {
        for _ in 0..<400 {
            if await condition() { return }
            try await Task.sleep(for: .milliseconds(5))
        }
        Issue.record("等的条件一直没有成立")
    }

    // MARK: - 与流水线串行

    @Test("结算在飞时开始导入：导入等它交还才开始写（插桩：从不重叠；结算进出之间库的行数不变）")
    func importWaitsForInFlightSettlement() async throws {
        let rig = try await Rig()
        let settling = Task { await rig.hub.appBecameActive() }
        try await Self.waitUntil { rig.probe.inside == 1 }

        let importing = Task { try await rig.runImport() }
        await settling.value
        let result = try await importing.value

        #expect(rig.probe.peak == 1, "导入与结算不能同时在里面")
        #expect(rig.probe.entries == ["+settle", "-settle", "+import", "-import"])
        let observed = await rig.settlement.rowCountsSeen
        #expect(observed.count == 2 && observed.first == observed.last, "结算进出之间导入一行也没写")
        #expect(result.summary.inserted > 0)
        #expect(result.appState?.engineSeed == .restored)
    }

    @Test("导入在飞时来的触发（前台、后台刷新、观察者、回填）一个都不跑；导入交还之后照常")
    func pipelinesDuringImportDoNotRun() async throws {
        let rig = try await Rig()
        let importing = Task { try await rig.runImport(engineFor: .milliseconds(300)) }
        try await Self.waitUntil { rig.probe.inside == 1 }

        await rig.hub.appBecameActive()
        await rig.hub.protectedDataAvailable()
        #expect(await rig.hub.backgroundRefresh(timeout: 1, backfillTimeout: 1) == false)
        await rig.hub.healthObserverFired(identifier: "sleepAnalysis")
        await rig.hub.healthObserverFired(identifier: "stepCount")
        #expect(await rig.gate.perform { true } == nil, "没有中枢时的回填同样不跑")
        #expect(await rig.settlement.calls == 0)
        #expect(await rig.scene.querying.workoutsCallCount == 0, "只刷场景的观察者也不跑")

        _ = try await importing.value
        await rig.hub.appBecameActive()
        #expect(await rig.settlement.calls == 1, "导入交还之后照常结算")
        #expect(rig.probe.peak == 1)
    }

    @Test("导入与一串并发触发交错（多种先后）：导入从不与任何结算同时在里面（同一代的结算之间并发照旧允许）", arguments: 0..<8)
    func importNeverOverlapsUnderContention(_ round: Int) async throws {
        let rig = try await Rig(settleFor: .milliseconds(30))
        // 确定性的先后：每轮把导入插在触发之间不同的位置。
        let offsets = (0..<4).map { Duration.milliseconds(($0 * 7 + round * 11) % 40) }
        let importOffset = Duration.milliseconds((round * 13) % 45)
        async let imported = { () async throws -> ImportSummary in
            try await Task.sleep(for: importOffset)
            return try await rig.runImport(engineFor: .milliseconds(30)).summary
        }()
        await withTaskGroup(of: Void.self) { group in
            for (index, offset) in offsets.enumerated() {
                group.addTask {
                    try? await Task.sleep(for: offset)
                    if index.isMultiple(of: 2) {
                        await rig.hub.appBecameActive()
                    } else {
                        _ = await rig.hub.backgroundRefresh(timeout: 2, backfillTimeout: 1)
                    }
                }
            }
        }
        _ = try await imported
        #expect(!rig.probe.mixed, "第 \(round) 轮：\(rig.probe.entries)")
        #expect(rig.probe.entries.filter { $0 == "+import" }.count == 1)
        #expect(rig.probe.inside == 0)
    }

    @Test("导入之后「查过历史报告的版本」记号清掉（备份可能带进旧版本的每日报告，下次补齐再查一次；阶段 7 Task 19 风险名单审查第 7 条）")
    func importForgetsHistoryMarker() async throws {
        let rig = try await Rig()
        rig.defaults.set(InsightsService.historyMarker(InsightsService.currentVersions), forKey: AppCoreConstants.Reports.historyCheckedDefaultsKey)
        _ = try await rig.runImport(engineFor: .zero)
        #expect(rig.defaults.data(forKey: AppCoreConstants.Reports.historyCheckedDefaultsKey) == nil)
    }

    @Test("在飞的流水线上限内没交还：导入不做（pipelinesBusy），一行不写；交还之后再导入照常")
    func importRefusedWhenPipelinesHang() async throws {
        let rig = try await Rig(handoverTimeout: 0.2)
        let generation = rig.gate.issueGeneration()
        let hung = try #require(await rig.gate.enter(generation: generation))
        let before = try await rig.totalRows()

        await #expect(throws: PipelineMaintenanceRefusal.pipelinesBusy) {
            _ = try await rig.runImport()
        }
        #expect(rig.probe.entries.isEmpty)
        #expect(try await rig.totalRows() == before)
        #expect(rig.defaults.defaults.string(forKey: EngineSeed.defaultsKey) == nil, "App Group 一项没动")
        // 拒绝之后维护已交还：流水线照常放行。
        #expect(await rig.gate.admits(generation: generation))

        rig.gate.release(hung)
        _ = try await rig.runImport()
        #expect(rig.probe.entries == ["+import", "-import"])
    }

    // MARK: - 与删除

    @Test("墓碑在（删除进行中）：导入一步不做（erasurePending），库、App Group、引擎都没碰")
    func importRefusedWhileErasurePending() async throws {
        let rig = try await Rig()
        let before = try await rig.totalRows()
        rig.tombstone.begin(.disconnectWhoopDeletingData)

        await #expect(throws: PipelineMaintenanceRefusal.erasurePending) {
            _ = try await rig.runImport()
        }
        #expect(rig.probe.entries.isEmpty)
        #expect(try await rig.totalRows() == before)
        #expect(rig.defaults.defaults.string(forKey: EngineSeed.defaultsKey) == nil)

        await #expect(throws: PipelineMaintenanceRefusal.erasurePending) {
            _ = try await BackupImport.journal(Self.envelope, store: rig.store, gate: rig.gate)
        }
        #expect(try await rig.totalRows() == before, "journal 导入同样被拒")
    }

    @Test("导入在飞时开始删除：删除的排空等导入做完（导入的写入都在删除之前）")
    func erasureDrainWaitsForImport() async throws {
        let rig = try await Rig()
        let importing = Task { try await rig.runImport(engineFor: .milliseconds(300)) }
        try await Self.waitUntil { rig.probe.inside == 1 }

        rig.tombstone.begin(.disconnectWhoopDeletingData)
        let drained = await rig.gate.drain(timeout: 5)

        #expect(drained)
        #expect(rig.probe.entries == ["+import", "-import"], "排空返回时导入已经做完")
        _ = try await importing.value
    }

    @Test("导入在等在飞的结算时开始删除：结算交还后导入再问一次，拒绝（erasurePending），维护体一步没跑")
    func erasureWhileImportWaitsForDrainRefusesImport() async throws {
        let rig = try await Rig(settleFor: .milliseconds(300))
        let settling = Task { await rig.hub.appBecameActive() }
        try await Self.waitUntil { rig.probe.inside == 1 }
        let importing = Task { try await rig.runImport() }
        try await Task.sleep(for: .milliseconds(50))

        rig.tombstone.begin(.deleteAllData)
        await settling.value
        // 在飞的那一段（结算 + 场景刷新）自己的写入算在它头上：T36 起库里没有结算时场景照样写线稿快照、读重新授权标志时补写标志行。
        // 「维护体一步没跑」看的是这之后导入没有再写任何东西。
        let before = try await rig.totalRows()

        await #expect(throws: PipelineMaintenanceRefusal.erasurePending) {
            _ = try await importing.value
        }
        #expect(rig.probe.entries == ["+settle", "-settle"])
        #expect(try await rig.totalRows() == before)
        #expect(await rig.gate.drain(timeout: 1), "拒绝之后没有维护登记着")
    }

    // MARK: - 与权益锁定

    @Test("锁定时导入照做（维护不认权益）；流水线照旧不跑；解锁之后的引擎状态与未锁定时导入的逐字节相同")
    func lockedImportEqualsUnlockedImport() async throws {
        // 源设备整段跑过，导出（与 `ImportReplayTests` 同一份装配）。
        let source = try Fixture.makeStore()
        let sourceDefaults = makeDefaults()
        try AppStateBackupTests.Source.write(into: sourceDefaults)
        try await ImportReplayTests.ingestHistory(into: source)
        _ = try await ImportReplayTests.engine(store: source, defaults: sourceDefaults)
            .run(upTo: ImportReplayTests.lastCycle, forceReplay: true)
        let expected = try #require(try await source.loadEngineSnapshot())
        let backup = try await source.exportEnvelope(appState: AppStateBackup.capture(from: sourceDefaults))

        /// 新装机：同一段历史、自己的种子（42）跑过；锁定与否只差在准入。
        struct Device {
            let store: VitalsStore
            let defaults: SharedDefaults
            let gate: PipelineGate
            let unlocked: TestFlag
            let settlement: FakeSettlementPerformer
            let hub: TriggerHub
        }
        func makeDevice(unlocked: Bool) async throws -> Device {
            let scene = try await SceneServiceTests.Harness()
            let defaults = makeDefaults()
            defaults.defaults.set("42", forKey: EngineSeed.defaultsKey)
            try await ImportReplayTests.ingestHistory(into: scene.store)
            _ = try await ImportReplayTests.engine(store: scene.store, defaults: defaults)
                .run(upTo: ImportReplayTests.lastCycle, forceReplay: false)
            let gate = PipelineGate(handoverTimeout: 5)
            let flag = TestFlag(unlocked)
            gate.installAdmission { flag.isOn }
            gate.installLocalMaintenanceAdmission { true }
            let settlement = FakeSettlementPerformer()
            let hub = TriggerHub(coordinator: settlement, scene: scene.service, health: scene.health, now: scene.clock.closure, gate: gate)
            return Device(store: scene.store, defaults: defaults, gate: gate, unlocked: flag, settlement: settlement, hub: hub)
        }
        func importBackup(into device: Device) async throws -> AppStateRestore? {
            let result = try await BackupImport.run(
                backup, store: device.store, defaults: device.defaults, gate: device.gate,
                adoptRestoredState: { _ in },
                // 组合根在采纳之后按写回的状态重建引擎：这里此刻才建，读到的是写回的种子与设置。
                engine: { ImportReplayTests.engine(store: device.store, defaults: device.defaults) }
            )
            return result.appState
        }
        func engineState(_ device: Device) async throws -> [String] {
            // 重新授权标志行不是引擎状态：T36 起没有结算时场景刷新也读它，没有这一行时读的一方补写（只有走过流水线的那台有）。
            try await device.store.loadStates(featureKeyPrefix: "_")
                .filter { $0.featureKey != EngineStateRecord.whoopReauthFeatureKey }
                .map { "\($0.featureKey)|\($0.engineVersion)|\($0.data.base64EncodedString())" }
        }

        let locked = try await makeDevice(unlocked: false)
        let reference = try await makeDevice(unlocked: true)
        #expect(try await importBackup(into: locked)?.requiresEngineRebuild == true)
        _ = try await importBackup(into: reference)

        // 锁定时流水线照旧不跑（导入不打开准入）。
        await locked.hub.appBecameActive()
        #expect(await locked.settlement.triggers.isEmpty)
        // 重放在锁定时已经做了：快照与源设备逐字节相同。
        #expect(try await locked.store.loadEngineSnapshot()?.data == expected.data)
        #expect(try await engineState(locked) == engineState(reference))

        // 解锁：流水线恢复；之后引擎照常续跑（结算会做的那一步），两台逐字节相同。
        locked.unlocked.set(true)
        await locked.hub.appBecameActive()
        #expect(await locked.settlement.triggers == [.foreground])
        for device in [locked, reference] {
            _ = try await ImportReplayTests.engine(store: device.store, defaults: device.defaults)
                .run(upTo: ImportReplayTests.lastCycle, forceReplay: false)
        }
        let unlockedState = try await engineState(locked)
        #expect(!unlockedState.isEmpty)
        #expect(unlockedState == (try await engineState(reference)))
        #expect(try await locked.store.loadEngineSnapshot()?.data == expected.data)
    }

    // MARK: - 闸本身

    @Test("两个维护并发：先来先办、从不重叠；排空等两个都做完")
    func maintenancesSerialize() async throws {
        let gate = PipelineGate(handoverTimeout: 5)
        let probe = OverlapProbe()
        let first = Task {
            try await gate.performLocalMaintenance {
                probe.enter("first")
                try? await Task.sleep(for: .milliseconds(150))
                probe.exit("first")
            }
        }
        try await Self.waitUntil { probe.inside == 1 }
        let second = Task {
            try await gate.performLocalMaintenance {
                probe.enter("second")
                try? await Task.sleep(for: .milliseconds(50))
                probe.exit("second")
            }
        }
        try await Task.sleep(for: .milliseconds(20))
        let drained = await gate.drain(timeout: 5)
        try await first.value
        try await second.value
        #expect(drained)
        #expect(probe.entries == ["+first", "-first", "+second", "-second"])
    }

    @Test("等交接的新一代进入：维护一登记就拒掉它（不跑）；维护等旧一代交还才开始")
    func handoverWaiterIsRefusedByMaintenance() async throws {
        let gate = PipelineGate(handoverTimeout: 5)
        let old = gate.issueGeneration()
        let oldPass = try #require(await gate.enter(generation: old))
        let new = gate.issueGeneration()
        let waiting = Task { await gate.admit(generation: new) }
        try await Task.sleep(for: .milliseconds(50))

        let ran = TestFlag(false)
        let maintaining = Task { try await gate.performLocalMaintenance { ran.set(true) } }
        guard case .maintenance = await waiting.value else {
            Issue.record("维护登记之后，等交接的进入应被拒（maintenance）")
            return
        }
        try await Task.sleep(for: .milliseconds(50))
        #expect(!ran.isOn, "旧一代还没交还，维护不开始")
        gate.release(oldPass)
        try await maintaining.value
        #expect(ran.isOn)
        guard case .pass(let pass) = await gate.admit(generation: new) else {
            Issue.record("维护交还之后新一代照常放行")
            return
        }
        gate.release(pass)
    }
}
