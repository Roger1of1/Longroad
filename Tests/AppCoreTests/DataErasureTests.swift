import Foundation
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

    init() async throws {
        store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        appGroupName = "DataErasureTests.group.\(UUID().uuidString)"
        let groupDefaults = UserDefaults(suiteName: appGroupName) ?? .standard
        appGroup = SharedDefaults(groupDefaults)
        let tombstoneName = "DataErasureTests.private.\(UUID().uuidString)"
        tombstone = ErasureTombstone(defaults: UserDefaults(suiteName: tombstoneName) ?? .standard)
        exportDirectory = FileManager.default.temporaryDirectory.appendingPathComponent("DataErasureTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: exportDirectory, withIntermediateDirectories: true)
        try Data([1]).write(to: exportDirectory.appendingPathComponent("DualVitals-20260924.dvbackup"))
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

    /// 一个进程里的服务（重启 = 再建一个）。
    func service() -> DataErasureService {
        DataErasureService(
            store: store, appGroup: appGroup, appGroupSuiteName: appGroupName, tombstone: tombstone, system: system,
            exportDirectory: exportDirectory, diagnostics: diagnostics,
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

    @Test("删除全部数据：库空、App Group 空、Keychain 空、导出文件删掉（别的文件不碰）、通知 / Live Activity / BG / 组件全清")
    func deleteAll() async throws {
        let rig = try await ErasureRig()
        try await rig.service().perform(.deleteAllData)
        let after = try await rig.state()
        #expect(rig.log.withLock { $0 } == ["drain", "focus", "revoke", "credentials"])
        #expect(after.rows.values.allSatisfy { $0 == 0 })
        #expect(after.appGroupKeys.isEmpty)
        #expect(after.hasCredentials == false)
        #expect(after.exportFiles == ["unrelated.txt"])
        #expect(!FileManager.default.fileExists(atPath: rig.diagnostics.directory.path), "诊断存档（R-P5-C2）整目录删掉")
        #expect(await rig.system.calls == ["pending", "delivered", "liveActivities", "bgTasks", "widgets"])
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

    @Test("导出文件名的判定")
    func exportFileNames() {
        #expect(DataErasureService.isExportFile("DualVitals-20260924.dvbackup"))
        #expect(!DataErasureService.isExportFile("DualVitals-20260924.txt"))
        #expect(!DataErasureService.isExportFile("backup.dvbackup"))
    }
}

/// 墓碑读法（与组合根的准入同一个口径）。
enum DataErasureServiceProbe {
    static func isPending(_ rig: ErasureRig) -> Bool {
        rig.service().isPending
    }
}
