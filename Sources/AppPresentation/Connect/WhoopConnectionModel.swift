import AppCore
import Foundation
import Observation
import os
import WhoopClient

/// WHOOP 连接视图（`WhoopConnectView`，引导的夜间数据一步与设置的 WHOOP 页共用）的模型（阶段 6 Task 5；裁定 R-P6-7）。
///
/// Task 1 建壳（冻结的视图桩 `WhoopConnectView(model:)` 要它；裁定 R-P6-25），本任务在同一文件里补全，`init(port:)` 不变。
///
/// - **两种画法**（`WhoopConnectMethod`）：开发者凭据 = Client ID / Secret 表单（没配置过、或本人点了「更换凭据」时出现）+ 连接；
///   一键登录 = 一个按钮，表单永远不出现，直接调端口连接。
/// - **凭据**：Client ID 空白不能提交；Secret 可以空（公共客户端，端口收到空串，规格 11.3）。成功保存后立即清掉内存里的 Secret 副本；
///   Secret 不写日志（视图也不设 `textContentType`，不让系统把它当密码存进 iCloud 钥匙串）。
/// - **结果映射**（`outcome(for:)`）：`WhoopError.needsReauthorization` → 取消（本人取消或 state 不符）；`WhoopError.http` → 被拒（带状态码）；
///   存凭据抛错 → 凭据没存上；其余 → 失败；成功 → 已连接。
/// - 端口调用进行中（存凭据、授权）重复点按不再调用端口。
///
/// 依赖说明：映射要认 `WhoopError`，这里 `import WhoopClient`——`Package.swift` 里 `AppPresentation` 显式依赖它（收口时加上，不靠 AppCore → Ingestion 的传递可见；
/// 阶段 6 计划 Task 5 的 Consumes 列了 `WhoopError`）。
@Observable @MainActor
public final class WhoopConnectionModel {

    /// 表单里的 Client ID（原样交给端口，端口自己去首尾空白）。
    public var clientID = ""
    /// 表单里的 Client Secret；空 = 公共客户端。成功保存后清空。
    public var clientSecret = ""
    public private(set) var isWorking = false
    /// 最近一次连接的结果；nil = 还没连过，或本人又开始改凭据。
    public private(set) var outcome: WhoopConnectOutcome?
    /// 本人点了「更换凭据」（已配置过时重新显示表单）。
    public private(set) var isEditingCredentials = false

    @ObservationIgnored let port: any WhoopConnectionPort
    @ObservationIgnored private let logger = Logger(subsystem: "com.longroad.app", category: "whoop-connect")

    public init(port: any WhoopConnectionPort) {
        self.port = port
    }

    // MARK: - 状态

    /// 组合根此刻的连接状态（视图读它时连带观察端口）。
    public var state: WhoopConnectionState {
        port.whoopState
    }

    /// 连接步骤的画法（`AppCoreConstants.Whoop.connectMethod`，DEBUG 可由 `-DVWhoopConnect` 覆盖）。
    public var method: WhoopConnectMethod {
        port.whoopConnectMethod
    }

    public var isConnected: Bool {
        state == .connected
    }

    /// 凭据表单是否出现：开发者凭据画法，且还没配置过或本人正在改。一键登录时永远不出现。
    public var showsCredentialForm: Bool {
        method == .developerCredentials && (state == .notConfigured || isEditingCredentials)
    }

    /// 表单能不能提交：不在进行中，且 Client ID 不是空白。Secret 可以空。
    public var canSubmitCredentials: Bool {
        !isWorking && !clientID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// 不经表单直接连接的按钮：开发者凭据已存但没连上或要重连（`offersAuthorization`）；一键登录没连上。表单出现时没有它（表单自己提交）。
    public var offersConnect: Bool {
        guard !showsCredentialForm else { return false }
        switch method {
        case .developerCredentials: return state.offersAuthorization
        case .oneTap: return state != .connected
        }
    }

    /// 「更换凭据」：开发者凭据画法、配置过、表单没开着。
    public var offersCredentialEditing: Bool {
        method == .developerCredentials && state != .notConfigured && !isEditingCredentials
    }

    /// 改凭据途中可以取消（配置过才有「取消」：从没配置过时表单就是唯一的路）。
    public var canCancelEditing: Bool {
        isEditingCredentials && state != .notConfigured
    }

    // MARK: - 操作

    /// 重读连接状态（视图出现时）。
    public func refresh() async {
        await port.refreshWhoopState()
    }

    /// 主按钮：表单开着就存凭据再连，否则直接连。
    public func submit() async {
        if showsCredentialForm {
            await saveAndConnect()
        } else {
            await connect()
        }
    }

    /// 存凭据，成功后清掉 Secret 的内存副本、收起表单，再走授权。存不上就停在这里（`credentialsNotSaved`），Secret 留着让本人再试。
    public func saveAndConnect() async {
        guard canSubmitCredentials else { return }
        isWorking = true
        defer { isWorking = false }
        outcome = nil
        do {
            try await port.saveWhoopCredentials(clientID: clientID, clientSecret: clientSecret)
        } catch {
            // 只记错误本身（缺 Client ID、钥匙串状态码），不记凭据。
            logger.error("WHOOP 凭据没存上：\(String(describing: error), privacy: .public)")
            outcome = .credentialsNotSaved
            return
        }
        clientSecret = ""
        isEditingCredentials = false
        await authorize()
    }

    /// 不经表单直接连接（凭据已存、要重连；一键登录）。
    public func connect() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        outcome = nil
        await authorize()
    }

    /// 「更换凭据」：重新显示表单（只对开发者凭据画法）。
    public func editCredentials() {
        guard method == .developerCredentials, !isWorking else { return }
        isEditingCredentials = true
        outcome = nil
    }

    /// 改凭据途中取消：收起表单、丢掉没存的 Secret。
    public func cancelEditing() {
        guard !isWorking else { return }
        isEditingCredentials = false
        clientSecret = ""
    }

    /// 连接失败的原因映射（规则见类型注释）。存凭据的失败不经这里（`saveAndConnect` 直接给 `credentialsNotSaved`）。
    public static func outcome(for error: any Error) -> WhoopConnectOutcome {
        guard let whoopError = error as? WhoopError else { return .failed }
        switch whoopError {
        case .needsReauthorization:
            return .cancelled
        case .http(let status):
            return .rejected(status: status)
        case .rateLimited, .notFound, .decoding, .missingCredentials, .keychain:
            return .failed
        }
    }

    // MARK: - 私有

    private func authorize() async {
        do {
            try await port.connectWhoop()
            outcome = .connected
        } catch {
            logger.notice("WHOOP 连接没有完成：\(String(describing: error), privacy: .public)")
            outcome = Self.outcome(for: error)
        }
    }
}
