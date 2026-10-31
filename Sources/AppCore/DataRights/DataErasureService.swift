import Foundation
import Ingestion
import os
import Storage
import Synchronization

/// 用户的数据权利（阶段 5 B 线计划第 2 节；裁定 R-P5-B9…B12）：断开 WHOOP（保留历史 / 删除 WHOOP 数据）与删除全部数据。
///
/// **顺序**：先写墓碑（`ErasureTombstone`）——墓碑在，组合根装进代际闸的准入就一律拒绝，新的流水线进不来——再排空在飞的流水线
///（有上限），然后按 `ErasureRequest.steps` 逐步做，全部成功才清墓碑。
///
/// **崩溃安全**：每一步幂等（库的两种删除各是一次 save、原子；App Group 与文件按键 / 按名删；Keychain 删「没有」不算失败；撤销没有令牌
/// 就不发）。进程在任何一步之后被杀，下次启动 `resumePending()` 从头按墓碑里的请求再做一遍，结果与一次做完相同（`DataErasureTests`
/// 逐步模拟）。某一步抛错（Keychain 锁着删不掉）其余照做，最后抛第一个错误、墓碑留着，下次启动续做。
///
/// **排空没排完**：在飞的流水线挂住超过上限时照删（用户点了删除，不能无限等）；做完后再等一次排空，再删一遍库与 App Group
///（挂住的那条流水线若在删完之后写回了什么，第二遍删掉），然后才清墓碑。
///
/// **不经闸的写入**（专注会话的场景快照、HR_base 缓存）：排空等不到它们；删除开始与结束各推进一次写入栅栏的纪元（`ErasureWriteFence`，
/// R-P5-B16），读过删除之前的库、删除开始之后才写的那一次被栅栏丢掉。
///
/// 内存里的状态（引擎、编排器、中枢、档案、偏好副本）不归这里管：组合根在删完之后重建或复位（`AppEnvironment`）。
public actor DataErasureService {

    /// 组合根提供的几步（它们碰的是组合根持有的东西）。
    public struct Hooks: Sendable {
        /// 等在飞的流水线交还（`PipelineGate.drain`）；返回是否在上限内排空。
        public let drainPipelines: @Sendable () async -> Bool
        /// 尽力撤销 WHOOP 授权（`WhoopAccessRevoker`，只记日志不抛）。
        public let revokeWhoopAccess: @Sendable () async -> Void
        /// 删 Keychain 凭据并清令牌 actor 的内存副本（`WhoopSession.disconnect`）。
        public let deleteWhoopCredentials: @Sendable () async throws -> Void
        /// 会话服务忘掉内存里的会话（`FocusSessionService.forgetAfterErasure`）。
        public let forgetFocusSession: @Sendable () async -> Void

        public init(
            drainPipelines: @escaping @Sendable () async -> Bool,
            revokeWhoopAccess: @escaping @Sendable () async -> Void,
            deleteWhoopCredentials: @escaping @Sendable () async throws -> Void,
            forgetFocusSession: @escaping @Sendable () async -> Void
        ) {
            self.drainPipelines = drainPipelines
            self.revokeWhoopAccess = revokeWhoopAccess
            self.deleteWhoopCredentials = deleteWhoopCredentials
            self.forgetFocusSession = forgetFocusSession
        }
    }

    private let store: VitalsStore
    private let appGroup: SharedDefaults
    private let appGroupSuiteName: String
    private let tombstone: ErasureTombstone
    private let system: any SystemDataClearing
    private let exportDirectory: URL
    private let diagnostics: DiagnosticsArchive?
    private let whoopTraffic: WhoopTrafficGovernor?
    private let writeFence: ErasureWriteFence?
    private let now: @Sendable () -> Date
    private let hooks: Hooks
    private let logger = Logger(subsystem: "com.longroad.app", category: "data-rights")
    /// 在飞的删除：并发进来的排在它后面（用户连点两次、启动续做与设置页同时）。
    private var queueTail: Task<Void, Never>?

    /// - `appGroupSuiteName`：App Group 的 suite 名（`VitalsSchema.appGroupIdentifier`；测试给独立域的名字），删全部时整域清掉。
    /// - `exportDirectory`：加密导出写文件的目录（生产 `FileManager.default.temporaryDirectory`）。
    /// - `diagnostics`：App Group 下的 MetricKit 诊断存档（R-P5-C2）；删除全部数据时整目录删掉，断开 WHOOP 不动（不含 WHOOP 数据）。
    /// - `now`：删除全部数据之后写回的安装标记的时刻（`InstallMarker.markAfterErasure`）。
    /// - `whoopTraffic`：WHOOP 流量闸（C 线；状态在内存、每次变动整份写回 App Group）。删除全部数据时先让它忘掉内存里的状态
    ///  （`forgetAfterErasure`），再清域——否则它下一次变动就把删掉的时刻与计数写回来。断开 WHOOP 不动（R-P5-B10：请求计数留着）。
    /// - `writeFence`：不经闸的场景写入的栅栏（类型注释「不经闸的写入」）；组合根与场景服务共用一个。nil = 不推进（测试）。
    public init(
        store: VitalsStore, appGroup: SharedDefaults, appGroupSuiteName: String, tombstone: ErasureTombstone,
        system: any SystemDataClearing, exportDirectory: URL, diagnostics: DiagnosticsArchive? = nil,
        whoopTraffic: WhoopTrafficGovernor? = nil, writeFence: ErasureWriteFence? = nil,
        now: @escaping @Sendable () -> Date = { Date() }, hooks: Hooks
    ) {
        self.store = store
        self.appGroup = appGroup
        self.appGroupSuiteName = appGroupSuiteName
        self.tombstone = tombstone
        self.system = system
        self.exportDirectory = exportDirectory
        self.diagnostics = diagnostics
        self.whoopTraffic = whoopTraffic
        self.writeFence = writeFence
        self.now = now
        self.hooks = hooks
    }

    /// 有删除没做完（代际闸的准入据此拒绝；读的是 `UserDefaults`，不走 actor）。
    public nonisolated var isPending: Bool {
        tombstone.pending != nil
    }

    /// 做一次删除（设置页）：先写墓碑再做；墓碑里已有更强的请求时做更强的那个。抛错 = 没做完，墓碑留着，下次启动续做。
    public func perform(_ request: ErasureRequest) async throws {
        tombstone.begin(request)
        try await enqueue(stoppingAfter: nil)
    }

    /// 启动时续做墓碑里的删除；返回续做的请求（没有为 nil）。
    @discardableResult
    public func resumePending() async throws -> ErasureRequest? {
        guard let pending = tombstone.pending else { return nil }
        logger.notice("上次的删除没做完（\(pending.rawValue, privacy: .public)），续做")
        try await enqueue(stoppingAfter: nil)
        return pending
    }

    /// 测试用：做到 `step` 之后就停（模拟进程在那一步之后被杀），墓碑留着。
    func performInterrupted(_ request: ErasureRequest, after step: ErasureStep) async throws {
        tombstone.begin(request)
        try await enqueue(stoppingAfter: step)
    }

    // MARK: - 私有

    /// 串行：等前一个做完再做，每次都按此刻墓碑里的请求（可能已被合并成更强的）。
    private func enqueue(stoppingAfter stop: ErasureStep?) async throws {
        let previous = queueTail
        let box = ErrorBox()
        let task = Task {
            await previous?.value
            do {
                try await self.runPending(stoppingAfter: stop)
            } catch {
                box.error = error
            }
        }
        queueTail = task
        await task.value
        if let error = box.error { throw error }
    }

    private func runPending(stoppingAfter stop: ErasureStep?) async throws {
        guard let request = tombstone.pending else { return }
        // 写入栅栏：删数据的请求在动任何东西之前推进纪元，做完（或中途抛错、测试里停在某步）再推进一次（`ErasureWriteFence`）。
        let fenced = request.purgesData
        if fenced { writeFence?.begin() }
        defer {
            if fenced { writeFence?.end() }
        }
        logger.notice("开始删除：\(request.rawValue, privacy: .public)")
        var drained = true
        var firstError: (any Error)?
        for step in request.steps {
            do {
                switch step {
                case .drainPipelines:
                    drained = await hooks.drainPipelines()
                case .forgetFocusSession:
                    await hooks.forgetFocusSession()
                case .revokeWhoopAccess:
                    await hooks.revokeWhoopAccess()
                case .deleteWhoopCredentials:
                    try await hooks.deleteWhoopCredentials()
                case .purgeStore:
                    try await purgeStore(for: request)
                case .purgeAppGroup:
                    purgeAppGroup(for: request)
                case .removeExportFiles:
                    removeExportFiles()
                case .clearSystemArtifacts:
                    await clearSystemArtifacts(for: request)
                }
            } catch {
                logger.error("删除的一步失败（\(step.rawValue, privacy: .public)），其余照做：\(String(describing: error), privacy: .public)")
                firstError = firstError ?? error
            }
            if step == stop { return }
        }
        if !drained, request.steps.contains(.purgeStore) {
            // 挂住的流水线可能在删完之后才写回：等它交还，再删一遍（类型注释「排空没排完」）。
            logger.notice("删除时有流水线没排空，删完后再等一次、再删一遍")
            _ = await hooks.drainPipelines()
            do {
                try await purgeStore(for: request)
            } catch {
                firstError = firstError ?? error
            }
            purgeAppGroup(for: request)
        }
        if let firstError { throw firstError }
        // 只清自己做完的那一个：做的时候墓碑可能已被合并成更强的请求（断开进行中又点了删除全部数据、启动续做与设置页同时），
        // 那一个排在后面、按墓碑做——这里清掉它，后面那次就读不到墓碑、什么也不做，删除全部数据悄悄落空（阶段 5 收尾补）。
        guard tombstone.pending == request else {
            logger.notice("删除完成：\(request.rawValue, privacy: .public)；墓碑已换成更强的请求，留给排在后面的那次")
            return
        }
        tombstone.clear()
        logger.notice("删除完成：\(request.rawValue, privacy: .public)")
    }

    private func purgeStore(for request: ErasureRequest) async throws {
        switch request {
        case .disconnectWhoopKeepingHistory:
            return
        case .disconnectWhoopDeletingData:
            let deleted = try await store.purgeWhoopData(retainingEventKinds: AppCoreConstants.DataRights.retainedEventKindsOnWhoopPurge)
            logger.notice("WHOOP 数据已删：\(deleted, privacy: .public) 行")
        case .deleteAllData:
            let deleted = try await store.deleteAllRows()
            // The deleted rows stay in SQLite's free pages and log until the file is compacted, which needs the store
            // closed: the next launch compacts before it opens the container (`VitalsStoreCompaction`). A failed marker
            // write fails this step, so the tombstone stays and the resumed deletion writes it again.
            try await store.scheduleCompaction()
            logger.notice("库已清空：\(deleted, privacy: .public) 行")
        }
    }

    private func purgeAppGroup(for request: ErasureRequest) {
        let defaults = appGroup.defaults
        switch request {
        case .disconnectWhoopKeepingHistory:
            return
        case .disconnectWhoopDeletingData:
            for key in AppCoreConstants.DataRights.whoopDerivedDefaultsKeys {
                defaults.removeObject(forKey: key)
            }
        case .deleteAllData:
            // 先让内存里整份写回的状态忘掉，再清域（见 init 的 `whoopTraffic`）。
            whoopTraffic?.forgetAfterErasure()
            let keys = defaults.persistentDomain(forName: appGroupSuiteName).map { Array($0.keys) } ?? []
            for key in keys {
                defaults.removeObject(forKey: key)
            }
            defaults.removePersistentDomain(forName: appGroupSuiteName)
            // 安装标记写回（R-P5-B13；见 `InstallMarker.markAfterErasure`）：域里只留它，值是这一刻。
            InstallMarker.markAfterErasure(defaults: appGroup, at: now())
            // 诊断存档是 App Group 容器里的文件，不在 defaults 域里；删不掉只记日志（与导出文件同一口径），下次删除全部数据再试。
            do {
                try diagnostics?.removeAll()
            } catch {
                logger.error("删除诊断存档失败：\(String(describing: error), privacy: .public)")
            }
        }
    }

    private func removeExportFiles() {
        let manager = FileManager.default
        let names = (try? manager.contentsOfDirectory(atPath: exportDirectory.path)) ?? []
        for name in names where Self.isExportFile(name) {
            do {
                try manager.removeItem(at: exportDirectory.appendingPathComponent(name))
            } catch {
                logger.error("删除导出文件失败 \(name, privacy: .private)：\(String(describing: error), privacy: .public)")
            }
        }
    }

    /// 加密导出写的文件名（`AppEnvironment.exportEncryptedBackup`：`Longroad-<日期>.lrbackup`）。
    static func isExportFile(_ name: String) -> Bool {
        name.hasPrefix(AppCoreConstants.DataRights.exportFilePrefix)
            && name.hasSuffix("." + AppCoreConstants.DataRights.exportFileExtension)
    }

    private func clearSystemArtifacts(for request: ErasureRequest) async {
        switch request {
        case .disconnectWhoopKeepingHistory:
            return
        case .disconnectWhoopDeletingData:
            await system.removePendingNotifications()
            await system.removeDeliveredNotifications()
        case .deleteAllData:
            await system.removePendingNotifications()
            await system.removeDeliveredNotifications()
            await system.endAllLiveActivities()
            await system.cancelBackgroundTasks()
        }
        await system.reloadWidgets()
    }
}

/// 串行队列里把错误带出任务（`Task<Void, Never>` 当队尾，后一个请求不因前一个失败而跳过）。
private final class ErrorBox: Sendable {
    private let stored = Mutex<(any Error)?>(nil)

    var error: (any Error)? {
        get { stored.withLock { $0 } }
        set { stored.withLock { $0 = newValue } }
    }
}
