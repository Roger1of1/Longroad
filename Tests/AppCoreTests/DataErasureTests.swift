import Foundation
import Ingestion
import Storage
import Synchronization
import Testing
import VitalsCore
@testable import AppCore

/// 记录系统清理的调用。
actor FakeSystemClearing: SystemDataClearing {
    private(set) var calls: [String] = []
    func removePendingNotifications() async { calls.append("pending") }
    func removeDeliveredNotifications() async { calls.append("delivered") }
    func endAllLiveActivities() async { calls.append("liveActivities") }
    func cancelBackgroundTasks() async { calls.append("bgTasks") }
    func reloadWidgets() async { calls.append("widgets") }
}

/// 数据删除测试的一台「设备」：库、App Group、墓碑域、导出目录、Keychain 与组合根几步的记录，全部可以在「重启」后原样交给新的服务。
final class ErasureRig: Sendable {
    let store: VitalsStore
    let appGroupName: String
    let appGroup: SharedDefaults
    let tombstone: ErasureTombstone
    let exportDirectory: URL
    /// App Group 下的诊断存档（R-P5-C2），放了一个载荷。
    let diagnostics: DiagnosticsArchive
    let system = FakeSystemClearing()
    /// 组合根几步的调用顺序（revoke / credentials / focus / drain）。
    let log = Mutex<[String]>([])
    /// Keychain 里还有凭据。
    let hasCredentials = Mutex(true)
    /// Keychain 删除失败的剩余次数。
    let credentialFailures = Mutex(0)
    /// 排空的答复（依次取；取完恒 true）与第二次排空时模拟挂住的流水线写回的动作。
    let drainAnswers = Mutex<[Bool]>([])
    let straggler = Mutex<(@Sendable () async -> Void)?>(nil)

    static let at = Date(timeIntervalSince1970: 1_790_000_000)

    /// `storeURL`: an on-disk store at that URL (the compaction marker); nil = in memory.
    init(storeURL: URL? = nil) async throws {
        if let storeURL {
            store = VitalsStore(modelContainer: try VitalsSchema.container(at: storeURL))
        } else {
            store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        }
        appGroupName = "DataErasureTests.group.\(UUID().uuidString)"
        let groupDefaults = UserDefaults(suiteName: appGroupName) ?? .standard
        appGroup = SharedDefaults(groupDefaults)
        let tombstoneName = "DataErasureTests.private.\(UUID().uuidString)"
        tombstone = ErasureTombstone(defaults: UserDefaults(suiteName: tombstoneName) ?? .standard)
        exportDirectory = FileManager.default.temporaryDirectory.appendingPathComponent("DataErasureTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: exportDirectory, withIntermediateDirectories: true)
        try Data([1]).write(to: exportDirectory.appendingPathComponent("Longroad-20260924.lrbackup"))
        try Data([2]).write(to: exportDirectory.appendingPathComponent("unrelated.txt"))
        let diagnosticsDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("DataErasureTests-Diagnostics-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: diagnosticsDirectory, withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: diagnosticsDirectory.appendingPathComponent("diagnostic-1.json"))
        diagnostics = DiagnosticsArchive(directory: diagnosticsDirectory)
        try await populate()
    }

    private func populate() async throws {
        let kinds: [ObservationKind] = [.cycle, .sleep, .recovery, .whoopWorkout, .appleDaily]
        let envelope = ExportEnvelope(
            schemaVersion: VitalsSchema.schema.version.major, engineVersion: "", exportedAt: Self.at,
            observations: kinds.map { kind in
                ExportEnvelope.Observation(
                    kind: kind.rawValue, externalID: "\(kind.rawValue)-1", payload: Data([1]),
                    observedAt: Self.at, fetchedAt: Self.at, sourceUpdatedAt: Self.at
                )
            },
            settlements: [
                ExportEnvelope.Settlement(
                    cycleID: "c1", sleepID: "s1", sourceUpdatedAt: Self.at, settledAt: Self.at,
                    microlives: 1, microlivesLower: 0, microlivesUpper: 2, baselineAgeLower: 30, baselineAgeUpper: 32,
                    statusTier: 1, contextLabels: [], headline: "h", advice: "a", dataQuality: "complete", isProvisional: false
                ),
            ],
            events: ["engineRun", "finding", AppCoreConstants.ExperimentData.lifecycleEventKind].map { kind in
                ExportEnvelope.Event(recordedAt: Self.at, cycleID: "c1", kind: kind, detail: Data([1]))
            },
            journalTags: [],
            sceneSnapshots: [ExportEnvelope.SceneSnapshot(cycleID: "c1", generatedAt: Self.at, reason: "settlement", payload: Data([2]))],
            focusSessions: [
                ExportEnvelope.FocusSession(
                    sessionID: "f1", kind: "reading", start: Self.at, end: Self.at.addingTimeInterval(1_800), endReason: "user",
                    statusTier: 1, readingMinutes: 25, walkingMinutes: 5, segmentsPayload: Data(), costPayload: nil,
                    selfRating: 4, experimentArm: nil, hrCoverage: 0.9
                ),
            ]
        )
        _ = try await store.importEnvelope(envelope)
        try await store.saveEngineSnapshot(Data([4]), engineVersion: "2.5.0", at: Self.at)
        let defaults = appGroup.defaults
        for key in AppCoreConstants.DataRights.whoopDerivedDefaultsKeys {
            defaults.set(Data([9]), forKey: key)
        }
        defaults.set("123", forKey: "engine.seed")
        defaults.set(Data([7]), forKey: "profile.settings")
        defaults.set(Data([8]), forKey: AppCoreConstants.Settings.preferencesDefaultsKey)
        defaults.set(Data([6]), forKey: AppCoreConstants.ExperimentData.lifecycleDefaultsKey)
    }

    /// 一个进程里的服务（重启 = 再建一个）。`traffic`：组合根交给它的 WHOOP 流量闸（阶段 5 C 线；nil = 不接）。
    func service(traffic: WhoopTrafficGovernor? = nil) -> DataErasureService {
        DataErasureService(
            store: store, appGroup: appGroup, appGroupSuiteName: appGroupName, tombstone: tombstone, system: system,
            exportDirectory: exportDirectory, diagnostics: diagnostics, whoopTraffic: traffic, now: { ErasureRig.at },
            hooks: DataErasureService.Hooks(
                drainPipelines: {
                    self.log.withLock { $0.append("drain") }
                    let answer = self.drainAnswers.withLock { $0.isEmpty ? true : $0.removeFirst() }
                    if answer, let straggler = self.straggler.withLock({ value -> (@Sendable () async -> Void)? in
                        defer { value = nil }
                        return value
                    }) {
                        await straggler()
                    }
                    return answer
                },
                revokeWhoopAccess: {
                    let connected = self.hasCredentials.withLock { $0 }
                    self.log.withLock { $0.append(connected ? "revoke" : "revoke-skipped") }
                },
                deleteWhoopCredentials: {
                    let fail = self.credentialFailures.withLock { count -> Bool in
                        guard count > 0 else { return false }
                        count -= 1
                        return true
                    }
                    if fail { throw FakeFailure(message: "keychain locked") }
                    self.hasCredentials.withLock { $0 = false }
                    self.log.withLock { $0.append("credentials") }
                },
                forgetFocusSession: {
                    self.log.withLock { $0.append("focus") }
                }
            )
        )
    }

    /// 核对用的整体状态。
    struct State: Equatable {
        let rows: [String: Int]
        let observationKinds: Set<String>
        let eventKinds: Set<String>
        let appGroupKeys: Set<String>
        let hasCredentials: Bool
        let exportFiles: Set<String>
        let pending: ErasureRequest?
    }

    func state() async throws -> State {
        let observationKinds = Set(try await ObservationKind.allCases.asyncFilter { kind in
            try await store.observationCount(kind: kind, before: .distantFuture) > 0
        }.map(\.rawValue))
        let eventKinds = Set(try await store.recentEvents(limit: 1_000).map(\.kind))
        let keys = Set(appGroup.defaults.persistentDomain(forName: appGroupName)?.keys.map { $0 } ?? [])
        let files = Set((try? FileManager.default.contentsOfDirectory(atPath: exportDirectory.path)) ?? [])
        return State(
            rows: try await store.rowCounts(), observationKinds: observationKinds, eventKinds: eventKinds, appGroupKeys: keys,
            hasCredentials: hasCredentials.withLock { $0 }, exportFiles: files, pending: tombstone.pending
        )
    }
}

extension Array {
    func asyncFilter(_ predicate: (Element) async throws -> Bool) async rethrows -> [Element] {
        var kept: [Element] = []
        for element in self where try await predicate(element) {
            kept.append(element)
        }
        return kept
    }
}

/// 数据权利（阶段 5 B 线计划第 2 节；裁定 R-P5-B9…B12）。
@Suite("数据权利：断开 WHOOP 与删除全部数据", .serialized)
struct DataErasureTests {

    @Test("断开、保留历史：先撤销再删凭据；库、App Group、系统都不动；墓碑清掉")
    func disconnectKeepingHistory() async throws {
        let rig = try await ErasureRig()
        let before = try await rig.state()
        try await rig.service().perform(.disconnectWhoopKeepingHistory)
        let after = try await rig.state()
        #expect(rig.log.withLock { $0 } == ["drain", "revoke", "credentials"])
        #expect(after.hasCredentials == false)
        #expect(after.rows == before.rows)
        #expect(after.appGroupKeys == before.appGroupKeys)
        #expect(await rig.system.calls.isEmpty)
        #expect(after.pending == nil)
    }

    @Test("断开并删除 WHOOP 数据：R-P5-B10 的范围；种子、档案、偏好、实验生命周期与会话留着；通知撤掉、组件 reload")
    func disconnectDeletingWhoopData() async throws {
        let rig = try await ErasureRig()
        try await rig.service().perform(.disconnectWhoopDeletingData)
        let after = try await rig.state()
        #expect(rig.log.withLock { $0 } == ["drain", "revoke", "credentials"])
        #expect(after.observationKinds.isEmpty, "WHOOP 观测与 Apple 日聚合都删了")
        #expect(after.rows["EngineStateRecord"] == 0)
        #expect(after.rows["DailySettlement"] == 0)
        #expect(after.rows["SceneSnapshotRecord"] == 0)
        #expect(after.eventKinds == [AppCoreConstants.ExperimentData.lifecycleEventKind])
        #expect(after.rows["FocusSessionRecord"] == 1)
        #expect(after.appGroupKeys == [
            "engine.seed", "profile.settings", AppCoreConstants.Settings.preferencesDefaultsKey,
            AppCoreConstants.ExperimentData.lifecycleDefaultsKey,
        ])
        #expect(await rig.system.calls == ["pending", "delivered", "widgets"])
        #expect(after.exportFiles.count == 2, "导出文件不属于 WHOOP 清除")
        #expect(FileManager.default.fileExists(atPath: rig.diagnostics.directory.path), "诊断存档不含 WHOOP 数据，断开时不动")
        #expect(after.pending == nil)
    }

    @Test("删除全部数据：库空、App Group 空（只写回安装标记）、Keychain 空、导出文件删掉（别的文件不碰）、通知 / Live Activity / BG / 组件全清")
    func deleteAll() async throws {
        let rig = try await ErasureRig()
        try await rig.service().perform(.deleteAllData)
        let after = try await rig.state()
        #expect(rig.log.withLock { $0 } == ["drain", "focus", "revoke", "credentials"])
        #expect(after.rows.values.allSatisfy { $0 == 0 })
        #expect(after.appGroupKeys == [AppCoreConstants.DataRights.installMarkerDefaultsKey])
        #expect(after.hasCredentials == false)
        #expect(after.exportFiles == ["unrelated.txt"])
        #expect(!FileManager.default.fileExists(atPath: rig.diagnostics.directory.path), "诊断存档（R-P5-C2）整目录删掉")
        #expect(await rig.system.calls == ["pending", "delivered", "liveActivities", "bgTasks", "widgets"])
        #expect(after.pending == nil)
    }

    @Test("Delete All Data on an on-disk store asks the next launch to compact the file (the marker beside the store)")
    func deleteAllSchedulesCompaction() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("DataErasureTests-Store-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let rig = try await ErasureRig(storeURL: directory.appendingPathComponent(VitalsStoreLocation.storeFileName))
        #expect(!VitalsStoreCompaction.isPending(inStoreDirectory: directory))

        try await rig.service().perform(.deleteAllData)

        #expect(VitalsStoreCompaction.isPending(inStoreDirectory: directory))
        let after = try await rig.state()
        #expect(after.rows.values.allSatisfy { $0 == 0 })
        #expect(after.pending == nil)
    }

    /// 一次做完的最终状态（对照）。
    private func cleanState(_ request: ErasureRequest) async throws -> ErasureRig.State {
        let rig = try await ErasureRig()
        try await rig.service().perform(request)
        return try await rig.state()
    }

    @Test("逐步模拟被杀：在每一步之后停下，墓碑在（准入拒绝）；下次启动续做，结果与一次做完相同、墓碑清掉（变异 c 靶子）",
          arguments: ErasureRequest.allCases)
    func resumeAfterKillAtEveryStep(_ request: ErasureRequest) async throws {
        let expected = try await cleanState(request)
        for step in request.steps {
            let rig = try await ErasureRig()
            try await rig.service().performInterrupted(request, after: step)
            let interrupted = DataErasureServiceProbe.isPending(rig)
            #expect(interrupted, "\(request.rawValue) 停在 \(step.rawValue) 之后：墓碑必须还在")

            let resumed = try await rig.service().resumePending()
            #expect(resumed == request)
            let final = try await rig.state()
            #expect(final == expected, "\(request.rawValue) 停在 \(step.rawValue) 之后续做的结果与一次做完不同")
            #expect(try await rig.service().resumePending() == nil, "续做完墓碑清掉")
        }
    }

    @Test("做两遍与做一遍相同（幂等）")
    func performTwiceIsIdempotent() async throws {
        for request in ErasureRequest.allCases {
            let expected = try await cleanState(request)
            let rig = try await ErasureRig()
            try await rig.service().perform(request)
            try await rig.service().perform(request)
            #expect(try await rig.state() == expected)
        }
    }

    @Test("Keychain 删不掉：其余照做，抛出错误，墓碑留着；下次续做成功才清")
    func failingStepKeepsTombstone() async throws {
        let rig = try await ErasureRig()
        rig.credentialFailures.withLock { $0 = 1 }
        await #expect(throws: FakeFailure.self) {
            try await rig.service().perform(.deleteAllData)
        }
        let partial = try await rig.state()
        #expect(partial.rows.values.allSatisfy { $0 == 0 }, "库照删")
        #expect(partial.hasCredentials)
        #expect(partial.pending == .deleteAllData)
        try await rig.service().resumePending()
        let final = try await rig.state()
        #expect(final.hasCredentials == false)
        #expect(final.pending == nil)
    }

    @Test("排空没排完：删完之后挂住的流水线写回的 WHOOP 记录，第二遍删掉")
    func stragglerIsPurgedAgain() async throws {
        let rig = try await ErasureRig()
        rig.drainAnswers.withLock { $0 = [false] }
        let store = rig.store
        rig.straggler.withLock { value in
            value = {
                _ = try? await store.ingest(
                    cycle: CycleRecord(
                        cycleID: CycleID("late"), start: ErasureRig.at, end: nil, timezoneOffset: 0, strain: nil,
                        scoreState: .pendingScore, updatedAt: ErasureRig.at
                    ),
                    fetchedAt: ErasureRig.at
                )
            }
        }
        try await rig.service().perform(.disconnectWhoopDeletingData)
        let final = try await rig.state()
        #expect(rig.log.withLock { $0.filter { $0 == "drain" }.count } == 2)
        #expect(final.observationKinds.isEmpty)
        #expect(final.pending == nil)
    }

    @Test("墓碑合并：已有更弱的请求时换成更强的，更强的不被更弱的覆盖")
    func tombstoneMerges() async throws {
        let rig = try await ErasureRig()
        rig.tombstone.begin(.disconnectWhoopKeepingHistory)
        rig.tombstone.begin(.deleteAllData)
        #expect(rig.tombstone.pending == .deleteAllData)
        rig.tombstone.begin(.disconnectWhoopDeletingData)
        #expect(rig.tombstone.pending == .deleteAllData)
        rig.tombstone.clear()
        #expect(rig.tombstone.pending == nil)
    }

    /// 阶段 5 收尾：做完的那次原先无条件清墓碑。断开（保留历史）进行中又点了删除全部数据：墓碑合并成 `deleteAllData`、第二次排在后面；
    /// 第一次做完把合并后的墓碑清掉，第二次读不到墓碑、什么也不做——设置页报「已删除」，库一行没删。
    @Test("做的时候墓碑被合并成更强的请求：只清自己做完的那一个，排在后面的那次照做更强的")
    func upgradedTombstoneSurvivesTheWeakerRun() async throws {
        let rig = try await ErasureRig()
        let service = rig.service()
        let second = Mutex<Task<Void, any Error>?>(nil)
        rig.straggler.withLock {
            $0 = {
                // 第一次（保留历史）排空的这一刻：设置页又点了删除全部数据。
                second.withLock { $0 = Task { try await service.perform(.deleteAllData) } }
                // (Goes on as soon as it is there. A busy machine has taken more than a second to begin the other task: 1 January 2027.)
                for _ in 0..<4000 where rig.tombstone.pending != .deleteAllData {
                    try? await Task.sleep(for: .milliseconds(5))
                }
            }
        }

        try await service.perform(.disconnectWhoopKeepingHistory)
        #expect(rig.tombstone.pending == .deleteAllData, "第一次做完不清合并后的墓碑")
        try await #require(second.withLock { $0 }).value

        let after = try await rig.state()
        #expect(after.rows.values.allSatisfy { $0 == 0 }, "删除全部数据真的做了")
        #expect(after.pending == nil)
    }

    @Test("墓碑在时代际闸的准入拒绝（组合根的装法）")
    func pendingErasurePausesPipelines() async throws {
        let rig = try await ErasureRig()
        let service = rig.service()
        let gate = PipelineGate(handoverTimeout: 1)
        gate.installAdmission { !service.isPending }
        let generation = gate.issueGeneration()
        rig.tombstone.begin(.disconnectWhoopDeletingData)
        guard case .paused = await gate.admit(generation: generation) else {
            Issue.record("墓碑在时应拒绝")
            return
        }
        try await service.resumePending()
        guard case .pass(let pass) = await gate.admit(generation: generation) else {
            Issue.record("删完应放行")
            return
        }
        gate.release(pass)
    }

    /// 阶段 5 收口闸（B 线删除 × C 线流量闸）：`WhoopTrafficGovernor` 把状态放在内存里（`Mutex`），每次变动整份写回 App Group。
    /// 删除全部数据清掉了整个 App Group 域，内存里那份没动：下一次变动（重连之后的第一个触发）就把删除之前的轮询时刻、锻炼时刻、
    /// 429 的日子与计数原样写回——「删除全部数据」之后手机上又出现了删除之前的记录；删除之前的轮询记号还让重连后的第一次结算按
    /// 「刚拉过」跳过。
    @Test("删除全部数据：流量闸的内存状态随之复位，之后的变动不把删除之前的时刻与计数写回 App Group")
    func deleteAllForgetsWhoopTraffic() async throws {
        let rig = try await ErasureRig()
        let clock = TestClock(ErasureRig.at)
        let traffic = WhoopTrafficGovernor(
            store: UserDefaultsWhoopTrafficStore(defaults: rig.appGroup.defaults), installSeed: 42, now: clock.closure,
            calendar: Fixture.calendar, sleeper: { _ in }
        )
        traffic.notePoll()
        traffic.noteWorkoutsFetched()
        traffic.noteRateLimited(serverWait: 30)
        traffic.noteSkippedByPolicy()
        clock.advance(by: 3_600)
        #expect(traffic.gateRemaining() == nil, "闸早已打开")

        try await rig.service(traffic: traffic).perform(.deleteAllData)
        #expect(try await rig.state().appGroupKeys == [AppCoreConstants.DataRights.installMarkerDefaultsKey])

        // 重连之后的第一个触发。
        clock.advance(by: 60)
        traffic.noteSkippedByPolicy()
        let stored = try #require(UserDefaultsWhoopTrafficStore(defaults: rig.appGroup.defaults).load())
        #expect(stored.lastPollAt == nil, "删除之前的轮询时刻不能写回")
        #expect(stored.lastWorkoutsAt == nil)
        #expect(stored.rateLimitedResponses == 0)
        #expect(stored.rateLimitedDays.isEmpty)
        #expect(stored.consecutiveFailures == 0)
        #expect(stored.skippedByPollPolicy == 1, "只有删除之后的这一次")
        #expect(traffic.lastPollAt == nil, "重连后的第一次结算不被删除之前的轮询记号挡住")
    }

    @Test("删除全部数据时闸还关着：闸留在内存里（整个 app 共用的限额），App Group 里照样不留它")
    func deleteAllKeepsLiveGateInMemoryOnly() async throws {
        let rig = try await ErasureRig()
        let clock = TestClock(ErasureRig.at)
        let traffic = WhoopTrafficGovernor(
            store: UserDefaultsWhoopTrafficStore(defaults: rig.appGroup.defaults), installSeed: 42, now: clock.closure,
            calendar: Fixture.calendar, sleeper: { _ in }
        )
        traffic.notePoll()
        let closedFor = traffic.noteRateLimited(serverWait: 600)
        try await rig.service(traffic: traffic).perform(.deleteAllData)
        #expect(try await rig.state().appGroupKeys == [AppCoreConstants.DataRights.installMarkerDefaultsKey])
        let remaining = try #require(traffic.gateRemaining())
        #expect(abs(remaining - closedFor) < 1e-6, "WHOOP 要求的等待不因删除而作废")
        #expect(traffic.lastPollAt == nil)
        #expect(traffic.snapshot().rateLimitedResponses == 0)
    }

    @Test("断开并删除 WHOOP 数据：流量闸不动（R-P5-B10：WHOOP 请求计数留着）")
    func disconnectDeletingDataKeepsWhoopTraffic() async throws {
        let rig = try await ErasureRig()
        let traffic = WhoopTrafficGovernor(
            store: UserDefaultsWhoopTrafficStore(defaults: rig.appGroup.defaults), installSeed: 42, now: { ErasureRig.at },
            calendar: Fixture.calendar, sleeper: { _ in }
        )
        traffic.notePoll()
        let before = traffic.snapshot()
        try await rig.service(traffic: traffic).perform(.disconnectWhoopDeletingData)
        #expect(traffic.snapshot() == before)
        #expect(UserDefaultsWhoopTrafficStore(defaults: rig.appGroup.defaults).load() == before)
    }

    /// 阶段 5 收口闸（R-P5-B11 × B13）：删除全部数据清掉整个 App Group 域，安装标记也在里面。之后在同一个进程里重新走引导、连上 WHOOP，
    /// 引导走完之前进程被回收（切去别的 app 之后被系统收掉），下次启动时「没有标记 + 引导没走完」= 全新安装，刚连上的凭据被当成
    /// 上一次安装的残留删掉，WHOOP 悄悄断开。删除这一步自己已经清了 Keychain（或由墓碑续做清掉），标记要跟着写回。
    @Test("删除全部数据之后安装标记还在：之后新连的 WHOOP 凭据不会在下次启动被当成残留删掉")
    func deleteAllKeepsInstallMarker() async throws {
        let rig = try await ErasureRig()
        _ = InstallMarker.run(defaults: rig.appGroup, onboardingCompleted: true, at: ErasureRig.at) {}
        try await rig.service().perform(.deleteAllData)
        #expect(try await rig.state().appGroupKeys == [AppCoreConstants.DataRights.installMarkerDefaultsKey])
        let sweeps = Mutex(0)
        let outcome = InstallMarker.run(defaults: rig.appGroup, onboardingCompleted: false, at: ErasureRig.at) {
            sweeps.withLock { $0 += 1 }
        }
        #expect(outcome == .alreadyMarked)
        #expect(sweeps.withLock { $0 } == 0)
    }

    @Test("导出文件名的判定")
    func exportFileNames() {
        #expect(AppCoreConstants.DataRights.exportFilePrefix == "Longroad-")
        #expect(AppCoreConstants.DataRights.exportFileExtension == "lrbackup")
        #expect(DataErasureService.isExportFile("Longroad-20260924.lrbackup"))
        #expect(!DataErasureService.isExportFile("Longroad-20260924.txt"))
        #expect(!DataErasureService.isExportFile("backup.lrbackup"))
    }

    @Test("Export files are written atomically with Data Protection class A, exactly (research PR-1): read back wherever the volume reports a class")
    func exportFilesAreClassA() throws {
        let options = AppCoreConstants.DataRights.exportWritingOptions
        #expect(options.contains(.atomic))
        // Class A and no other class, asked option by option: on Xcode 27.1's macOS SDK `options ∩ .fileProtectionMask` was not
        // `.completeFileProtection` although the options are exactly [.atomic, .completeFileProtection] (Xcode Cloud build 8,
        // 1 November 2026), so the raw values are printed on a failure.
        let raw = "options \(options.rawValue), mask \(Data.WritingOptions.fileProtectionMask.rawValue), A \(Data.WritingOptions.completeFileProtection.rawValue)"
        #expect(options.contains(.completeFileProtection), "class A: \(raw)")
        #expect(!options.contains(.completeFileProtectionUnlessOpen), "not class B: \(raw)")
        #expect(!options.contains(.completeFileProtectionUntilFirstUserAuthentication), "not class C: \(raw)")
        #expect(!options.contains(.noFileProtection), "not class D: \(raw)")

        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("export-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent(AppCoreConstants.DataRights.exportFilePrefix + "20261101.lrbackup")
        // A Mac volume without Data Protection may refuse class A; the app writes exports on iOS, where every volume has it.
        guard (try? Data("sealed".utf8).write(to: file, options: options)) != nil else { return }
        let value = try FileManager.default.attributesOfItem(atPath: file.path)[.protectionKey]
        if let protection = (value as? FileProtectionType)?.rawValue ?? (value as? String) {
            #expect(protection == FileProtectionType.complete.rawValue)
        }
    }
}

/// 墓碑读法（与组合根的准入同一个口径）。
enum DataErasureServiceProbe {
    static func isPending(_ rig: ErasureRig) -> Bool {
        rig.service().isPending
    }
}
